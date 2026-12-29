import KiwiDeskCore

/// Deleting and renaming a layer across the profiles that have it
/// (#2022): delete asks how far, rename reaches every profile the
/// "Applies to" reading lists and never forks.
extension SettingsModel {
    /// Deletes the page's layer `name`, and every row switching to
    /// it, from this profile alone or from every profile. With no page
    /// there is no such profile, and that delete is refused: the page
    /// is the shared layers (#4371).
    func deleteLayer(_ name: String, _ removal: RuleRemoval) {
        guard name != KeyLayer.defaultName,
            removal == .everywhere || reachProfile != nil
        else { return }
        let stored = storedLayer(name)
        var edits = reachEdits
        if let stored { edits.deletedLayers[stored] = removal }
        dropDraftLayer(name, in: &edits)
        reachEdits = edits
    }

    /// The page's layer `name` out of the draft, as a delete and a
    /// revert both stage it (#2412): its rows and every row
    /// switching to it, its edit and its picks.
    func dropDraftLayer(_ name: String, in edits: inout RuleReachEdits) {
        edits.layers[name] = nil
        config.layers = KeybindingCatalog.deleteLayer(
            in: config.layers,
            named: name
        )
        edits.pruneRows(to: config.layers)
        config.gesture = config.gesture.removing(name)
        LayerGesturePicks.deleted(&edits, layer: name)
    }

    /// Renames the page's layer, and its switch rows, in every
    /// profile that has it. A row's own pick stays on it.
    func renameLayer(_ old: String, to new: String) {
        guard old != KeyLayer.defaultName, old != new else { return }
        var edits = reachEdits
        let edit =
            edits.layers.removeValue(forKey: old)
            ?? LayerEdit(stored: storedLayer(old))
        if !edit.isInert(at: new) { edits.layers[new] = edit }
        config.layers = KeybindingCatalog.renameLayer(
            in: config.layers,
            from: old,
            to: new
        )
        config.gesture = config.gesture.renaming(old, to: new)
        LayerGesturePicks.renamed(&edits, from: old, to: new)
        draftLog.entries.move(layer: { $0 == old ? new : $0 }) {
            guard $0.family == .gesture else { return $0 }
            let key = LayerGesturePicks.moved($0.key, from: old, to: new)
            return .init(.gesture, key, arm: $0.arm)
        }
        reachEdits = edits
    }

    /// The first other profile the rename of `old` reaches that
    /// already has a layer named `new`; the page's own name is
    /// `layerOnPageRefusal`'s.
    func layerRenameClash(_ old: String, _ new: String) -> String? {
        guard new != old else { return nil }
        let editing = reachProfile ?? editingProfile ?? activeProfile
        guard let editing, let row = layerReach(old),
            let reach = layeredReach
        else { return nil }
        // A profile left out of a shared layer is reached too: its
        // mark follows the rename, which would merge the layer into
        // a layer of its own by that name.
        let shared = reach.layerTable.base[old] != nil
        return row.profiles.first { profile in
            profile != editing && (shared || row.users.contains(profile))
                && reach.storedKeyLayers(for: profile).contains {
                    $0.name == new
                }
        }
    }

    /// How many shortcuts a delete of `name` takes from THIS page:
    /// its own rows and every row here that switches to it. Another
    /// profile's copy is named by the message's second sentence,
    /// never counted, since its rows may differ.
    func layerDeleteCount(_ name: String) -> Int {
        let switchTo = KeybindingCatalog.switchLayerCommand(name).lua
        let own = config.layers.first { $0.name == name }?.bindings.count
        let switches = config.layers.reduce(0) { total, layer in
            total + layer.actionBindings.filter { $0.lua == switchTo }.count
        }
        return (own ?? 0) + switches
    }

    /// Whether a delete of `name` asks first: it does unless the
    /// layer holds only the app-chrome rows, nothing switches to it
    /// and no other profile has it.
    func layerDeleteAsks(_ name: String) -> Bool {
        let chrome = Set(DefaultKeybindings.appChromeRows().map(\.lua))
        let rows = config.layers.first { $0.name == name }?.bindings ?? []
        let switchTo = KeybindingCatalog.switchLayerCommand(name).lua
        let switches = config.layers.contains { layer in
            layer.actionBindings.contains { $0.lua == switchTo }
        }
        let others =
            layerReach(name).map { $0.users.count > 1 }
            ?? (layerHolders(name) != nil)
        return others || switches || rows.contains { !chrome.contains($0.lua) }
    }

    /// The profiles that have `name` while none is on the page, nil for
    /// no such profile: a rename or a delete rewrites each one's file,
    /// its own keys there too (#4371).
    func layerHolders(_ name: String) -> LayerHolders? {
        guard reachProfile == nil, let table = layeredReach?.layerTable
        else { return nil }
        let names = profileMenuOrder.filter {
            table.profiles.contains($0) && table.resolved(name, for: $0) != nil
        }
        return names.isEmpty
            ? nil : LayerHolders(names: names, total: table.profiles.count)
    }
}
