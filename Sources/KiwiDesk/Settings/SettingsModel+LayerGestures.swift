import KiwiDeskCore

/// The gestures beside a draft's layer edits (#4510): what the files
/// have once the draft's renames and deletes are through, which a
/// gesture goes back to, and the layer edit a gesture row is part of.
extension SettingsModel {
    /// The page's saved gestures on the draft's shortcut base, in the
    /// page's layer names: a deleted layer's, and the switches to it,
    /// are gone. Never go back to the saved maps themselves, which may
    /// name a layer the page no longer has.
    func savedGestures(_ edits: RuleReachEdits? = nil) -> LayerGestures {
        let edits = edits ?? reachEdits
        let saved = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        let names = edits.layers.reduce(into: [:]) { names, edit in
            if let stored = edit.value.stored { names[stored] = edit.key }
        }
        return edits.deletedLayers.keys.reduce(saved) {
            $0.removing($1, over: config.shortcutBase)
        }.renaming(names)
    }

    /// A gesture row that changed only because a layer was renamed or
    /// deleted reverts with that layer, as `ownedRevert` rules for a
    /// shortcut; nil for a row of its own change.
    func gestureLayerRevert(_ row: SettingsDiffRow) -> SettingsRowRevert? {
        guard row.key == .shortcuts(.gestureBindings),
            let keys = row.instance.flatMap(GestureRowInstance.init)?.keys
        else { return nil }
        let followed = savedGestures()
        guard
            keys.allSatisfy({
                config.gesture[$0.layer][$0.key] == followed[$0.layer][$0.key]
            })
        else { return nil }
        let was = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        let names = keys.flatMap { key in
            [key.layer]
                + [was, config.gesture].flatMap {
                    $0[key.layer][key.key]?.action?.layerSwitches ?? []
                }
        }
        return names.lazy.compactMap(layerEditRevert).first
    }

    /// The draft's gestures with its layer edits taken out, for a way
    /// back that puts the layers back whole: one that only followed an
    /// edit is as saved, one of its own change names the saved layers.
    func gesturesWithoutLayerEdits() -> LayerGestures {
        let was = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        let followed = savedGestures()
        var stored: [String: String] = [:]
        var pages: [String: String] = [:]
        var draft = config.gesture
        for (page, edit) in reachEdits.layers {
            if let name = edit.stored {
                stored[page] = name
                pages[name] = page
            } else {
                draft =
                    draft.removing(
                        page,
                        over: config.shortcutBase,
                        backTo: followed
                    ).maps
            }
        }
        var out = draft.renaming(stored)
        for layer in was.layers {
            let page = pages[layer] ?? layer
            for (key, entry) in was[layer].entries
            where draft[page][key] == followed[page][key] {
                out[layer][key] = entry
            }
        }
        return out
    }
}
