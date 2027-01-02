import AppKit
import Combine
import KiwiDeskCore
import SwiftUI

/// Entry point: permissions, menu bar, and windows. All window
/// management logic lives in `KiwiCore`.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate,
    NSWindowDelegate
{
    // Internal for `AppDelegate+Onboarding.swift` file split (§2.1).
    let core = KiwiCore()
    let permissions = PermissionMonitor()
    var statusItem: StatusItemController?
    /// The one update channel (#874), built with the delegate so
    /// no reader decides whether it starts, and handed to the
    /// status item and the dashboard alike (#1536,
    /// `UpdaterSeamGuardTests` pins both hand-overs).
    let updater: any AppUpdating = AppUpdaterFactory.make()

    var onboardingWindow: NSWindow?
    let onboardingModel = OnboardingModel()
    /// Boot's count for a relaunched "What's new" (#1667).
    let bootNarration = BootNarration()
    /// The slow-boot notice (#1715).
    let bootNotice = BootNoticeController()
    /// The switch cues' one plate (#2142, #2144).
    let cuePlate = CuePlateController()
    /// The key sequence hint panel (#1871).
    lazy var keySequenceHint = KeySequenceHintController(core: core)
    /// Cached dashboard controller to avoid constructing on refresh.
    private(set) var dashboardIfCreated: SettingsWindowController?
    var dashboard: SettingsWindowController {
        if let existing = dashboardIfCreated { return existing }
        let created = SettingsWindowController(core: core)
        created.setResolvePermission { [weak self] in
            self?.resolvePermission()
        }
        // Shared profile reveal handler (#246).
        created.setRevealProfile(revealProfile)
        created.setShowTour { [weak self] in
            self?.replayOnboardingTour()
        }
        created.setUpdater(updater)
        created.setStartTiling { [weak self] in self?.startTiling() }
        created.setCoreHold(coreHold)
        dashboardIfCreated = created
        return created
    }
    let configIssues = ConfigIssuesWindowController()
    /// The key panel: the window switcher, the shortcuts sheet
    /// (#326, #2246) and the view picker, retained so it
    /// survives close and reopen.
    var jumpPanel: JumpPanelController?
    /// The look picker (#3038).
    var lookPicker: LookPickerController?
    var spaceOverview: SpaceOverviewController?
    /// Held strongly so the source stays active for the
    /// lifetime of the process.
    private var sigtermSource: DispatchSourceSignal?
    /// True while a SIGTERM's quit runs, which asks nothing (#4294).
    var quitsUnasked = false
    /// `wirePowerOffSheets`' observer (#2049).
    var powerOffObserver: NSObjectProtocol?
    /// Rebuilds the fixed-string main menu when the GUI language
    /// changes, so it honors the live-switch contract (#9) the
    /// rest of the app upholds.
    private var localeObserver: AnyCancellable?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // First: the open event is current only while this runs.
        let origin = LaunchOrigin.of(
            NSAppleEventManager.shared().currentAppleEvent
        )

        // Shorten the hover-help delay before any window opens
        // (`ToolTipDelay` carries why).
        ToolTipDelay.install()
        // Settings' Shortcut rows mirror Core's one list (#3526).
        AppleShortcutLibrary.shared.attach(core)

        // Adopt persisted language before views read L(_:_:) (#9).
        LocalizationManager.shared.adoptPersistedSelection(
            LocalizationPreference.read()
        )

        // Apply appearance preference to NSApp at launch (#678).
        AppearancePreference.read().apply()

        // Install menu bar for standard Edit shortcuts (#329) and rebuild
        // on language change (#9).
        installMainMenu()
        localeObserver = LocalizationManager.shared.$selection
            .dropFirst()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.installMainMenu()
                self?.dashboardIfCreated?.model.retitleWindow()
            }

        let statusItem = StatusItemController()
        statusItem.updater = updater
        statusItem.onOpenDashboard = { [weak self] in
            self?.dashboard.show()
        }
        statusItem.onMenuOpen = { [weak self] in
            self?.core.statusMenuDidOpen()
        }
        statusItem.onMenuClose = { [weak self] in
            self?.core.statusMenuDidClose()
        }
        let popupKeys = PanelHandBack(core: core)
        statusItem.presentPopup = { popupKeys.present($0, while: $1) }
        // Every forceFront is an own front Core honors (#1861).
        NSApplication.ownFrontNote = { [weak core] number in
            core?.noteOwnFront(number: number)
        }
        wireKiwiHub(statusItem)
        // ⌃⌥⇧L opens or closes the look picker (#3038).
        let lookPicker = LookPickerController(core: core)
        self.lookPicker = lookPicker
        core.uiBridge.onLookShowPicker = { [weak lookPicker] in
            lookPicker?.toggle()
        }
        wireSpaceOverview()
        wireOpenVerbs()
        // `open_whats_new` and `check_for_updates` (#4185).
        core.uiBridge.onOpenWhatsNew = { [updater] version in
            updater.whatsNew?.browse(at: version) ?? .unavailable
        }
        core.uiBridge.onCheckForUpdates = { [updater] in
            updater.userCheck()
        }
        // `restore_setup` or `reset_all_settings` replaced the files
        // under an open Settings: it re-reads, as its own Restore…
        // and Reset do (#2517, #4186).
        core.onSetupReplaced = { [weak self] in
            self?.dashboardIfCreated?.reloadReplacedSetup()
        }
        // Hover focus fronts the own window its command focused
        // (#1869, #1281): AppKit's half, no Settings reload.
        core.mouse.rest.frontOwnWindow = { number in
            guard let window = EventLoop.ownWindow(number: number)
            else { return }
            NSApp.forceFront(window)
        }
        // Reads bound open-combo live for quick menu.
        statusItem.overviewComboProvider = { [weak self] in
            guard let self else { return nil }
            return ShortcutsOpenBinding.combo(
                core: self.core,
                lua: KeybindingCatalog.showDesktopOverview.lua
            )
        }
        wireTilingRow(statusItem)
        statusItem.settingsComboProvider = { [weak self] in
            guard let self else { return nil }
            return ShortcutsOpenBinding.combo(
                core: self.core,
                lua: KeybindingCatalog.openSettings.lua
            )
        }
        // Propagate boot readiness to status item and onboarding (#802).
        core.onBootPhaseChange = { [weak self] phase in
            self?.statusItem?.setBootPhase(phase)
            self?.onboardingModel.bootPhase = phase
            self?.bootNarration.phase = phase
            self?.bootNotice.phase(phase)
        }
        // A restart restore's progress (#2133).
        core.onRestorePhaseChange = { [weak self] phase in
            self?.bootNotice.restore(phase)
        }
        // Sparkle's relaunch is an in-place restart (#930).
        updater.onWillRelaunch = { [weak self] in
            self?.core.announceUpdateRelaunch()
        }
        statusItem.onShowConfigIssues = { [weak self] in
            self?.configIssues.show()
        }
        statusItem.syncStatusProvider = { [weak core] in
            core?.sync.status ?? .off
        }
        statusItem.onShowSyncStatus = { [weak self] in
            self?.dashboard.showSyncAcrossMacs()
        }
        statusItem.onShowAccessibilityHelp = { [weak self] in
            self?.showAccessibilityHelp()
        }
        statusItem.onStartTiling = { [weak self] in
            self?.startTiling()
        }
        self.statusItem = statusItem
        wireBootNotice()
        wireCuePlate()
        core.onKeySequence = { [weak self] progress in
            self?.keySequenceHint.follow(progress)
        }
        core.onKeySequenceScroll = { [weak self] scroll in
            self?.keySequenceHint.scroll(scroll)
        }
        wireKiwiVision()
        wireSettingsReaders()
        wireDesktopReaders()

        wireDashboardAdopters()
        core.drawLookWallpaper = LookWallpaperDrawing.draw
        wireBarMenus()
        wireWhatsNewTrail()
        wireNewScreenSetup()
        core.onConfigIssuesChange = { [weak self] issues in
            self?.statusItem?.setConfigError(!issues.isEmpty)
            self?.configIssues.model.issues = issues
        }

        // Re-read a shown shortcuts sheet on layer change (#603) —
        // read off the `layer_change` event like any other
        // consumer (#1168), so Core keeps one seam.
        core.bus.addSink { [weak self] event, _ in
            guard event == .layerChange else { return }
            self?.jumpPanel?.reloadShortcutsIfShown()
        }
        // The menu bar's layer icon and, while the Space Bar is
        // off, the active Space (#1413) — off the bar's own
        // refresh, so every trigger the bar has reaches it.
        core.onStatusSpaceMarkChange = { [weak self] mark in
            self?.statusItem?.setSpaceMark(mark)
        }
        // Settings ▸ Spaces draws the Spaces the profile does not
        // hold (#1790), off the same refresh.
        core.onLiveOnlySpacesChange = { [weak self] spaces in
            self?.dashboardIfCreated?.showLiveOnlySpaces(spaces)
        }
        // Another window manager runs beside KiwiDesk (#1882).
        core.otherWindowManagers.onDetected = { [weak self] manager in
            OtherWindowManagerAlert.present(for: manager) {
                self?.core.otherWindowManagers.quit(manager)
            }
        }
        core.otherWindowManagers.onGone = { manager in
            OtherWindowManagerAlert.close(for: manager)
        }

        sigtermSource = QuitSignal.install()
        wirePowerOffSheets()

        permissions.onChange = { [weak self] old, new in
            self?.permissionChanged(from: old, to: new)
        }
        permissions.start()

        let trusted = permissions.isTrusted
        TilingConsent.seedAtLaunch(isTrusted: trusted, hasSetup: core.hasSetup)
        offerWhatsNew(origin: origin, trusted: trusted)
        syncCoreHold()
        // Settings may open first, and its read migrates (#4611).
        if coreHold != .running { core.carrySyncedFilesBeforeStart() }
        if coreHold == .notStarted {
            // Granted, but Start Tiling never pressed (#2050).
            showOnboarding(at: .grant)
        } else if trusted {
            startManaging()
            if OnboardingDiscovery.shouldResume(
                isTrusted: trusted
            ) {
                showOnboarding(at: tourResumeStep)
            }
        } else {
            showOnboarding(at: .grant)
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        core.stop()
        permissions.stop()
    }

    /// The App menu's "Settings…" item (⌘,) — opens the
    /// dashboard just like the quick menu's entry.
    @objc private func openDashboardFromMenu(_ sender: Any?) {
        dashboard.show()
    }

    private func installMainMenu() {
        NSApp.mainMenu = MainMenu.make(
            settingsTarget: self,
            settingsAction: #selector(openDashboardFromMenu)
        )
    }
}
