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
        let pageKeys = snapshot.readPage(
            page,
            opened: opened,
            editing: editing,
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
        let table = RuleReachDraft.encode(
            snapshot.keyLayers,
            current: pageKeys,
            editing: editing,
            isLoaded: reachIsLoaded,
            reach: LayerRowPicks.scoped(
                picks,
                page: pageKeys,
                layers: snapshot.layerTable,
                keys: snapshot.keyLayers,
                editing: editing,
                isLoaded: reachIsLoaded
            ),
            removal: reachEdits.removal[.key] ?? [:]
        ) {
            $0.applyKey($1, value: $2, reach: $3, removal: $4, editing: $5)
        }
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
