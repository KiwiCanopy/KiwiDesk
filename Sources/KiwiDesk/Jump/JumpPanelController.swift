import AppKit
import KiwiDeskCore
import SwiftUI
import os

/// Diagnostic logging for the panel's show, pick and close.
/// `privacy: .public`, or macOS redacts every line (#951).
let jumpLog = Logger(
    subsystem: KiwiLog.subsystem,
    category: "gui"
)

/// The key panel (#1875, #2229, #2246): the window switcher, the
/// shortcuts sheet and the view picker, one panel at Spotlight's
/// height on the screen under the pointer, opened over a snapshot
/// of every window KiwiDesk knows.
/// A pick closes it and hands the row to Core's `jump(to:)`,
/// `moveHere(_:)` or `swapHere(_:)`; Esc and a click away close it.
@MainActor
final class JumpPanelController: NSObject {
    let core: KiwiCore
    /// The keyed show and the close's dismiss distrust (#952).
    let handBack: PanelHandBack
    var panel: JumpPanel?
    private(set) var currentModel: JumpModel?
    /// Opens Settings on Shortcuts, set by the app.
    var onEditShortcuts: () -> Void = {}
    /// Seam for the alert a failed profile pick shows (#4089).
    var presentFailure: (ProfileFailure) -> Void = { $0.present() }
    /// This opening; a fade a later show overtook orders nothing
    /// out.
    private(set) var presence = PanelPresence(reduceMotion: true)
    /// The bus sink a Desktop switch is seen through (#4233).
    var desktopSink: UUID?
    /// Watches ⌘Q, ⌘H and ⌘W land while the panel is open (#3951).
    var actWatch: Task<Void, Never>?
    /// Seam for KiwiDesk's Reduce Motion (#565, #3252), read once
    /// per opening into its `PanelPresence`.
    var reduceMotion: () -> Bool = { ReduceMotion.isOn }
    /// Seam for the modifiers down now, no event asked (#3964).
    var heldFlags: () -> NSEvent.ModifierFlags = { NSEvent.modifierFlags }
    /// Seam for the waits of a held opening (#3964).
    var after: (TimeInterval, @escaping @MainActor () -> Void) -> Void = {
        delay,
        work in
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
            MainActor.assumeIsolated(work)
        }
    }
    /// From a show until the panel's own turn to come up.
    var arriving = false

    init(core: KiwiCore) {
        self.core = core
        handBack = PanelHandBack(core: core)
        super.init()
    }

    /// Up and not leaving: a toggle during the exit fade opens a
    /// new panel rather than closing one already going.
    var isOpen: Bool { panel?.isVisible == true && !presence.leaving }

    /// Why window management is held (#2050), if it is; the View
    /// side greys its chips meanwhile (#2309 ruling 9).
    var hold: () -> CoreHold = { .running }
    /// The Space the View side's Layout line acts on, read from the
    /// area the panel opens over so the two never disagree.
    var pickerSpace: SpaceID?
    /// The area the panel opened over: its list's "here" and Move
    /// here's target are the Space it shows (#2791, #3572).
    private(set) var hubArea: PlacementID?
    /// The field row's centre and top this opening placed it at,
    /// which every refit holds (#3570).
    private(set) var anchor = CGPoint.zero

    /// `lastApp` puts the Windows side's strip on the app of the
    /// window used last (#3135); letting go of `pressed`, the chord
    /// that opened it, then picks (#3964).
    func show(
        _ scope: JumpScope = .windows,
        lastApp: Bool = false,
        pressed: KeyCombo? = nil
    ) {
        let screen = PanelHandBack.screenUnderPointer()
        hubArea = core.jumpArea()
        pickerSpace = core.layoutPickerSpace(in: hubArea)
        // Centred over the area under the pointer (#3572).
        let visible =
            hubArea.flatMap(core.visibleFrame(of:))
            ?? screen?.visibleFrame ?? Self.fallbackVisible
        let area = Self.clearArea(
            visible: visible,
            shelves: core.shelfFrames()
        )
        let snapshot = core.jumpSnapshot(on: hubArea)
        let room = Self.room(visible: visible, area: area)
        let width = room.fieldWidth
        let model = JumpModel(
            snapshot: snapshot,
            candidates: Self.appCandidates(snapshot),
            icons: Self.icons(for: snapshot),
            rowCap: Self.rowCap,
            room: room,
            modifiers: NSEvent.modifierFlags
        )
        // The chord that opened the panel is still held (#3168).
        model.latchOpener(NSEvent.modifierFlags)
        model.chords = liveChords()
        model.hold = JumpHold(
            pressed: pressed,
            hyperHeld: core.keys.hyperHold.isHeld
        )
        model.lastAppCombo = lastAppCombo(model)
        model.layerChords = core.keys.layerChords
        model.settings = core.tiler.settings
        let panel = self.panel ?? makePanel()
        self.panel = panel
        self.currentModel = model
        let presence = PanelPresence(reduceMotion: reduceMotion())
        self.presence = presence
        wire(model, panel)
        if scope != .windows { model.setScope(scope) }
        if lastApp { model.openOnLastApp() }
        model.release = JumpRelease(pressed)
        let root = JumpPanelView(
            model: model,
            presence: presence,
            width: width
        )
        .environment(\.kiwiDeskReduceMotion, presence.reduceMotion)
        let hosting = NSHostingView(
            rootView: LocaleScopedRoot { root }
                .environmentObject(LocalizationManager.shared)
        )
        hosting.sizingOptions = Self.hostingSizing
        // A field editor left by the last opening would keep the
        // keys from the new content's field.
        panel.makeFirstResponder(nil)
        // A close's unseen hold may still be under way (#3209).
        panel.alphaValue = 1
        panel.ignoresMouseEvents = false
        panel.contentView = hosting
        panel.setContentSize(hosting.fittingSize)
        if screen != nil {
            panel.setFrameOrigin(room.origin(of: panel.frame.size))
        } else {
            panel.center()
        }
        anchor = CGPoint(x: panel.frame.midX, y: panel.frame.maxY)
        if model.release == nil {
            presence.enter(hosting)
        } else {
            holdUndrawn(panel, presence)
        }
        let front = PanelHandBack.frontmostBundleID()
        let rows = snapshot.entries.count
        jumpLog.log("KiwiDesk: jump show; \(rows, privacy: .public) rows")
        jumpLog.log("KiwiDesk: jump front \(front, privacy: .public)")
        arrive(panel, model, presence)
    }

    /// Repaints the shown panel on a settings change by any door,
    /// as the bars repaint (#2604); a closed one keeps its model.
    func settingsChanged(_ settings: TilingSettings) {
        guard !presence.leaving else { return }
        currentModel?.settings = settings
        // The panel sizes only through its refit (#3570).
        DispatchQueue.main.async { [weak self] in self?.refit() }
    }

    /// Closes the panel. No close arms the dismiss distrust: the
    /// panels are non-activating, so the window a close keys again
    /// is the one the user was in (owner ruling 2026-10-13).
    func close() {
        dismiss(distrusting: false)
    }

    /// Closes on a pick, then runs it — once: a click during the
    /// exit fade picks nothing.
    func pick(_ entry: JumpEntry, _ pick: JumpPick) {
        guard pick != .newWindow else {
            return requestNewWindow(.process(entry.pid))
        }
        guard
            dismiss(
                distrusting: Self.distrustsHandoff(
                    pick: entry.pid,
                    own: ProcessInfo.processInfo.processIdentifier
                )
            )
        else { return }
        let named = String(describing: pick)
        jumpLog.log("KiwiDesk: jump pick \(named, privacy: .public)")
        switch pick {
        case .jump: core.jump(to: entry.target)
        case .moveHere: core.moveHere(entry.target, on: hubArea)
        // After the dismiss, so the swap verb's #292 preflight reads
        // the app the panel handed back.
        case .swapHere: core.swapHere(entry.target, on: hubArea)
        // ⌘↩ took its one door above (#3704).
        case .newWindow: break
        }
    }

    /// The one close; false where there is nothing to close. A
    /// close already fading refuses the resign-key it fires, and a
    /// panel already hidden has no blip to distrust.
    @discardableResult
    func dismiss(distrusting: Bool) -> Bool {
        guard arriving || panel?.isVisible != false, !presence.leaving
        else {
            return false
        }
        let hold = PanelPresence.clickHoldNow(on: panel)
        handBack.release(distrusting: distrusting) { [weak self] in
            self?.fadeOut(holdUnseen: hold)
        }
        return true
    }

    /// Fades the panel out, then orders it out; it stops taking
    /// keys and clicks the moment the fade starts.
    private func fadeOut(holdUnseen: TimeInterval) {
        endDesktopWatch()
        currentModel?.leave()
        presence.fadeOut(
            panel,
            holdUnseen: holdUnseen
        ) { [weak self] in self?.presence === $0 }
    }

    // MARK: - Construction

    /// Internal so `MainMenuTests` takes the production panel.
    func makePanel() -> JumpPanel {
        let panel = JumpPanel(
            contentRect: .zero,
            styleMask: [
                .borderless, .fullSizeContentView, .nonactivatingPanel,
            ],
            backing: .buffered,
            defer: true
        )
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .floating
        // Core holds every tap but a side's own while KiwiHub is
        // key, telling it by this stamp (#1229).
        panel.identifier = NSUserInterfaceItemIdentifier(
            KiwiHubSide.panelIdentifier
        )
        panel.isReleasedWhenClosed = false
        // A deactivation hide would leave the panel to come back
        // with the next activation; the resign-key close owns it.
        panel.hidesOnDeactivate = false
        // The view animates its own entrance and exit.
        panel.animationBehavior = .none
        panel.collectionBehavior = [
            .canJoinAllSpaces, .fullScreenAuxiliary,
        ]
        panel.delegate = self
        panel.keys = { [core] in core.appWide.kiwiHubKeys }
        // Back follows the opener's live chord, never a fixed one.
        panel.back = { [weak self, core] in
            Self.backKey(core, opener: self?.currentModel?.lastAppCombo)
        }
        panel.onCancel = { [weak self] in
            self?.close()
        }
        panel.leaving = { [weak self] in self?.presence.leaving ?? false }
        return panel
    }

    private func wire(_ model: JumpModel, _ panel: JumpPanel) {
        panel.onKey = { [weak model] in
            model?.handle($0, repeated: $1)
        }
        wireRelease(model, panel)
        panel.pickModifiers = { [weak model] in
            model?.pickModifiers($0) ?? $0
        }
        panel.onStepChord = { [weak model] in model?.latchOpener($0) }
        model.onPick = { [weak self] entry, pick in
            self?.pick(entry, pick)
        }
        // A refusal the panel already shows stays in the panel: a
        // beep where Refusal sound is on, and VoiceOver's words.
        model.onRefuse = { [weak self, weak model] spoken in
            self?.core.soundPanelRefusal()
            model?.onAnnounce(spoken)
        }
        // A ↩ chord that picks nothing: the system beep, never
        // the refusal sound (#2931 ▸ Ruling 4).
        model.onDeadKey = { NSSound.beep() }
        // Core answers at the press, from the panel's area.
        model.swapRefusal = { [weak self] entry in
            self?.core.swapRefusal(entry.target, on: self?.hubArea)
        }
        model.moveRefusal = { [weak self] entry in
            self?.core.moveHereRefusal(entry.target, on: self?.hubArea)
        }
        wireApps(model)
        model.onClose = { [weak self] in
            self?.close()
        }
        model.onAnnounce = { [weak panel] text in
            guard let panel else { return }
            NSAccessibility.post(
                element: panel,
                notification: .announcementRequested,
                userInfo: [
                    .announcement: text,
                    .priority:
                        NSAccessibilityPriorityLevel.high.rawValue,
                ]
            )
        }
        // The next turn: the hosting view has not re-laid the new
        // results out in the setter's own.
        // The height follows the results at once, its top held: an
        // animated resize holds the run loop, which would hold the
        // next keystroke (#3570).
        model.onResultsChange = { [weak self] in
            DispatchQueue.main.async { self?.refit() }
        }
        model.onStripToggle = { [weak self] in
            DispatchQueue.main.async { self?.refit(animated: true) }
        }
        // Refit once the outgoing scope's fade stops laying it out.
        model.onScopeChange = { [weak self] in
            guard let self else { return }
            self.core.kiwiHubSideDidChange()  // the tap's hold (#3761)
            let delay =
                self.presence.reduceMotion
                ? 0 : JumpPanelView.scopeFade + 0.02
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                self.refit(animated: true)
            }
        }
        panel.scope = { [weak model] in model?.scope ?? .windows }
        panel.lineups = { [weak model] in
            model?.desktops?.state.stepsLineups ?? false
        }
        panel.naming = { [weak model] in model?.isNaming ?? false }
        wireView(model)
        wireDesktops(model)
        wireShortcuts(model)
    }
}
