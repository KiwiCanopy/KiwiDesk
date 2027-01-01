import Foundation
import KiwiDeskCore

extension SettingsModel {
    /// What `edits` trashed that a layer deleted here would take from
    /// this profile ahead of the encode, which then finds no row to take
    /// from the other profiles.
    func trashedRows(
        _ edits: RuleReachEdits,
        in snapshot: RuleReachSnapshot
    ) -> TrashedRows {
        guard let editing = reachProfile else { return TrashedRows() }
        return TrashedRows(
            keys: snapshot.fileRows(
                Set(edits.keyRemovals.keys),
                opened: cleanConfig.layers,
                of: editing
            ),
            gestures: trashedSwitches(edits)
        )
    }

    /// The gestures trashed ahead of the delete, by their keys in the
    /// files. The draft files the trash under the page's layer name and
    /// shortcut base. Either base's key counts: while the base switches,
    /// the trash is still on the key of the one it leaves, and
    /// `carryGestures` moves it only where this finds the gesture.
    private func trashedSwitches(_ edits: RuleReachEdits)
        -> Set<LayerGestureKey>
    {
        let trashed = edits.removal[.gesture] ?? [:]
        guard !trashed.isEmpty else { return [] }
        let changed = edits.deletedLayers.values.reduce(
            Set<LayerGestureKey>()
        ) { $0.union($1.gestures) }
        return changed.filter { file in
            let page = edits.pageLayer(of: file.layer)
            let moved = ShortcutBase.allCases.compactMap {
                ShortcutBase.moved(file.key, to: $0)
            }
            return ([file.key] + moved).contains {
                trashed[LayerGestureKey(page, $0).spelling] != nil
            }
        }
    }

    /// Gives each shortcut that switches to layer `name`, added again
    /// after it left the page, the id it was opened with, ahead of the
    /// layer's delete. Its trash is over then, and the delete, the layer's
    /// way back and the Save all tell it for the row the files have.
    func takeOpenedIDs(ofSwitchesTo name: String) {
        let switchTo = KeyLayerEdits.switchLua(name)
        let onPage = Set(config.layers.flatMap(\.bindings).map(\.id))
        var left = drafted(cleanConfig, reachEdits).flatMap { layer in
            layer.bindings.filter { !onPage.contains($0.id) }
                .map { KeyRow(layer: layer.name, binding: $0) }
        }
        guard !left.isEmpty else { return }
        var layers = config.layers
        var edits = reachEdits
        for at in layers.indices {
            for index in layers[at].bindings.indices {
                let row = layers[at].bindings[index]
                let asked = KeyRow(
                    layer: layers[at].name,
                    binding: pageRenames.unrenamed(row)
                )
                guard !wasOpened(row.id),
                    row.lua == switchTo
                        || row.endKeys.contains(where: {
                            $0.binding.lua == switchTo
                        }),
                    let match = left.firstIndex(where: {
                        $0.runsAs(asked)
                    })
                else { continue }
                let old = left.remove(at: match).binding
                layers[at].bindings[index] = row.takingIDs(of: old)
                let pick = edits.reach[.key]?[row.id.uuidString]
                edits.dropRows([row.id, old.id])
                edits.reach[.key]?[old.id.uuidString] = pick
            }
        }
        guard
            layers.flatMap(\.bindings).map(\.id)
                != config.layers.flatMap(\.bindings).map(\.id)
        else { return }
        config.layers = layers
        reachEdits = edits
    }

    /// Ends the trash of each saved gesture that switches to layer `name`
    /// and is on the page again, ahead of the layer's delete: the layer's
    /// way back would take the gesture for one still trashed.
    func endTrash(ofGesturesTo name: String) {
        for saved in savedSwitches(to: name)
        where config.gesture[saved.now.layer][saved.now.key] == saved.entry {
            reachEdits.removal[.gesture]?[saved.now.spelling] = nil
        }
    }
}

extension KeyBinding {
    /// This row under the ids of `old`, which runs the same, its steps'
    /// with it.
    fileprivate func takingIDs(of old: KeyBinding) -> KeyBinding {
        var row = self
        row.id = old.id
        if let steps, let others = old.steps, steps.count == others.count {
            row.steps = zip(steps, others).map { $0.takingIDs(of: $1) }
        }
        return row
    }
}

extension RuleReachEdits {
    /// The page's name of the layer the files have as `stored`.
    func pageLayer(of stored: String) -> String {
        layers.first { $0.value.stored == stored }?.key ?? stored
    }
}
