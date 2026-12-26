import Foundation
import KiwiDeskCore

/// Transient navigation and search reveal state for settings window (#277).
struct SettingsNavigation {
    /// Pending navigation target from search or shortcuts bridge
    /// (#326, #277). A request arriving while the raw Lua editor
    /// shows lingers and resolves when the visual editor returns —
    /// the detail pane is where a scroll target can exist.
    var pendingReveal: SettingsAnchor?
    /// Active highlight flash state (#277).
    private(set) var flash: SettingsFlash?
    private var flashToken = 0
    /// Target anchor ID for scrolling phase of reveal.
    var pendingScroll: String?
    /// Standing target ID from `apply` until the flash ends. One
    /// writer (`SettingsView.apply`), and cleared by the one reveal
    /// task: `endFlash`, which `SettingsModel.flashReveal` alone
    /// calls, or `dropRevealTarget` where its page left first —
    /// the part-1 #326 bug was two observers of one field clearing
    /// in unspecified `onAppear` order.
    private(set) var revealTarget: String?

    mutating func setRevealTarget(_ id: String?) {
        revealTarget = id
    }

    /// Drops a target whose page left before its flash, unless a
    /// later hit replaced it: left standing, it opens its drawer on
    /// every later mount (#4152 ▸ lane 7).
    mutating func dropRevealTarget(_ id: String) {
        guard revealTarget == id else { return }
        revealTarget = nil
    }

    /// Active layout mode tab selection in Layout Defaults — on
    /// the model, not view `@State` (#277): outside code must be
    /// able to set and clear it.
    var layoutModeTab: LayoutMode?

    /// The live preview's window count as last set, which each layout
    /// holds inside its own range when it draws. Here rather than in
    /// the layout's card, which every pick rebuilds; leaving Layout
    /// Defaults resets it (#4152 ▸ lane 7).
    var layoutPreviewWindows = LayoutSchematic.defaultWindowCount

    /// The screen or area Bars & Pocket's Each bar and Pocket edits,
    /// nil for All screens (#3612) — on the model so a landing can
    /// clear it: an area pick swaps out the bar-level rows a hit
    /// names. Leaving Bars clears it too. Read it through
    /// `SettingsModel.activeBarsScope`.
    var barsScope: String? {
        didSet { barsScopeKept = false }
    }

    /// Whether the pick stays listed though nothing lists it any
    /// more: a write on it dropped the last value that did, and a
    /// pick that left with the press would turn the focused row into the one
    /// for every screen (#4152 ▸ lane 6). Any write of `barsScope`
    /// ends it, and so does a new draft (`SettingsModel.reload`).
    var barsScopeKept = false

    /// Whether Screens ▸ Adjust… types in percent (#3517 ruling
    /// 26): it lasts while Settings stays open, across pages, and is
    /// never stored.
    var areaSizesInPercent = false

    /// Selected keybinding layer in Shortcuts — on the model
    /// rather than the section's `@State` (#1127), because a landing
    /// and `shortcutsLayerBindings` read it outside the section. Read
    /// it through `shortcutsLayerSelection`.
    var shortcutsLayer: String? {
        didSet {
            if (oldValue ?? KeyLayer.defaultName) != shortcutsLayerSelection {
                openRow = nil
            }
        }
    }

    /// The selected layer, coalesced ONCE: nothing latches the
    /// field, so a reader spelling the landing itself is how the
    /// `layoutModeTab` pair came to answer `.bsp` in the panel
    /// and `LayoutUsage.mostUsed` in the section (#1127).
    var shortcutsLayerSelection: String {
        shortcutsLayer ?? KeyLayer.defaultName
    }

    /// The Shortcuts page's part (#3184), kept for the window's
    /// session; nil before the first visit. Read it through
    /// `shortcutsSegmentSelection`.
    var shortcutsSegment: ShortcutsSegment? {
        didSet {
            if (oldValue ?? .builtIn) != shortcutsSegmentSelection {
                openRow = nil
            }
        }
    }

    /// Personal's open row (#4152), one on the page;
    /// `SettingsModel+OpenRow` and `+LuaWell` hold its doors.
    var openRow: OpenShortcutRow? {
        didSet {
            if openRow?.id != oldValue?.id { foldedBranches = [] }
        }
    }

    /// The open sequence's branches folded by hand: every one starts
    /// open, each time the sequence opens.
    var foldedBranches: Set<UUID> = []

    /// The Shortcuts page's filter text (#4152): kept across its two
    /// parts and layers, cleared by any landing on a named row.
    var shortcutsFilter = ""

    /// The part shown, coalesced once: Built-in on a first visit.
    var shortcutsSegmentSelection: ShortcutsSegment {
        shortcutsSegment ?? .builtIn
    }

    /// The lens chip selected on KiwiVision, nil for Default —
    /// on the model for the same reason as
    /// `shortcutsLayer`: the page's picture follows it (#2103 ruling
    /// 29). Read it through `kiwiVisionLensSelection(in:)`.
    var kiwiVisionLens: String?

    /// A landing asked for the add-lens popover (#2359 ruling 4);
    /// the lens strip opens it once and clears this.
    var kiwiVisionAddRequested = false

    /// The selected lens's page spelling among `lenses`, nil for
    /// Default or a lens no longer listed.
    func kiwiVisionLensSelection(in lenses: [VisionLens]) -> String? {
        kiwiVisionLens.flatMap { name in
            lenses.first { AppWideSettings.sameLens($0.name, name) }?.name
        }
    }

    /// The Space whose settings stand open under its row (#4152);
    /// `SettingsModel+OpenSpace` holds its doors.
    var openSpace: SpaceID?

    /// The tour's exit asked Simple to open at its Mac Checklist
    /// block (#3290); Simple scrolls there once and clears it.
    var simpleChecklistLanding = false

    /// The look the pointer previews on Simple's Space cards, nil
    /// at rest (#2777).
    var simpleHover: SimplePreviewHover?

    /// A reveal asked the Shortcuts page to build every part, for an
    /// anchor no part is known to hold (#3060); the page takes it
    /// and clears it.
    var shortcutsWholePage = false

    /// Whether the navigation that last moved `destination` — or
    /// changed the What's new trail's shape in place (#2038) —
    /// would have moved focus on the platform's own (#991).
    /// Written from `SettingsInputSource` at two moments only —
    /// `SettingsModel.destination`'s `didSet`, and the trail's
    /// in-place navigations, which move no destination
    /// (`SettingsModel+WhatsNewTrail`) — and meaningful only to a
    /// statement fired BY that write, so a reader at an unpaired
    /// moment would get the verdict for whatever navigated last.
    var navigationMovesFocus = false

    /// Bumped by the trail's Next and × (#2038): the shell, which
    /// outlives the banner, states the focus destination (#996).
    var trailFocusRequest = 0

    /// Resets transient surface selections to default — for window
    /// open and an edit-target switch: moving these off view-local
    /// `@State` (#277) silently promoted a per-visit landing to a
    /// process-lifetime one.
    mutating func resetSurfaces() {
        layoutModeTab = nil
        layoutPreviewWindows = LayoutSchematic.defaultWindowCount
        barsScope = nil
        shortcutsLayer = nil
        shortcutsSegment = nil
        shortcutsFilter = ""
        openRow = nil
        foldedBranches = []
        kiwiVisionLens = nil
        kiwiVisionAddRequested = false
        openSpace = nil
        simpleHover = nil
        simpleChecklistLanding = false
        shortcutsWholePage = false
        // The latch is paired with the write that set it, so it
        // must not outlive the visit — a window re-shown states
        // no destination rather than one the last visit earned.
        navigationMovesFocus = false
    }

    /// Triggers flash highlight for anchor, returning new token (#277).
    mutating func startFlash(_ anchor: String) -> Int {
        flashToken += 1
        flash = SettingsFlash(
            anchor: anchor,
            token: flashToken
        )
        return flashToken
    }

    /// Concludes flash animation if token is still current. Must
    /// be called: `.task(id:)` re-runs on appear, so a value left
    /// standing re-washes the card on every navigation back; the
    /// token keeps a superseded finisher from cancelling.
    mutating func endFlash(token: Int) {
        guard flash?.token == token else { return }
        flash = nil
        revealTarget = nil
    }
}
