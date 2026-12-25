import KiwiDeskCore

/// Why a KiwiShelf master shows no selection (#4152 ▸ lane 6): the
/// one answer behind its caption, the card that links to, and its
/// `?`. Derived on every read, never stored.
enum BarMasterSplit: Equatable {
    /// A screen or area this setup lists has a value of its own.
    case perScreen
    /// The bars' own values differ; for Position the Pocket's edge
    /// too, which the same card sets.
    case bars
    /// Only the Pocket's own Show differs.
    case pocket
    /// Only another screen count's stored values differ, which this
    /// page cannot show (#3644).
    case otherSetup
}

extension SettingsModel {
    /// The Show master's split, nil while it has a selection.
    var showMasterSplit: BarMasterSplit? {
        let settings = config.settings
        guard settings.uniformBarVisibility == nil else { return nil }
        let listed = screenShowKeys(.space).union(screenShowKeys(.app))
        guard listed.isEmpty else { return .perScreen }
        let bars =
            [settings.spaceBarStyle.visibility]
            + settings.appBarHosts.map(\.visibility)
        guard Set(bars).count == 1 else { return .bars }
        return settings.ownBarVisibility == nil ? .pocket : .otherSetup
    }

    /// The Position master's split, nil while it has a selection.
    var edgeMasterSplit: BarMasterSplit? {
        let settings = config.settings
        guard settings.uniformShelfEdge == nil else { return nil }
        let listed =
            listsOwnEdge(settings.spaceBarStyle)
            || listsOwnEdge(settings.appBarStyle)
            || listsOwnEdge(settings.kiwishelf.pocketEdges)
        guard !listed else { return .perScreen }
        return settings.ownShelfEdge == nil ? .bars : .otherSetup
    }

    /// Whether a screen or area this setup lists puts `bar` on an
    /// edge other than its own. `ScreenEdged.screensDiffer` counts
    /// another screen count's entries too, which no card here shows.
    func listsOwnEdge<Bar: ScreenEdged>(_ bar: Bar) -> Bool {
        bar.edgeOverride.contains {
            $0.value != bar.edge && screenOrder.holds(raw: $0.key)
        }
    }

    /// A Position row's `?` under All screens: `differ` while a listed
    /// screen or area differs, else that another setup's do (#3644).
    func screenEdgesHelp<Bar: ScreenEdged>(
        _ bar: Bar,
        differ: String
    ) -> String? {
        if listsOwnEdge(bar) { return differ }
        return bar.screensDiffer ? BarsGateHelp.otherSetupDiffers : nil
    }
}
