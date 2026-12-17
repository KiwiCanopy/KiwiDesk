import AppKit
import Combine
import KiwiDeskCore

/// What the Jump to window panel shows and how its keys move it
/// (#1875), on either scope (#2229). The controller wires the
/// callbacks; the view reads the rest.
@MainActor
final class JumpModel: ObservableObject {
    @Published private(set) var list: JumpList
    @Published private(set) var scope: JumpScope = .windows
    /// The View side's lines, read fresh on each entry (#2309).
    @Published var view: ViewPickList?
    /// The Shortcuts side's sheet, read fresh on each entry to it
    /// (#2246).
    @Published var shortcuts: ShortcutsSheet? {
        didSet { planShortcuts() }
    }
    /// How the sheet lays out in the room the panel opened in
    /// (#3570 ▸ Ruling 5).
    @Published var shortcutColumns = ShortcutsColumnPlan.empty
    /// The Shortcuts side's column count, set by the first plan
    /// after the side opens and held while typing; nil until then.
    var shortcutCount: Int?
    /// The scroll the Shortcuts side's keys last asked for.
    @Published var sheetScroll = SheetScroll()
    /// The Desktops side's reading and selection, fresh (#1229).
    @Published var desktops: DesktopsState?
    /// Its windows' app icons, read with it.
    @Published var desktopIcons: [pid_t: NSImage] = [:]
    /// The Desktops refusal the footer shows until the next input,
    /// and what swells for a beat (#3170).
    @Published var desktopsRefusal: String?
    @Published var desktopsSwell: DesktopsSwell?
    @Published private(set) var commandHeld = false
    @Published private(set) var shiftHeld = false
    /// ⌥ previews Swap here (#2885).
    @Published private(set) var optionHeld = false
    /// ⇧⌥⌘⌃ held now, stale or not, for Tab's and the opener's hints.
    @Published private(set) var pressedModifiers: NSEvent.ModifierFlags = []
    /// Bumped each time the panel becomes key; the field focuses.
    @Published private(set) var fieldFocusRequests = 0

    func requestFieldFocus() { fieldFocusRequests += 1 }
    /// What the field holds while Save as New Profile… names a
    /// profile, until ↩ saves or Esc returns to picking (#2359
    /// ruling 3); nil while picking, and cleared with the side.
    @Published var naming: ProfileNaming?
    /// Bumped as naming starts: the field selects its pre-fill.
    @Published private(set) var fieldSelectAllRequests = 0

    func requestFieldSelectAll() { fieldSelectAllRequests += 1 }

    /// Set when a close starts its fade; keys stop counting.
    @Published private(set) var leaving = false

    func leave() { leaving = true }
    /// Where the pointer last moved, so a row sliding under a
    /// still pointer lifts nothing (#2229).
    private var lastPointer: CGPoint
    /// The item the pointer lifts, grey; never the selection
    /// (#2365).
    @Published private(set) var hover: JumpHover?

    func clearHover() {
        if hover != nil { hover = nil }
    }

    /// A key, a re-rank or a side switch slides items under a still
    /// pointer: the lift clears until the next real move (#2365).
    func restPointer() {
        lastPointer = currentPointer()
        clearHover()
    }

    /// Lifts `target` on a real pointer move; an item sliding under
    /// a still one drops the lift instead.
    func noteHover(_ target: JumpHover, pointer: CGPoint) {
        if pointer != lastPointer {
            lastPointer = pointer
            if hover != target { hover = target }
        } else if hover != target {
            clearHover()
        }
    }

    /// Lifts `target` where it sits inside `container`, which took
    /// the same pointer move first.
    func noteHover(
        _ target: JumpHover,
        pointer: CGPoint,
        inside container: JumpHover?
    ) {
        if pointer == lastPointer, hover == container {
            hover = target
        } else {
            noteHover(target, pointer: pointer)
        }
    }
    /// The pointer now — the panel's one live read; a test pins
    /// it, and passes `pointer:` to `init`.
    static let livePointer: () -> CGPoint = { NSEvent.mouseLocation }
    var currentPointer = JumpModel.livePointer
    /// Each side's own chord, read from the live bindings when the
    /// panel opens; a side with none bound is absent (#2245).
    @Published var chords: [JumpScope: String] = [:]
    /// The last-app opener from the live bindings, which the
    /// Windows footer names and lights; nil where it is unbound
    /// (#3159, #3667).
    @Published var lastAppCombo: KeyCombo?
    /// The live settings the panel draws: its glass, its paint and
    /// the layout tiles, kept current while it is open (#2604).
    @Published var settings = TilingSettings()
    /// Each app's icon, read as it first shows.
    @Published var icons: [pid_t: NSImage]
    /// The most rows the list shows before it scrolls.
    let rowCap: Int
    /// Where the panel opens: each side's width and height limits
    /// (#3570).
    let room: JumpPanelRoom
    /// The tallest a growing side's content stands between the
    /// field and the footer: `JumpPanelController.sheetCap(in:_:)`
    /// over `room` unless a test pins it.
    let sheetCap: CGFloat
    /// The field row's width, every side's least width:
    /// `room.fieldWidth` unless a test pins it.
    let panelWidth: CGFloat

    var onPick: (JumpEntry, JumpPick) -> Void = { _, _ in }
    /// A pick Core refuses at the press: what VoiceOver hears. The
    /// controller sounds it and announces it (#2885).
    var onRefuse: (String) -> Void = { _ in }
    /// A ↩ chord that picks nothing: the system beep, never the
    /// refusal sound (#2931 ▸ Ruling 4).
    var onDeadKey: () -> Void = {}
    /// Core's refusals read at the press, so a row the snapshot
    /// refused that now goes ahead reaches the verb; the controller
    /// wires Core's, a test keeps the snapshot's.
    var swapRefusal: (JumpEntry) -> JumpSwapBlock? = { $0.swapBlock }
    var moveRefusal: (JumpEntry) -> JumpMoveBlock? = { $0.moveBlock }
    /// Core's answer for an Applications row's ↩ (#3704).
    var openRefusal: (String) -> JumpOpenBlock? = { _ in nil }
    /// Why the refused Applications row would not open, which it
    /// shows while `revealedRow` is that row.
    @Published var appRefusal: JumpOpenBlock?
    /// Core's answer for ⌘↩ (#3704).
    var newWindowRefusal: (JumpNewWindowTarget) -> JumpOpenBlock? = {
        _ in nil
    }
    /// Opens a new window of an app; the panel closes first.
    var onNewWindow: (JumpNewWindowTarget) -> Void = { _ in }
    /// Opens an Applications row's app; the panel closes first.
    var onOpenApp: (String) -> Void = { _ in }
    /// ⌘Q, ⌘H and ⌘W (#3951), and the controller's side of them.
    @Published var acts = JumpActs()
    var actDoors = JumpActDoors()
    /// The keys that pick as they are let go; nil: stays open (#3964).
    @Published var release: JumpRelease?
    /// The row whose refused press swells its reason, for a beat.
    @Published var refusedRow: Int?
    /// The row a refused press showed its reason on, until the
    /// modifier that named the pick is let go.
    @Published var revealedRow: Int?
    var onClose: () -> Void = {}
    var onAnnounce: (String) -> Void = { _ in }
    var onResultsChange: () -> Void = {}
    /// The app strip appeared or left: the panel's height slides
    /// to it, at once under Reduce Motion (#3168).
    var onStripToggle: () -> Void = {}
    /// The panel's height glides to the new scope.
    var onScopeChange: () -> Void = {}
    /// Reads the View side's lines now.
    var loadView: () -> ViewPickList = {
        ViewPickList(layout: nil, kiwiVisionOn: false, items: [:])
    }
    var onApplyView: (ViewPickList.Pick) -> Void = { _ in }
    /// The name a save writes for what was typed, nil where it
    /// names no profile (`ProfileManager.newProfileName`).
    var newProfileName: (String) -> String? = { $0.isEmpty ? nil : $0 }
    /// Saves the live arrangement as the named profile; whether it
    /// landed.
    var onSaveProfile: (String) -> Bool = { _ in true }
    var onKeep: () -> Void = {}
    /// Reads the whole desk now (#1229).
    var loadDesktops: () -> DesktopOverview = {
        DesktopOverview(screens: [], yours: nil)
    }
    var loadIcons: (Set<pid_t>) -> [pid_t: NSImage] = { _ in [:] }
    /// Runs a Desktops pick; the panel closes first.
    var onDesktopsAction: (DesktopsAction) -> Void = { _ in }
    /// ⌘, there: Settings ▸ Profiles, whose card binds Desktops.
    var onDesktopsSettings: () -> Void = {}
    /// ⌘, on the View side: the Settings page of the line.
    var onViewSettings: (ViewPickList.Line, ViewPickList.Item?) -> Void =
        { _, _ in }
    /// Reads the active layer's shortcuts now; nil where
    /// `init.lua` owns them.
    var loadShortcuts: () -> ShortcutsReference? = { nil }
    var onEditShortcuts: () -> Void = {}

    init(
        snapshot: JumpSnapshot,
        candidates: [JumpAppCandidate] = [],
        icons: [pid_t: NSImage],
        rowCap: Int,
        room: JumpPanelRoom = JumpPanelController.room(
            visible: JumpPanelController.fallbackVisible,
            area: JumpPanelController.fallbackVisible
        ),
        sheetCap: CGFloat? = nil,
        panelWidth: CGFloat? = nil,
        modifiers: NSEvent.ModifierFlags = [],
        pointer: CGPoint? = nil
    ) {
        list = JumpList(snapshot: snapshot, candidates: candidates)
        lastPointer = pointer ?? Self.livePointer()
        self.icons = icons
        self.rowCap = rowCap
        self.room = room
        self.sheetCap =
            sheetCap ?? JumpPanelController.sheetCap(in: room, .grows)
        self.panelWidth = panelWidth ?? room.fieldWidth
        noteModifiers(modifiers)
    }

    var query: String {
        get {
            switch scope {
            case .windows: return list.query
            case .shortcuts: return shortcuts?.query ?? ""
            case .view: return naming?.text ?? view?.query ?? ""
            case .desktops: return desktops?.query ?? ""
            }
        }
        set {
            guard newValue != query else { return }
            endActNotice()
            if isNaming {
                typeName(newValue)
                return
            }
            // What re-ranks under the pointer is no pointer move.
            restPointer()
            switch scope {
            case .windows: break
            case .shortcuts:
                setShortcutQuery(newValue)
                return
            case .view:
                setViewQuery(newValue)
                return
            case .desktops:
                setDesktopsQuery(newValue)
                return
            }
            let stripWas = list.stripShown
            list.setQuery(newValue)
            listChanged(stripWas: stripWas)
            onAnnounce(resultsSpoken)
        }
    }

    /// Switches to `scope` with every query cleared (owner
    /// ruling, #2229) — a query means different things in each.
    /// View and Shortcuts read their content fresh.
    func setScope(_ scope: JumpScope) {
        guard scope != self.scope else { return }
        stayOpen()
        naming = nil
        if scope == .view { view = loadView() }
        if scope == .shortcuts {
            // Each entry sets the width and the columns afresh.
            shortcutCount = nil
            shortcuts = ShortcutsSheet(reference: loadShortcuts())
        }
        // ⇥ or a side switch discards a carry (#1229).
        desktops = nil
        if scope == .desktops { enterDesktops() }
        // Every side switch lands Windows as a fresh open (#3769).
        list.rest()
        view?.setQuery("")
        shortcuts?.setQuery("")
        self.scope = scope
        restPointer()
        onScopeChange()
        onAnnounce(scope.title)
    }

    /// A click selects the row, then does what ↩ does on it
    /// (#2365).
    func clickRow(_ index: Int, pick: JumpPick) {
        guard scope == .windows else { return }
        guard index >= 0, index < list.rowCount else { return }
        endActNotice()
        list.select(index)
        self.pick(index, pick)
    }
    /// Modifiers still held from the chord that opened or stepped
    /// the panel: none counts for a pick until it is let go (#3168).
    @Published private(set) var staleModifiers: NSEvent.ModifierFlags = []

    /// The opener or a step fired with `flags` held.
    func latchOpener(_ flags: NSEvent.ModifierFlags) {
        staleModifiers = flags.intersection(
            [.shift, .option, .command, .control]
        )
        noteModifiers(flags)
    }

    func noteModifiers(_ held: NSEvent.ModifierFlags) {
        // A modifier let go is fresh from then on.
        staleModifiers.formIntersection(held)
        let pressed = held.intersection(
            [.shift, .option, .command, .control]
        )
        if pressed != pressedModifiers { pressedModifiers = pressed }
        let flags = pickModifiers(held)
        let command = flags.contains(.command)
        let shift = flags.contains(.shift)
        let option = flags.contains(.option)
        if command != commandHeld { commandHeld = command }
        if shift != shiftHeld { shiftHeld = shift }
        if option != optionHeld { optionHeld = option }
        if !shift, !option, !command, revealedRow != nil {
            revealedRow = nil
        }
    }

    /// The app strip's one door into the list (#3135): a tile slides
    /// rows under a still pointer, as a key does.
    func moveStrip(_ move: (inout JumpList) -> Void) {
        // Read again under another side (#3951), it draws nothing.
        guard scope == .windows else { return move(&list) }
        restPointer()
        let stripWas = list.stripShown
        move(&list)
        listChanged(stripWas: stripWas)
    }

    func move(by delta: Int, wrap: Bool = false) {
        let before = list.selection
        list.step(delta, wrap: wrap)
        guard list.selection != before else { return }
        if let match = list.selected {
            onAnnounce(JumpRowText.spoken(match.entry))
        } else if let app = list.selectedApp {
            onAnnounce(JumpAppText.spoken(app.app))
        }
    }
}
