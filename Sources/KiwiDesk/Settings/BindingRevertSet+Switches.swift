import Foundation
import KiwiDeskCore

extension BindingRevertSet {
    /// What a deleted layer or lens took with it beyond its own rows.
    struct Cut {
        /// Whether a key runs the deleted one.
        let names: (KeyBinding) -> Bool
        /// The saved layers without it.
        let left: [KeyLayer]

        /// The switches to layer `name`, out of `baseline`.
        static func layer(_ name: String, of baseline: [KeyLayer]) -> Cut {
            let switchTo = KeyLayerEdits.switchLua(name)
            return Cut(
                names: { $0.lua == switchTo },
                left: KeyLayerEdits.deleteLayer(in: baseline, named: name)
            )
        }

        /// The toggles of lens `name`, out of `baseline`.
        static func lens(_ name: String, of baseline: [KeyLayer]) -> Cut {
            Cut(
                names: { KeybindingCatalog.names($0, name) },
                left: KeybindingCatalog.deleteLens(in: baseline, named: name)
            )
        }
    }

    /// `draft` with what `cut` took, as `baseline` has it: the rows, and
    /// the end keys of a sequence (#4582). `taken` are the rows that stay
    /// away, since another one has their chord or action now; `gone`, rows
    /// and end keys that left ahead of the delete, stay away too.
    /// `changed` are the sequences another end key keeps one of theirs
    /// off.
    static func restoreSwitches(
        _ cut: Cut,
        draft: [KeyLayer],
        baseline: [KeyLayer],
        gone: Set<UUID>
    ) -> (
        layers: [KeyLayer], back: [UUID], taken: [UUID], changed: [UUID]
    ) {
        let left = Set(cut.left.flatMap(\.bindings).map(\.id))
        var layers = draft
        var back: [UUID] = []
        var taken: [UUID] = []
        var changed: [UUID] = []
        for at in layers.indices {
            guard
                let was = baseline.first(where: { $0.name == layers[at].name })
            else { continue }
            let held = layers[at].bindings
            var rows = held
            for (place, row) in was.bindings.enumerated() {
                if let at = rows.firstIndex(where: { $0.id == row.id }) {
                    guard row.isSequence, rows[at].isSequence else { continue }
                    let isBack = { (key: KeyBinding) in
                        cut.names(key) && !gone.contains(key.id)
                    }
                    rows[at] = rows[at].restoringEndKeys(
                        of: row,
                        where: isBack
                    )
                    let keys = Set(rows[at].endKeys.map(\.binding.id))
                    if row.endKeys.map(\.binding).contains(where: {
                        isBack($0) && !keys.contains($0.id)
                    }) {
                        changed.append(row.id)
                    }
                } else if !left.contains(row.id), !gone.contains(row.id) {
                    // Two saved rows may run one action, so the action is
                    // looked for among the draft's rows alone.
                    let isTaken =
                        rows.contains {
                            KeyCombo.equivalent($0.combo, row.combo)
                        }
                        || held.contains {
                            NavigationChords.sameAction($0, row)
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
        return (layers, back, taken, changed)
    }
}

extension SettingsModel {
    /// Makes each sequence of `ids` this profile's own: the others keep
    /// theirs, whose end key a newer one took here (#4582). A sequence
    /// whose reach the user picked goes where they said.
    func keepSequencesHere(_ ids: [UUID], in edits: inout RuleReachEdits) {
        guard let editing = reachProfile else { return }
        for id in ids where edits.reach[.key]?[id.uuidString] == nil {
            edits.reach[.key, default: [:]][id.uuidString] =
                .listed([editing])
        }
    }
}
