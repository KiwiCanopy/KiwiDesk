import KiwiDeskCore

/// Why a KiwiShelf master shows no selection (#4152 ▸ lane 6), and
/// so which card its caption links to. Derived on every read, never
/// stored.
enum BarMasterSplit: Equatable {
    /// Bars, or a screen or area this setup lists, differ.
    case eachBar
    /// Only the Pocket's own value differs.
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
        let bars =
            [settings.spaceBarStyle.visibility]
            + settings.appBarHosts.map(\.visibility)
        let listed = screenShowKeys(.space).union(screenShowKeys(.app))
        guard Set(bars).count == 1, listed.isEmpty else { return .eachBar }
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
        return settings.ownShelfEdge == nil || listed
            ? .eachBar : .otherSetup
    }

    /// Whether a screen or area this setup lists puts `bar` on an
    /// edge other than its own.
    private func listsOwnEdge<Bar: ScreenEdged>(_ bar: Bar) -> Bool {
        bar.edgeOverride.contains {
            $0.value != bar.edge && screenOrder.holds(raw: $0.key)
        }
    }
}
