import Foundation
import KiwiDeskCore

extension Array where Element == KeyLayer {
    /// Gives each binding the id of its equal in `drafted`, its steps'
    /// ids with it, so a reload keeps the row being edited (#4152), and
    /// one that only reads otherwise the id of the row it runs as. One
    /// on another chord takes the id of the one row left of its action.
    /// Ids are the draft's own: decoding mints new ones, and equality
    /// ignores them.
    mutating func keepIDs(of drafted: [KeyLayer]) {
        for index in indices {
            guard let old = drafted.first(where: { $0.id == self[index].id })
            else { continue }
            var left = old.bindings
            var reworded: [Int] = []
            for row in self[index].bindings.indices {
                guard
                    let match = left.firstIndex(
                        of: self[index].bindings[row]
                    )
                else {
                    reworded.append(row)
                    continue
                }
                // Each id once: two equal bindings stay two rows.
                self[index].bindings[row] = left.remove(at: match)
            }
            var moved: [Int] = []
            for row in reworded {
                let binding = self[index].bindings[row]
                if let match = left.firstIndex(where: binding.sameAction) {
                    self[index].bindings[row].id = left.remove(at: match).id
                } else {
                    moved.append(row)
                }
            }
            let name = self[index].name
            func key(_ row: KeyBinding) -> String? {
                RuleReachTable<String>.key(of: row, layer: name)
            }
            let new = moved.map {
                (row: $0, key: key(self[index].bindings[$0]))
            }
            for one in new where one.key != nil {
                let gone = left.filter { key($0) == one.key }
                guard gone.count == 1, let id = gone.first?.id,
                    new.filter({ $0.key == one.key }).count == 1
                else { continue }
                self[index].bindings[one.row].id = id
            }
        }
    }
}
