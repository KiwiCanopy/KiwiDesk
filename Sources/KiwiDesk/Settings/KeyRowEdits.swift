import Foundation
import KiwiDeskCore

/// The draft's choices for shortcut rows, by the row's id (#4312).
extension RuleReachEdits {
    var keyPicks: [UUID: RuleReach] {
        Self.byRow(reach[.key]).mapValues(\.reach)
    }
    var keyRemovals: [UUID: RuleRemoval] { Self.byRow(removal[.key]) }

    private static func byRow<V>(_ map: [String: V]?) -> [UUID: V] {
        (map ?? [:]).reduce(into: [:]) { result, held in
            if let id = UUID(uuidString: held.key) { result[id] = held.value }
        }
    }

    /// Drops a pick whose row left the page and a removal whose row is
    /// back on it: neither says anything any more, and either would
    /// hold the draft dirty.
    mutating func pruneRows(to layers: [KeyLayer]) {
        let onPage = Set(layers.flatMap(\.bindings).map(\.id.uuidString))
        reach[.key] = reach[.key]?.filter { onPage.contains($0.key) }
        removal[.key] = removal[.key]?.filter { !onPage.contains($0.key) }
    }

    /// Drops the picks, removals and released keys of the rows `ids`.
    mutating func dropRows(_ ids: some Sequence<UUID>) {
        for id in ids {
            reach[.key]?[id.uuidString] = nil
            removal[.key]?[id.uuidString] = nil
            releasedKeys.remove(id)
        }
    }
}
