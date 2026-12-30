import Foundation
import KiwiDeskCore

/// The shortcut picks a layer edit reaches (#2022). A pick is filed
/// under its row's id, which a rename keeps, so only who may hold the
/// row is settled here; `RuleReachEdits.pruneRows` drops those of a
/// deleted layer.
@MainActor
enum LayerRowPicks {
    /// A row pick names only profiles that hold its layer: a tick
    /// left on a profile the layer leaves would rebuild a layer of
    /// one row there. `rows` are the layer's on the page.
    static func keep(
        _ edits: inout RuleReachEdits,
        rows: [KeyBinding],
        holders: Set<String>,
        shared: Bool
    ) {
        for id in rows.map(\.id.uuidString) {
            switch edits.reach[.key]?[id]?.reach {
            case .listed(let members)?:
                edits.reach[.key]?[id]?.reach = .listed(
                    members.intersection(holders)
                )
            case .shared(let joining)?:
                edits.reach[.key]?[id]?.reach =
                    shared
                    ? .shared(joining: joining.intersection(holders))
                    : .listed(holders)
            case nil: break
            }
        }
    }
}
