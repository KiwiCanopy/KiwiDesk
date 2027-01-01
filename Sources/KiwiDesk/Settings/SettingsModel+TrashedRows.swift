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
    /// shortcut base.
    private func trashedSwitches(_ edits: RuleReachEdits)
        -> Set<LayerGestureKey>
    {
        let trashed = edits.removal[.gesture] ?? [:]
        guard !trashed.isEmpty else { return [] }
        let changed = edits.deletedLayers.values.reduce(
            Set<LayerGestureKey>()
        ) { $0.union($1.gestures) }
        return changed.filter { file in
            let page =
                edits.layers.first { $0.value.stored == file.layer }?.key
                ?? file.layer
            let moved = switchedShortcutBase.flatMap {
                ShortcutBase.moved(file.key, to: $0)
            }
            return [file.key, moved].compactMap { $0 }.contains {
                trashed[LayerGestureKey(page, $0).spelling] != nil
            }
        }
    }
}
