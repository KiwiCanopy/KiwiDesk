import AppKit
import KiwiDeskCore
import SwiftUI

/// Owns the dashboard window and its view model.
@MainActor
final class SettingsWindowController: NSObject, NSWindowDelegate {
    /// The open Settings window, for a sheet one of its
    /// controls asks for.
    static var openWindow: NSWindow? {
        NSApp.windows.first { $0.delegate is SettingsWindowController }
    }

    /// Internal so a test can drive the controller's verdicts
    /// without opening its window.
    let model: SettingsModel
    private var window: NSWindow?

    /// Initial open and minimum restore width
    /// (`SettingsWidthClass.panelBreakpoint`).
    static let firstRunWidth = SettingsWidthClass.panelBreakpoint
    convenience init(core: KiwiCore) {
        self.init(model: SettingsModel(core: core))
    }

    init(model: SettingsModel) {
        self.model = model
        super.init()
        observeWorkspaceTopology()
    }

    /// Listens for display and space changes to refresh profile topology
    /// snapshots (#678). The refresh runs on the NEXT main turn: the
    /// page re-render it starts would otherwise hold the Desktop
    /// switch's own turn — ring and bars included — for its length,
    /// and it reads the profile a bound Desktop has loaded by then.
    private func observeWorkspaceTopology() {
        let refresh: @Sendable (Notification) -> Void = {
            [weak self] _ in
            DispatchQueue.main.async {
                MainActor.assumeIsolated { self?.refreshProfiles() }
            }
        }
        _ = NotificationCenter.default.addObserver(
            forName: NSApplication
                .didChangeScreenParametersNotification,
            object: nil,
            queue: .main,
            using: refresh
        )
        // Core's settled choice, after the notification's refresh.
        model.core.bus.addSink { [weak self] event, _ in
            guard event == .monitorChange else { return }
            self?.model.screensSettled()
        }
        _ = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace
                .activeSpaceDidChangeNotification,
            object: nil,
            queue: .main,
            using: refresh
        )
    }

    /// Routes paused-permission banner's "Open System Settings" button.
    func setResolvePermission(_ handler: @escaping () -> Void) {
        model.onResolvePermission = handler
    }

    /// Routes broken-profile row reveal action (#246).
    func setRevealProfile(
        _ handler: @escaping (String) -> Void
    ) {
        model.onRevealProfile = handler
    }

    /// Sets why window management is not running (#2050).
    func setCoreHold(_ hold: CoreHold) {
        model.coreHold = hold
    }

    /// Routes the not-tiling banner's Start Tiling (#2050).
    func setStartTiling(_ handler: @escaping () -> Void) {
        model.onStartTiling = handler
    }

    /// Routes welcome tour replay (#678).
    func setShowTour(_ handler: @escaping () -> Void) {
        model.onShowTour = handler
    }

    /// The one update channel, shared with the status item so the
    /// footer, About and the menu-bar mark read one store (#1536).
    func setUpdater(_ updater: any AppUpdating) {
        model.updater = updater
    }

    /// A Keep or `save_profile` wrote the live profile, or a forget
    /// wrote profile `name` (#3324): move the draft's saved
    /// baseline onto what was written without discarding staged
    /// edits (#1179, #1790).
    func adoptCapturedWrite(_ write: CapturedWrite, of name: String) {
        if case .forgottenSetup(let monitors) = write {
            model.adoptForgottenSetup(monitors, from: name)
            return
        }
        model.adoptKeptLayout()
        if write == .wholeLive { model.adoptCapturedSpaces() }
        // A whole-live capture may have stored a live row (#2262).
        model.refreshUnsavedLive()
    }

    /// Whether a live-profile draft holds edits a Save would
    /// write over a tour paint (#1720); a stored profile's cannot.
    var hasUnsavedDraft: Bool { model.isDirty && model.target == .live }

    /// The one reading of "Settings is open": shown, or
    /// minimized to the Dock (#1970, #2049).
    var isShown: Bool {
        window.map { $0.isVisible || $0.isMiniaturized } ?? false
    }

    /// Settings is open with unsaved edits, so a quit asks first
    /// (#2049). Closed, nothing asks: no draft outlives the window.
    var quitAsksAboutDraft: Bool {
        Self.quitAsks(shown: isShown, dirty: model.isDirty)
    }

    /// The quit question's one verdict: open AND unsaved.
    static func quitAsks(shown: Bool, dirty: Bool) -> Bool {
        shown && dirty
    }

    /// Brings Settings forward and asks Save / Discard / Cancel,
    /// or leaves a question already up as it is; `terminate`
    /// runs on Save landed or Discard.
    func askBeforeQuit(terminate: @escaping @MainActor () -> Void) {
        show()
        model.askBeforeQuit(terminate: terminate)
    }

    /// A quit answered by the question passes once (#2049).
    func takeQuitAnswer() -> Bool {
        defer { model.quitAnswered = false }
        return model.quitAnswered
    }

    /// Brings Settings forward while a close or quit waits on the
    /// unsaved-edits question; false when none waits.
    func frontPendingQuestion() -> Bool {
        guard model.draftLeave != nil else { return false }
        show()
        return true
    }

    /// Lands a value still being typed before a quit reads the
    /// draft (#2584).
    func commitFocusedField() {
        model.commitFocusedField()
    }

    /// A SIGTERM's quit: the draft goes unasked (#2049).
    func dropDraftForQuit() {
        model.dropDraftForQuit()
    }

    /// Every close path — the close button, ⌘W, File ▸ Close —
    /// asks first while the draft holds unsaved edits (#2049).
    func windowShouldClose(_ sender: NSWindow) -> Bool {
        model.commitFocusedField()
        guard model.isDirty else { return true }
        model.leavingDraft(
            .close,
            proceed: { [weak sender] in sender?.close() },
            cancel: {}
        )
        return false
    }

    /// Coming back to Settings re-reads who owns the config: an
    /// `init.lua` edited elsewhere does not call back (#2183).
    func windowDidBecomeKey(_ notification: Notification) {
        model.refreshOwner()
    }

    /// Re-reads saved profiles list without discarding staged edits (#246).
    func refreshProfiles() {
        model.refreshProfiles()
    }

    /// Shows Settings where a bar menu's row lands (#1518): the
    /// page, and the card or row on it, as the search would.
    func show(landing: SettingsLanding) {
        model.land(on: SettingsAnchor(landing: landing))
        show()
    }

    /// Shows Settings on a What's new spotlight row's control,
    /// with the way back (#2038 ruling ▸ handoff); `show()` is the
    /// own-window door (#1281).
    func follow(_ trail: WhatsNewTrail) {
        model.follow(trail)
        show()
    }

    /// The trail's window is in front again or answered: the
    /// banner goes, nothing is called back.
    func endWhatsNewTrail() {
        model.whatsNewTrail = nil
    }

    /// The live Spaces the profile does not hold changed (#1790).
    func showLiveOnlySpaces(_ spaces: [LiveOnlySpace]) {
        model.liveOnlySpaces = spaces
    }

    /// A write of the live profile from outside Settings — the
    /// tour's look (#1720), a bar menu's row (#1518), a Space added
    /// or removed (#1790).
    func adoptLiveWrite(_ edit: LiveProfileEdit, persisted: Bool) {
        model.adoptLiveWrite(edit, persisted: persisted)
    }

    /// A gone Space's shortcuts left every shortcut file (#1827).
    func adoptShortcutDrop(_ spaces: Set<SpaceID>) {
        model.adoptShortcutDrop(spaces)
    }

    /// Routes an AI app's rule keep to the draft (#1685).
    func adoptRuleKeep() {
        model.adoptRuleKeep()
    }

    /// Re-reads a setup `restore_setup` replaced (#2517).
    func reloadAfterRestore() {
        model.reload()
    }

    /// Re-reads the look library a verb changed (#1685).
    func refreshLooks() {
        model.refreshLooks()
    }

    /// Routes a top-up's appended base rows to the draft.
    func adoptShortcutAdd(_ rows: [KeyBinding]) {
        model.adoptShortcutAdd(rows)
    }

    /// Shows dashboard navigated to destination (#326).
    func show(navigatingTo destination: SettingsDestination) {
        model.land(on: SettingsAnchor(destination: destination))
        show()
    }

    /// The tour's closing landing (`SettingsModel.landFromTour`),
    /// asked after the open settles the root it lands on.
    func show(landingFromTour destination: SettingsDestination) {
        show { model.landFromTour(destination) }
    }

    /// Shows the dashboard window: a fresh open on the stored
    /// root's top, an open one where it is
    /// (`SettingsModel.prepareToShow`, #1970).
    func show() { show(beforeFront: {}) }

    /// `show()`, `beforeFront` editing the draft after that reload
    /// and before the window draws, so its first frame already
    /// shows the edit (#2863).
    func show(beforeFront: () -> Void) {
        model.prepareToShow(windowShown: isShown)
        beforeFront()
        if let window {
            // Core first (#1281): a bare order-front of a window
            // the row just panned out reports a clickless focus,
            // which #1161's placement distrust bounces.
            model.core.focusOwnWindow(number: window.windowNumber)
            NSApp.forceFront(window)
            return
        }
        let window = SettingsWindow(
            contentRect: NSRect(
                x: 0,
                y: 0,
                width: Self.firstRunWidth,
                height: 620
            ),
            styleMask: [
                .titled, .closable, .miniaturizable,
                .resizable, .fullSizeContentView,
            ],
            backing: .buffered,
            defer: false
        )
        SettingsWindowTitle.follow(model, in: window)
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        let toolbar = NSToolbar()
        toolbar.showsBaselineSeparator = false
        window.toolbar = toolbar
        window.toolbarStyle = .unified
        window.contentView = NSHostingView(
            rootView: LocaleScopedRoot {
                SettingsView(model: model)
            }
            .environmentObject(LocalizationManager.shared)
        )
        window.isReleasedWhenClosed = false
        window.delegate = self
        // While it is key, hover focus hears the pointer leave
        // through Core's local monitor alone (#2378); off while a
        // popover hangs from it (#2501).
        window.syncMouseMoves()
        // Tiled window ID for AX bridge discrimination
        // (#678, OwnWindowTiling).
        window.identifier = NSUserInterfaceItemIdentifier(
            OwnWindowTiling.identifier
        )
        window.center()
        window.setFrameAutosaveName("KiwiDeskSettings")
        // Clamp frame to shell minimum (`SettingsWidthClass.minimum`).
        if window.frame.width < SettingsWidthClass.minimum {
            let content = window.contentRect(
                forFrameRect: window.frame
            )
            window.setContentSize(
                NSSize(
                    width: Self.firstRunWidth,
                    height: content.height
                )
            )
        }
        self.window = window

        NSApp.forceFront(window)
    }

    /// Disarms recorder and cleans up state on window close (#213,
    /// #515). Owns "no draft outlives the window" (#2049): a close
    /// that did not ask drops it here; `prepareToShow`'s reload on
    /// a fresh open is the backstop.
    func windowWillClose(_ notification: Notification) {
        model.setRecorderArmed(false)
        model.cancelPendingDiscard()
        if model.isDirty { model.revert() }
        ColorPanelController.shared.dismiss()
        model.settingsClosed()
    }
}
