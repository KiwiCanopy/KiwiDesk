import AppKit
import KiwiDeskCore
import SwiftUI

/// The first-launch permission wizard's window lifecycle and the
/// post-setup discovery beat (#331). Split from the main
/// `AppDelegate` file to keep both under the §2.1 size target; the
/// members it touches are `internal` there for the same reason.
extension AppDelegate {
    /// Reopens the onboarding tour at the grant step (#678).
    func showAccessibilityHelp() {
        showOnboarding(at: .grant)
    }

    /// The Settings banner's button: straight to the pane, or to
    /// the setup page where macOS offers a wrong choice (#3929).
    func resolvePermission() {
        if AccessibilityAccess.offersPerApp {
            showAccessibilityHelp()
        } else {
            PermissionMonitor.openSystemSettings()
        }
    }

    /// Shows a profile's file in the Finder (#246).
    func revealProfile(_ name: String) {
        guard let url = try? core.profiles.fileURL(name: name)
        else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }

    /// Replays the onboarding tour from the highest step with
    /// unacknowledged content (`replayEntryStep`).
    func replayOnboardingTour() {
        showOnboarding(
            at: OnboardingEntry.replayStep(
                isTrusted: permissions.isTrusted,
                hasStartedTiling: hasStartedTiling
            )
        )
    }

    /// Opens the tour at the specified `entry` step (#828).
    func showOnboarding(at entry: OnboardingModel.Step) {
        if let window = onboardingWindow {
            // A reopen navigates to the requested step and raises.
            onboardingModel.beginPresentation(at: entry)
            NSApp.forceFront(window)
            return
        }
        syncCoreHold()
        onboardingModel.onStartTiling = { [weak self] in
            self?.startTiling()
        }
        // Seeded from current boot phase to prevent premature .ready (#802).
        onboardingModel.bootPhase = core.bootPhase
        onboardingModel.onOpenSettings = {
            PermissionMonitor.openSystemSettings()
        }
        onboardingModel.onFinish = { [weak self] in
            self?.openSettingsFromTour(
                at: .macChecklist,
                followsRoot: true
            )
        }
        // Registers login item via SMAppService (#342).
        onboardingModel.onSetLoginItem = { enabled in
            LoginItemManager.setEnabled(enabled)
        }
        onboardingModel.loginItemUnavailable =
            LoginItemManager.unavailableCopy
        onboardingModel.starterTitle = { [weak self] in
            self?.core.liveStarterTitle()
        }
        onboardingModel.tilingSettings = { [weak self] in
            self?.core.tiler.settings ?? TilingSettings()
        }
        onboardingModel.keyFamilies = { [weak self] in
            self?.onboardingKeyFamilies() ?? []
        }
        onboardingModel.hasTrackpad = { TrackpadPresence.connected() }
        onboardingModel.gestureRows = { [weak self] in
            self?.onboardingGestureFamilies() ?? []
        }
        onboardingModel.mouseGestureRows = { [weak self] in
            self?.onboardingMouseGestureFamilies() ?? []
        }
        onboardingModel.longSwipes = { [weak self] in
            self?.core.mouse.scroll.longSwipes ?? true
        }
        wireOnboardingLooks()
        wireOnboardingBars()
        wireOnboardingSwitcher()
        wireOnboardingStart()
        // Resolved after wiring so step handlers are in place (#828, #888).
        onboardingModel.beginPresentation(at: entry)

        let window = NSWindow(
            contentRect: .zero,
            styleMask: [.titled, .closable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.title = L(
            "onboarding.window.title",
            "KiwiDesk Setup"
        )
        let host = NSHostingView(
            rootView: LocaleScopedRoot {
                // KiwiDesk's Reduce Motion, read at the show (#3252).
                OnboardingView(model: onboardingModel)
                    .environment(\.kiwiDeskReduceMotion, ReduceMotion.isOn)
            }
            .environmentObject(LocalizationManager.shared)
        )
        window.contentView = host
        window.isReleasedWhenClosed = false
        window.delegate = self
        // Cleared so SwiftUI page ground is the one copy of window ground.
        window.backgroundColor = .clear
        window.isOpaque = false
        // Sized before centering so center() calculates from final bounds.
        window.setContentSize(host.fittingSize)
        window.center()
        // Stays .normal until Accessibility is granted (#331).
        onboardingWindow = window

        // forceFront shows and activates from .accessory without promotion.
        NSApp.forceFront(window)
    }

    /// Raises the wizard above managed windows on permission grant (#331).
    func floatOnboardingAboveManagedWindows() {
        onboardingWindow?.level = BarPanel.aboveLevel
    }

    func closeOnboarding() {
        // Teardown is handled in `windowWillClose`.
        onboardingWindow?.close()
    }

    /// Opens Settings at `destination` and THEN closes the tour
    /// if one is open, in that order so no floating tour window
    /// is left above Settings; the close still runs
    /// `windowWillClose`, so the banner seed and the discovery
    /// mark fire (`OnboardingCloseSeamTests`). Two callers: the
    /// closing page's exit (#1365) and the shortcuts panel's
    /// Edit door, which is why the close is conditional.
    /// `followsRoot`: the tour's closing landing yields to Simple
    /// (#2737 ruling 15); KiwiHub's Edit door always lands.
    func openSettingsFromTour(
        at destination: SettingsDestination,
        followsRoot: Bool = false
    ) {
        if followsRoot {
            dashboard.show(landingFromTour: destination)
        } else {
            dashboard.show(navigatingTo: destination)
        }
        if onboardingWindow != nil {
            closeOnboarding()
        }
    }

    func windowWillClose(_ notification: Notification) {
        guard
            let closing = notification.object as? NSWindow,
            closing === onboardingWindow
        else { return }
        onboardingWindow = nil
        onboardingModel.endPresentation()
        // Keyed on model completion rather than hardcoded step cases (#678).
        if onboardingModel.reachedEnd {
            OnboardingDiscovery.markShown()
            SwitcherQuestion.settle()
            HomeFirstRunState.seed(AppDefaults.store)
        }
        // Reset flag so subsequent presentations do not re-trigger completion.
        onboardingModel.clearReachedEnd()
    }

    /// The live default layer's chord families, for the keys step.
    private func onboardingKeyFamilies() -> [OnboardingKeyFamily] {
        guard
            let layer = core.loadGuiConfig().layers.first(
                where: { $0.isDefault }
            )
        else { return [] }
        return OnboardingKeys.families(
            layer: layer,
            spaces: SpaceID.deduplicated(
                core.state.workspaces.allSpaces.map(\.id)
            ),
            sides: core.kiwiHubSides
        )
    }

    /// The Gestures step's rows from the live bindings (#1873).
    private func onboardingGestureFamilies() -> [OnboardingKeyFamily] {
        OnboardingGestures.families(
            bindings: core.mouse.gestures.resolved,
            screens: NSScreen.screens.count,
            layer: core.loadGuiConfig().layers.first(where: \.isDefault),
            sides: core.kiwiHubSides
        )
    }

    /// The Gestures step's mouse rows from the live bindings (#3427).
    private func onboardingMouseGestureFamilies() -> [OnboardingKeyFamily] {
        OnboardingGestures.mouseFamilies(
            bindings: core.mouse.gestures.resolved,
            layer: core.loadGuiConfig().layers.first(where: \.isDefault),
            sides: core.kiwiHubSides
        )
    }
}
