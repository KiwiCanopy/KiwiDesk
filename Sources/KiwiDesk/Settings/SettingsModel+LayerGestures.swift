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
}
