import Foundation
import KiwiDeskCore

extension Array where Element == KeyLayer {
    /// Gives each binding the id of its equal in `drafted`, its steps'
    /// ids with it, so a reload keeps the row being edited (#4152), and
    /// one that only reads otherwise the id of the row it runs as. One
    /// on another chord takes the id of the one row left of its action.
    /// Ids are the draft's own: decoding mints new ones, and equality
    /// ignores them. A row left over whose id another took here gets a
    /// new one, so no two rows share one (#4312).
    mutating func keepIDs(of drafted: [KeyLayer]) {
        var given: Set<KeyBinding.ID> = []
        var loose: [(layer: Int, row: Int)] = []
        for index in indices {
            var rows = self[index].bindings
            var left =
                drafted.first { $0.id == self[index].id }?.bindings ?? []
            var open = [Int](rows.indices)
            // Each id once: two equal bindings stay two rows.
            open.removeAll { row in
                guard let match = left.firstIndex(of: rows[row])
                else { return false }
                rows[row] = left.remove(at: match)
                given.insert(rows[row].id)
                return true
            }
            open.removeAll { row in
                guard
                    let match = left.firstIndex(where: rows[row].sameAction)
                else { return false }
                rows[row].id = left.remove(at: match).id
                given.insert(rows[row].id)
                return true
            }
            let name = self[index].name
            func key(_ row: KeyBinding) -> String? {
                RuleReachTable<String>.key(of: row, layer: name)
            }
            let keys = open.map { key(rows[$0]) }
            for (row, action) in zip(open, keys) {
                let gone = left.filter { action != nil && key($0) == action }
                if gone.count == 1, keys.filter({ $0 == action }).count == 1 {
                    rows[row].id = gone[0].id
                    given.insert(gone[0].id)
                } else {
                    loose.append((index, row))
                }
            }
            self[index].bindings = rows
        }
        for (layer, row) in loose
        where given.contains(self[layer].bindings[row].id) {
            self[layer].bindings[row].id = UUID()
        }
    }
}
