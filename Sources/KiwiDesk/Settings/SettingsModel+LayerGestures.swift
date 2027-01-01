import KiwiDeskCore

/// The gestures beside a draft's layer edits (#4510): what the files
/// have once the draft's renames and deletes are through, which a
/// gesture goes back to, and the layer edit a gesture row is part of.
extension SettingsModel {
    /// The page's saved gestures on the draft's shortcut base, in the
    /// page's layer names, in the layer pass's order: a deleted layer's,
    /// and the switches to it, are gone. Never go back to the saved maps
    /// themselves, which may name a layer the page no longer has.
    func savedGestures(_ edits: RuleReachEdits? = nil) -> LayerGestures {
        let edits = edits ?? reachEdits
        var clean = diffBaseline
        for name in edits.deletedLayers.keys {
            let map = clean.gesture[name]
            clean.gesture = clean.gesture.removing(
                name,
                over: clean.shortcutBase
            )
            // Deleted here, then joined again: the layer is back.
            if edits.layers[name]?.stored == name {
                clean.gesture[name] = map
            }
        }
        var names: [String: String] = [:]
        for (page, edit) in edits.layers {
            if let stored = edit.stored { names[stored] = page }
        }
        clean.gesture = clean.gesture.renaming(names)
        return clean.onShortcutBase(config.shortcutBase).gesture
    }

    /// Layer `name` goes out of the draft's gestures, its map and every
    /// switch to it. A gesture turned off that way is off in this
    /// profile alone: the files drop the saved switches with the layer
    /// (`RuleReachSnapshot.dropGestureLayer`), and on a key the draft
    /// gave a switch they still have the action before it, which no
    /// other profile loses.
    func turnOffGestures(to name: String) {
        let saved = savedGestures()
        let left = config.gesture.removing(name, over: config.shortcutBase)
        for layer in config.gesture.layers where layer != name {
            for (key, entry) in config.gesture[layer].entries
            where entry.action != nil && left[layer][key]?.action == nil
                && entry != saved[layer][key]
            {
                // Reads the row, so ahead of the write (#4418).
                recordRemoval(
                    .gesture,
                    LayerGestureKey(layer, key).spelling,
                    .here
                )
            }
        }
        config.gesture = left
    }

    /// Gives layer `stored`, back on the page, its saved gestures and
    /// each saved switch to it its delete turned off, save one the draft
    /// moved or trashed.
    func restoreGestures(of stored: String, _ edits: RuleReachEdits) {
        var saved = savedGestures(edits)
        config.gesture[stored] = saved[stored]
        for layer in saved.layers {
            for key in saved[layer].entries.keys {
                let row = ReachSubject(
                    family: .gesture,
                    key: LayerGestureKey(layer, key).spelling
                )
                if edits.removal[.gesture]?[row.key] != nil
                    || edits.origins.values.contains(row)
                {
                    saved[layer][key] = nil
                }
            }
        }
        config.gesture = config.gesture.restoringSwitches(
            to: stored,
            from: saved,
            on: config.layers.map(\.name)
        )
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
        for key in keys {
            var names = [key.layer]
            for maps in [config.gesture, was] {
                names += maps[key.layer][key.key]?.action?.layerSwitches ?? []
            }
            for name in names {
                if let owned = layerEditRevert(name) { return owned }
            }
        }
        return nil
    }

    /// The draft's gestures with its layer edits taken out, for a way
    /// back that puts the layers back whole: one that only followed an
    /// edit is as saved, one of its own change names the saved layers.
    /// A layer the draft made goes through `turnOffGestures` first.
    func gesturesWithoutLayerEdits() -> LayerGestures {
        let was = diffBaseline.onShortcutBase(config.shortcutBase).gesture
        let followed = savedGestures()
        var stored: [String: String] = [:]
        for (page, edit) in reachEdits.layers { stored[page] = edit.stored }
        let pages = Dictionary(stored.map { ($1, $0) }) { first, _ in first }
        var out = config.gesture.renaming(stored)
        for layer in was.layers {
            let page = pages[layer] ?? layer
            for (key, entry) in was[layer].entries
            where config.gesture[page][key] == followed[page][key] {
                out[layer][key] = entry
            }
        }
        return out
    }
}
