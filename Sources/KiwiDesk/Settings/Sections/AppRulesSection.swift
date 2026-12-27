import KiwiDeskCore
import SwiftUI

/// Whole App ▸ App Rules settings section (#68 §3.11, #1608).
///
/// Two lists over their own stores: which Space an app's windows
/// open in — one row per app and title pattern (#3341) — and which
/// of its windows float. A pattern scopes the row it sits in
/// (`docs/design-decisions.md` ▸ App rules).
struct AppRulesSection: View {
    @ObservedObject var model: SettingsModel
    /// Restore keyboard focus after deleting a row (#816), one
    /// per list: an app may sit in both.
    @FocusState var returningSpaceRow: String?
    @FocusState var returningFloatRow: String?
    @FocusState var returningTileRow: String?
    /// The app whose pattern editor is open. Owned here, not by
    /// the row, because a row composing its first pattern may
    /// hold no stored rule and `floatApps` is derived from the
    /// store — without this the list drops the row mid-gesture
    /// (#1022). It names at most one row and holds no value.
    @State var composingTitles: String?
    /// The Space card's one open title popover (#3373), owned here
    /// so the card has one at a time and a reload closes it.
    @State var composingSpace: SpaceComposer?
    @State var newSpaceApp = ""
    @State var newFloatingApp = ""
    @State var newTileApp = ""
    /// The page's width, read outside its scroll view: a row too wide
    /// for the page widens that view and all it holds.
    @State var pageWidth: CGFloat?
    /// That width less an always-visible scroll bar.
    @State var scrollerBound: CGFloat?
    /// The row an add just made, scrolled to and focused once it is
    /// drawn, since the live sort moves it away from the picker
    /// (#3450).
    @State var revealedRow: RowReveal?
    /// The Tile exceptions drawer, nil until the user moves it:
    /// it opens on arrival while a Tile rule exists (#4152).
    @State var tileExceptionsOpen: Bool?
    @Environment(\.kiwiDeskReduceMotion) private var reduceMotion

    init(model: SettingsModel) {
        self.model = model
    }

    #if DEBUG
        /// A section an add has just asked to reveal `row`, for a
        /// test that cannot drive the picker's menu: a tracked menu
        /// ends the test process.
        init(model: SettingsModel, revealing row: RowReveal) {
            self.model = model
            _revealedRow = State(initialValue: row)
        }
    #endif

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                SettingsPageColumn {
                    spaceList
                    floatList
                    automaticList
                }
            }
            .scrollPageWidth($pageWidth)
            .legacyScrollerGutter($scrollerBound)
            .task(id: revealedRow) {
                guard let reveal = revealedRow else { return }
                await self.reveal(reveal, proxy)
            }
        }
        // The composing row belongs to the draft it was opened in.
        // Every reload — an edit-target switch, a Revert — replaces
        // the draft's baseline, and a slot carried across one lists
        // an empty row, editor open, in a draft that never had it.
        .onChange(of: model.cleanConfig) {
            composingTitles = nil
            composingSpace = nil
        }
    }

    /// The list card holding `app`'s rule — the Space list first —
    /// where a bar menu's App Rules… lands (#1518): the Automatic
    /// floating card for a Tile rule, or for an app a guess floats
    /// (#2173); nil for any other app, which lands on the page and
    /// creates none.
    @MainActor
    static func card(
        holding app: String,
        in model: SettingsModel
    ) -> SettingsControl? {
        let app = app.lowercased()
        if SpaceRuleRows.apps(model.config).contains(app) {
            return SettingsCatalog.appRules.spaceList
        }
        let floats = model.config.floatRules.map(FloatFacet.appSegment(of:))
        if floats.contains(AppTitleRule.appKey(app)) {
            return SettingsCatalog.appRules.floatList
        }
        let tiles = model.config.tileRules.map(FloatGuess.normalizedRule)
        if tiles.contains(app) || model.core.floatsOnGuess(app: app) {
            return SettingsCatalog.appRules.automaticList
        }
        return nil
    }

    /// The area's census gates, from one construction site for
    /// both lists and every row.
    var gates: AppRulesGates {
        AppRulesGates(config: model.config)
    }

    /// Whether the rows draw their profile buttons (#1393).
    var showsReach: Bool { model.offersReachColumn }

    /// With both lists empty the card says what an unruled app
    /// does — once, for the whole area.
    var hasNoRules: Bool { spaceApps.isEmpty && floatApps.isEmpty }

    /// Sorted by display name, then bundle id for a stable tie.
    func sortedByName(_ set: Set<String>) -> [String] {
        let names = Dictionary(
            uniqueKeysWithValues: set.map {
                ($0, KeybindingCatalog.displayName(forBundleID: $0))
            }
        )
        return set.sorted { lhs, rhs in
            let order = (names[lhs] ?? lhs)
                .localizedCaseInsensitiveCompare(names[rhs] ?? rhs)
            if order == .orderedSame { return lhs < rhs }
            return order == .orderedAscending
        }
    }

    /// A row's scroll anchor, one id space per list: an app may sit
    /// in more than one.
    static func anchor(_ list: RuleList, _ key: String) -> String {
        list.rawValue + ":" + key
    }

    enum RuleList: String { case space, float, tile }

    /// An added row: the list it sits in and its focus key.
    struct RowReveal: Equatable {
        let list: RuleList
        let key: String
    }

    /// Scrolls to the added row, again once layout settles (a yield
    /// does not promise it, `SettingsView.reveal`), then hands it
    /// focus through the destination a deletion uses (#816), now
    /// that the row is drawn, and lights it with search's landing
    /// flash (#3490).
    private func reveal(_ row: RowReveal, _ proxy: ScrollViewProxy) async {
        let anchor = Self.anchor(row.list, row.key)
        proxy.scrollTo(anchor, anchor: .center)
        try? await Task.sleep(
            nanoseconds: SettingsReveal.nanoseconds(SettingsReveal.settle)
        )
        guard !Task.isCancelled else { return }
        proxy.scrollTo(anchor, anchor: .center)
        switch row.list {
        case .space: returningSpaceRow = row.key
        case .float: returningFloatRow = row.key
        case .tile: returningTileRow = row.key
        }
        await model.flashReveal(anchor, reduceMotion: reduceMotion)
        // A later add cancelled this task and now owns `revealedRow`.
        guard !Task.isCancelled else { return }
        revealedRow = nil
    }

    /// Lower-cased so a hand-typed mixed-case bundle id
    /// (osascript reports `com.apple.Safari`) keys the same as the
    /// normalized `appBundleID` the engine and dropdown use
    /// (#262 review). Refused where the list already holds it.
    func normalized(_ picked: String, in list: [String]) -> String? {
        let app = picked.trimmed.lowercased()
        guard !app.isEmpty, !list.contains(app) else { return nil }
        return app
    }
}
