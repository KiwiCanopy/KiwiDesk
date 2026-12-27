import KiwiDeskCore

/// The shortcut half of `encodeReach`.
extension SettingsModel {
    /// `snapshot`'s key table with the rows of `layers` encoded, the
    /// page and its templates noted on `snapshot`.
    func encodeKeys(
        _ snapshot: inout RuleReachSnapshot,
        page layers: [KeyLayer],
        editing: String
    ) -> RuleReachTable<String> {
        let storedPage = snapshot.storedKeyLayers(for: editing)
        // Through the file's own spelling where it repeats a shared one.
        let page = layers.spellingSequences(
            as: snapshot.fileKeyCopies[editing]?.layers ?? []
        ).spellingSequences(as: storedPage)
        let opened = openedKeyRows
        let stored = snapshot.keyLayers
        let read = snapshot.readPage(
            page,
            opened: opened,
            editing: editing,
            isLoaded: reachIsLoaded,
            picked: reachEdits.ownKeyRows,
            removal: reachEdits.removal[.key] ?? [:]
        )
        var pageTemplates: [String: KeyBinding] = [:]
        RuleReachTable<String>.collectTemplates(
            page,
            into: &pageTemplates
        )
        snapshot.keyTemplates.merge(pageTemplates) { _, page in page }
        let picks = snapshot.carriedReach.merging(
            reachEdits.reach[.key] ?? [:]
        ) { _, picked in picked }
        let reach = LayerRowPicks.scoped(
            picks,
            page: read.filed,
            layers: snapshot.layerTable,
            keys: snapshot.keyLayers,
            editing: editing,
            isLoaded: reachIsLoaded
        )
        var writes: [KeyWrite] = []
        var table = RuleReachDraft.encode(
            snapshot.keyLayers,
            current: read.filed,
            editing: editing,
            isLoaded: reachIsLoaded,
            reach: reach,
            removal: reachEdits.removal[.key] ?? [:]
        ) { _, key, value, reach, removal, _ in
            writes.append(
                KeyWrite(
                    key: key,
                    value: value,
                    reach: reach,
                    removal: removal
                )
            )
        }
        table.applyKeys(writes, editing: editing)
        table.applySharedMoves(
            read.moves,
            stored: stored,
            picks: reach,
            editing: editing
        )
        snapshot.keyPage = KeyPage(
            profile: editing,
            layers: page,
            isLoaded: reachIsLoaded
        )
        // The loaded page's gui.json layers, derived ONCE so the rule
        // write and the globals write read the same base.
        if reachIsLoaded {
            snapshot.pageKeyBase = table.keyLayerBase(
                page: page,
                editing: editing,
                storedPage: storedPage,
                storedBase: snapshot.storedKeyBase,
                opened: opened,
                templates: snapshot.keyTemplates
            )
        }
        return table
    }
}
