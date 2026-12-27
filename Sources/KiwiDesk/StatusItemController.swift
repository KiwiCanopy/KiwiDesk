import AppKit
import KiwiDeskCore
import SwiftUI

/// Manages menu bar status item, icon state transitions, and menu coordination
/// (#68, #802).
@MainActor
final class StatusItemController: NSObject, NSMenuDelegate {
    var onOpenDashboard: () -> Void = {}
    /// The quick menu opened and closed — Core's #1532 reveal return
    /// waits while it is open (#2224).
    var onMenuOpen: () -> Void = {}
    var onMenuClose: () -> Void = {}
    /// Opens KiwiHub on its Desktops side (#1229).
    var onOpenDesktopOverview: () -> Void = {}
    var onShowConfigIssues: () -> Void = {}
    /// Whether KiwiHub's Desktops side is on (#4166); its row leaves
    /// the menu with it.
    var showsOverviewProvider: () -> Bool = { true }
    /// The combo bound to the Desktop overview (#3470), read fresh
    /// on each menu open so AppKit renders the live binding.
    var overviewComboProvider: () -> KeyCombo? = { nil }
    /// The combo bound to Open Settings (#1381), read the same way;
    /// nil keeps the app menu's `⌘,`.
    var settingsComboProvider: () -> KeyCombo? = { nil }
    /// Whether the active Space has tiling off, nil while no Space
    /// can be toggled; its chord and its action (#3008).
    var tilingOffProvider: () -> Bool? = { nil }
    var tilingComboProvider: () -> KeyCombo? = { nil }
    var onToggleTiling: () -> Void = {}
    /// The keyDown behind the menu action firing now, or nil;
    /// injected for tests (#2869).
    var menuKeyDown: () -> NSEvent? = { KeyCombo.menuKeyDown() }

    /// Drives the found-only "Update Available…" row and the
    /// pending mark (#874, #1536). Inert by default —
    /// `AppUpdater.swift` owns why. Wires the pending reminder's
    /// nudge HERE, so the one consumer is the one that sets the
    /// closure (#1013); the fact itself stays the updater's.
    var updater: any AppUpdating = NoUpdater() {
        didSet {
            updater.onUpdatePendingChanged = { [weak self] in
                self?.render()
            }
            updater.onUpdateStepChanged = { [weak self] in
                guard let self else { return }
                updateStepChanged()
                // The pending fact is set before the offer is held,
                // so its own nudge can render the wrong step (#4305).
                if updatePending { render() }
            }
            updater.whatsNew?.onWaitingChanged = { [weak self] in
                self?.render()
            }
            updater.popup?.popupDoor = makePopupDoor()
            render()
        }
    }
    /// A scheduled update waiting behind the gentle reminder
    /// (#1013), read from the updater at every render.
    var updatePending: Bool { updater.updatePending }
    /// Whether the next click is the update popup's (#4305), read
    /// the same way.
    var popupOwed: Bool { updater.popup?.popupOwed ?? false }
    /// The held offer's step (#4305), read the same way.
    var updateStep: UpdateMenuStep? { updater.updateStep }
    /// "What's new" left waiting by a launch that did not open it
    /// (#1542), read from the updater's coordinator at every render.
    var whatsNewWaiting: String? { updater.whatsNew?.waiting?.version }
    /// Where following the sync folder stands, Core's
    /// `SyncFollower.status`, read at every render (#3088).
    var syncStatusProvider: () -> SyncStatus = { .off }
    /// The mark's third pending fact (#3088).
    var syncStopped: Bool { Self.stopsSync(syncStatusProvider()) }
    var onShowAccessibilityHelp: () -> Void = {}
    /// The Sync Paused… row's action: Settings on the Sync across
    /// Macs row (#3088).
    var onShowSyncStatus: () -> Void = {}
    /// Keys the update popup: `PanelHandBack.present` (#4305).
    var presentPopup:
        @MainActor (NSWindow, @escaping @MainActor () -> Bool) -> Void = {
            _,
            _ in
        }
    /// The Start Tiling row's action (#2050).
    var onStartTiling: () -> Void = {}

    /// Injected menu-bar slot so tests never register a real
    /// system item (`StatusItemHandle`, the #565-class seam).
    let item: StatusItemHandle
    let menu = NSMenu()
    /// The menu is up, so its item keeps it until it closes.
    var menuIsOpen = false
    /// The update popup hangs from the icon (#4305).
    var popupIsOpen = false
    /// The icon's press is being answered: its click changes hands
    /// once, afterwards.
    var handlingPress = false
    /// `private(set)`: only `setWarning` may mutate — every write
    /// goes through `render()`.
    private(set) var warning = false
    /// Distinct badge so the two causes never blur (§3.7); mutated
    /// only via `setConfigError`, the same rule as `warning`.
    private(set) var configError = false
    /// Trusted but Start Tiling not pressed yet (#2050) — a choice,
    /// never a fault, so it takes no warning glyph.
    private(set) var tilingIdle = false
    /// The active layer and, while the Space Bar is off, the
    /// Space each screen shows (#1413); nil until Core publishes.
    private(set) var spaceMark: StatusSpaceMark?
    /// ONE stored value (#802), read by the icon AND the menu
    /// builder — two reads of one fact showed half the signal
    /// (architect review, 2026-08-12).
    private(set) var bootPhase: BootPhase = .ready
    /// Held so a phase published mid-tracking can retitle the open
    /// menu's row in place (owner, on device, 2026-08-12).
    weak var startingRow: NSMenuItem?
    /// Held like `startingRow`, so a download's progress retitles
    /// the open menu's row (#4305).
    weak var updatesRow: NSMenuItem?

    init(item: (any StatusItemHandle)? = nil) {
        self.item = item ?? SystemStatusItem()
        super.init()
        menu.delegate = self
        self.item.menu = menu
        wirePress()
        render()
    }

    /// Sets missing-permission warning icon state.
    func setWarning(_ warning: Bool) {
        self.warning = warning
        render()
    }

    /// Sets the not-started state (#2050).
    func setTilingIdle(_ idle: Bool) {
        tilingIdle = idle
        render()
    }

    /// Sets config-error badge state (§3.7).
    func setConfigError(_ error: Bool) {
        configError = error
        render()
    }

    /// The sync status changed (#3088): the fact is read at render.
    func syncStatusChanged() {
        render()
    }

    /// Updates boot readiness phase and re-renders if transition crossed
    /// (#802).
    func setBootPhase(_ phase: BootPhase) {
        let wasStarting = bootPhase.isStarting
        bootPhase = phase
        if let startingRow, case .scanning = phase {
            startingRow.title = Self.startingTitle(for: phase)
        }
        guard phase.isStarting != wasStarting else { return }
        render()
    }

    /// Whether startup initialization is in progress (#802).
    var starting: Bool { bootPhase.isStarting }

    /// Sets the layer and Space mark (#1413).
    func setSpaceMark(_ mark: StatusSpaceMark?) {
        spaceMark = mark
        render()
    }

    /// Menu bar button anchor for coach marks (#678).
    var anchorButton: NSStatusBarButton? { item.button }

    private func render() {
        syncClick()
        guard let button = item.button else { return }
        button.appearsDisabled = starting || tilingIdle
        if warning {
            setStatusSymbol(
                "exclamationmark.triangle.fill",
                on: button,
                a11y: L(
                    "menu.status.warning.a11y",
                    "KiwiDesk (permission required)"
                ),
                tooltip: L(
                    "menu.status.warning.tooltip",
                    "KiwiDesk needs your permission. "
                        + "Window management is paused."
                )
            )
            return
        }
        if tilingIdle {
            button.toolTip = L(
                "menu.status.idle.tooltip",
                "KiwiDesk isn't tiling yet — open the menu to start."
            )
            applyBrandIcon(
                to: button,
                a11y: L("menu.status.idle.a11y", "KiwiDesk (not tiling)")
            )
            // An offer still rides a dimmed icon: idle can last
            // indefinitely, and an update is actionable (#2050).
            applyMark(to: button)
            return
        }
        if starting {
            button.toolTip = L(
                "menu.status.starting.tooltip",
                "KiwiDesk is starting up — going through your "
                    + "open apps."
            )
            applyBrandIcon(
                to: button,
                a11y: L(
                    "menu.status.starting.a11y",
                    "KiwiDesk (starting up)"
                )
            )
            return
        }
        if configError {
            setStatusSymbol(
                "exclamationmark.circle.fill",
                on: button,
                a11y: L(
                    "menu.status.config_error.a11y",
                    "KiwiDesk (config issues)"
                ),
                tooltip: L(
                    "menu.status.config_error.tooltip",
                    "Parts of the configuration could not be "
                        + "loaded — open %1$@ for details.",
                    L("config_issues.title", "Config Issues")
                )
            )
            return
        }
        button.toolTip = L("menu.status.tooltip", "KiwiDesk")
        if let spaceMark, !spaceMark.screens.isEmpty {
            applySpaceMark(spaceMark, to: button)
        } else if let layer = spaceMark?.layer, layer.hasIcon {
            applyLayerIcon(layer.glyph, to: button)
        } else {
            applyBrandIcon(
                to: button,
                a11y: L("menu.status.a11y", "KiwiDesk")
            )
        }
        // After the early returns above, so a warning, the
        // starting phase and a config error outrank an offer on
        // the glyph AND the name (#1013).
        applyMark(to: button)
    }
}

/// Live system NSStatusItem wrapper (`StatusItemSeamGuardTests`).
/// On macOS 27 the menu bar draws an open icon highlighted only for
/// an expanded-interface session, so a left press comes from there;
/// a right one, and every press before 27, from the button's action
/// (#4305).
@MainActor
private final class SystemStatusItem: NSObject, StatusItemHandle {
    private let item: NSStatusItem
    var onPress: () -> Void = {}
    var onPressEnded: () -> Void = {}
    /// Our own cancel ends the session before it returns.
    private var cancelling = false
    private var popupShown = false

    override init() {
        // Variable: the #1413 composite is as wide as it needs.
        item = NSStatusBar.system.statusItem(
            withLength: NSStatusItem.variableLength
        )
        super.init()
        item.button?.target = self
        item.button?.action = #selector(pressed)
        if #available(macOS 27, *) {
            item.button?.sendAction(on: .rightMouseDown)
        } else {
            item.button?.sendAction(on: [.leftMouseDown, .rightMouseDown])
        }
    }

    var button: NSStatusBarButton? { item.button }

    var menu: NSMenu? {
        get { item.menu }
        set {
            // Every render asks again, a running session's too.
            guard newValue !== item.menu else { return }
            // The delegate outranks a menu, so it goes with one.
            if #available(macOS 27, *) {
                item.expandedInterfaceDelegate = newValue == nil ? self : nil
            }
            item.menu = newValue
        }
    }

    @objc private func pressed() { onPress() }

    var pressRuns: Bool {
        guard #available(macOS 27, *) else { return false }
        return item.expandedInterfaceSession != nil
    }

    func setPopupShown(_ shown: Bool) {
        popupShown = shown
        if #available(macOS 27, *) {
            guard !shown else { return }
            cancelling = true
            item.expandedInterfaceSession?.cancel()
            cancelling = false
        } else if shown {
            // After the press's own tracking, which ends unhighlighted.
            DispatchQueue.main.async { [weak self] in
                guard let self, popupShown else { return }
                button?.highlight(true)
            }
        } else {
            button?.highlight(false)
        }
    }
}

@available(macOS 27, *)
extension SystemStatusItem: @MainActor NSStatusItemExpandedInterfaceDelegate {
    func statusItem(
        _ statusItem: NSStatusItem,
        didBegin session: NSStatusItemExpandedInterfaceSession
    ) {
        onPress()
    }

    func statusItemDidEndExpandedInterfaceSession(
        _ statusItem: NSStatusItem,
        animated: Bool
    ) {
        if !cancelling { onPressEnded() }
    }
}
