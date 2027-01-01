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

    /// Drops the trash of each shortcut the page has again, where the
    /// delete of layer `name` is about to take it: a row added again has
    /// another id, and only the page tells that it is back.
    func dropTakenBack(by name: String, in edits: inout RuleReachEdits) {
        guard let trashed = edits.removal[.key], !trashed.isEmpty
        else { return }
        let switchTo = KeyLayerEdits.switchLua(name)
        func rows(_ layers: [KeyLayer]) -> [KeyRow] {
            layers.flatMap { layer in
                layer.bindings.map { KeyRow(layer: layer.name, binding: $0) }
            }
        }
        let leaving = rows(config.layers).filter {
            KeyLayer(name: name, bindings: [$0.binding]).actionBindings
                .contains { $0.lua == switchTo }
        }
        for row in rows(drafted(cleanConfig, edits))
        where trashed[row.binding.id.uuidString] != nil
            && leaving.contains(where: { $0.runsAs(row) })
        {
            edits.removal[.key]?[row.binding.id.uuidString] = nil
        }
    }
}

extension RuleReachEdits {
    /// The page's name of the layer the files have as `stored`.
    func pageLayer(of stored: String) -> String {
        layers.first { $0.value.stored == stored }?.key ?? stored
    }
}
