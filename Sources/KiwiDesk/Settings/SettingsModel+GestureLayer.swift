import KiwiDeskCore

/// The Mouse & Trackpad page's gesture editors read and write the
/// selected layer's map (#3535): the one `nav.shortcutsLayer`
/// Shortcuts reads too, so a pick on either page retargets both.
extension SettingsModel {
    /// The selected layer's sparse map in the draft.
    var gestureLayerMap: GestureMap {
        get { config.gesture[nav.shortcutsLayerSelection] }
        set { config.gesture[nav.shortcutsLayerSelection] = newValue }
    }

    /// What the selected layer's map lies over.
    var gestureScope: GestureSeedScope {
        GestureSeedScope(
            shortcutBase: config.shortcutBase,
            layer: nav.shortcutsLayerSelection
        )
    }
}

extension SettingsModel {
    /// `key`'s spelling in the gesture reach table, on the selected
    /// layer (`LayerGestureKey`).
    func gestureReachKey(_ key: GestureKey) -> String {
        LayerGestureKey(nav.shortcutsLayerSelection, key).spelling
    }
}

extension SettingsModel {
    /// What the default layer's map lies over, whatever is selected.
    var defaultGestureScope: GestureSeedScope {
        .defaultLayer(on: config.shortcutBase)
    }
}

extension SettingsModel {
    /// The page's gesture rows the encode compares against `table`
    /// (`RuleReachTable.pageRows`), from the draft's `maps`.
    func gestureEncodeCurrent(
        _ maps: LayerGestures,
        _ table: RuleReachTable<GestureAction>,
        _ editing: String
    ) -> [String: GestureAction] {
        table.pageRows(
            maps,
            layers: config.layers.map(\.name),
            shortcutBase: config.shortcutBase,
            editing: editing
        )
    }
}
