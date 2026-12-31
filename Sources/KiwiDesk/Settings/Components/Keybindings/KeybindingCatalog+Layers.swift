import KiwiDeskCore

/// The layer switch command the catalog draws; the edits that follow
/// a layer are `KeyLayerEdits`' (#4, #2016).
extension KeybindingCatalog {

    /// Authors layer switch command matching import classifier syntax (#4).
    /// `icon` is the layer's own, which the row draws (#3267).
    static func switchLayerCommand(
        _ name: String,
        icon: String? = nil
    ) -> NavCommand {
        NavCommand(
            label: KeyLayerEdits.switchLabel(name),
            lua: KeyLayerEdits.switchLua(name),
            icon: icon,
            displayLabel: {
                L(
                    "keybinding.switch_to_layer",
                    "Switch to %1$@",
                    name
                )
            }
        )
    }
}
