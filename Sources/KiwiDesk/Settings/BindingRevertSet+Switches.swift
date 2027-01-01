import Foundation
import KiwiDeskCore

extension BindingRevertSet {
    /// `draft` with what a delete of layer `name` took from its other
    /// layers, as `baseline` has it: the rows that switch to it and the
    /// end keys of a sequence that do (#4582). `taken` are the rows that
    /// stay away, since another one has their chord now; `trashed`, ones
    /// that left ahead of the delete, stay away too.
    static func restoreSwitches(
        to name: String,
        draft: [KeyLayer],
        baseline: [KeyLayer],
        trashed: Set<UUID>
    ) -> (layers: [KeyLayer], back: [UUID], taken: [UUID]) {
        let switchTo = KeyLayerEdits.switchLua(name)
        let cut = KeyLayerEdits.deleteLayer(in: baseline, named: name)
        let left = Set(cut.flatMap(\.bindings).map(\.id))
        var layers = draft
        var back: [UUID] = []
        var taken: [UUID] = []
        for at in layers.indices where layers[at].name != name {
            let was = baseline.first { $0.name == layers[at].name }
            var rows = layers[at].bindings
            for (place, row) in (was?.bindings ?? []).enumerated() {
                if let held = rows.firstIndex(where: { $0.id == row.id }) {
                    guard row.isSequence, rows[held].isSequence else {
                        continue
                    }
                    rows[held] = rows[held].restoringEndKeys(of: row) {
                        $0.lua == switchTo
                    }
                } else if !left.contains(row.id), !trashed.contains(row.id) {
                    let isTaken = rows.contains {
                        KeyCombo.equivalent($0.combo, row.combo)
                            || NavigationChords.sameAction($0, row)
                    }
                    guard row.combo.isEmpty || !isTaken else {
                        taken.append(row.id)
                        continue
                    }
                    rows.insert(row, at: min(place, rows.count))
                    back.append(row.id)
                }
            }
            layers[at].bindings = rows
        }
        return (layers, back, taken)
    }
}
