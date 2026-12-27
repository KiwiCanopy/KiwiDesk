import Foundation
import KiwiDeskCore

/// The trash of one of an action's shared keys (#4312). A removal
/// filed under the action cannot say which key it was, so it is filed
/// under the row, and laid over the files ahead of the layer pass,
/// while the rows still have their stored names and chords.
extension SettingsModel {
    /// Files `removal` for `binding`'s own row where the action it was
    /// opened as has several shared keys; false where it has not.
    func recordRowRemoval(
        _ binding: KeyBinding,
        _ removal: RuleRemoval
    ) -> Bool {
        guard let row = storedRow(binding.id),
            let shared = ruleReachStored?.keyLayers.baseValues(row.key),
            shared.count > 1, shared.contains(row.value)
        else { return false }
        reachEdits.rowRemovals[binding.id] = removal
        return true
    }

    /// The files without the rows the draft's trash took. A row back
    /// on the page is not removed, and a deleted layer takes its own.
    func rowRemovalPass(
        _ snapshot: inout RuleReachSnapshot,
        _ edits: RuleReachEdits,
        editing: String
    ) throws {
        guard !edits.rowRemovals.isEmpty else { return }
        let onPage = Set(config.layers.flatMap(\.bindings).map(\.id))
        let opened = Set(cleanConfig.layers.flatMap(\.bindings).map(\.id))
        // A new row on a trashed one's chord puts it back; a staged
        // base switch moved that chord too (#2460).
        let switched = revertBaseline.flatMap(\.bindings)
        func isBack(_ row: KeyBinding, _ layer: String) -> Bool {
            let chords =
                [row.combo]
                + switched.filter { $0.id == row.id }
                .map(\.combo)
            return config.layers.contains { page in
                savedLayerName(page.name) == layer
                    && page.bindings.contains {
                        !opened.contains($0.id) && $0.lua == row.lua
                            && chords.contains($0.combo)
                    }
            }
        }
        for layer in cleanConfig.layers
        where edits.deletedLayers[layer.name] == nil {
            for row in layer.bindings
            where !onPage.contains(row.id) && !isBack(row, layer.name) {
                guard let removal = edits.rowRemovals[row.id],
                    let key = RuleReachTable<String>.key(
                        of: row,
                        layer: layer.name
                    )
                else { continue }
                try snapshot.removeKeyRow(
                    key,
                    value: RuleReachTable<String>.value(of: row),
                    removal: removal,
                    editing: editing
                )
            }
        }
    }

    /// The key and value the page's row `id` was opened with.
    private func storedRow(_ id: UUID) -> (key: String, value: String)? {
        for layer in cleanConfig.layers {
            guard let row = layer.bindings.first(where: { $0.id == id }),
                let key = RuleReachTable<String>.key(
                    of: row,
                    layer: layer.name
                )
            else { continue }
            return (key, RuleReachTable<String>.value(of: row))
        }
        return nil
    }
}
