/// Renaming, deleting and placing a keyboard layer over a list of
/// layers (#4, #2016), for the Settings draft and the stored files
/// alike. A row that switches to a layer follows it, so every writer
/// of such a row spells it through `switchLua`.
public enum KeyLayerEdits {
    /// A new layer: it starts with the app-chrome rows (#602, #1381)
    /// on `base` (#2460). An empty icon is none.
    public static func newLayer(
        _ name: String,
        icon: String?,
        on base: ShortcutBase
    ) -> KeyLayer {
        var layer = KeyLayer(
            name: name,
            bindings: DefaultKeybindings.appChromeRows().map(base.rebased)
        )
        layer.icon = icon.flatMap { $0.isEmpty ? nil : $0 }
        return layer
    }

    /// The Lua of a row that switches to `name`.
    public static func switchLua(_ name: String) -> String {
        "KiwiDesk.switch_layer(\(LuaLiteral.string(name)))"
    }

    /// The label such a row is stored with: an identity, never drawn.
    public static func switchLabel(_ name: String) -> String {
        "Switch to \(name)"
    }

    /// The layer a switch row names, or nil for any other Lua.
    public static func switchTarget(of lua: String) -> String? {
        let prefix = "KiwiDesk.switch_layer("
        guard lua.hasPrefix(prefix), lua.hasSuffix(")"),
            let name = LuaLiteral.parseString(
                String(lua.dropFirst(prefix.count).dropLast(1))
            ),
            switchLua(name) == lua
        else { return nil }
        return name
    }

    /// Renames a layer and every row switching to it.
    public static func renameLayer(
        in layers: [KeyLayer],
        from old: String,
        to new: String
    ) -> [KeyLayer] {
        // `default` is the config's anchor layer ("always the
        // active one after the app starts"): no entry point
        // may rename it.
        guard old != KeyLayer.defaultName else { return layers }
        let was = switchLua(old)
        return layers.map { layer in
            var layer = layer
            if layer.name == old { layer.name = new }
            // A sequence's end keys switch too (#1871).
            return layer.mappingActions { binding in
                var binding = binding
                if binding.lua == was {
                    binding.lua = switchLua(new)
                    binding.label = switchLabel(new)
                }
                return binding
            }
        }
    }

    /// Every rename of `map` at once, through a placeholder per name,
    /// so a chain or a swap cannot merge two layers.
    public static func renamingLayers(
        _ layers: [KeyLayer],
        _ map: [String: String]
    ) -> [KeyLayer] {
        let held = map.filter { from, _ in
            layers.contains { $0.name == from }
        }.sorted { $0.key < $1.key }
        var result = layers
        for (at, rename) in held.enumerated() {
            result = renameLayer(
                in: result,
                from: rename.key,
                to: "\u{1F}\(at)"
            )
        }
        for (at, rename) in held.enumerated() {
            result = renameLayer(
                in: result,
                from: "\u{1F}\(at)",
                to: rename.value
            )
        }
        return result
    }

    /// Deletes a layer and every row switching to it (#2016). Only
    /// that one name: a switch row to a layer `init.lua` defines
    /// reads as dangling to this config. On the live page the rows
    /// leave every profile that shares them, as the layer's own
    /// rows do (`RuleReachTable.defaultReach`).
    public static func deleteLayer(
        in layers: [KeyLayer],
        named name: String
    ) -> [KeyLayer] {
        guard name != KeyLayer.defaultName else { return layers }
        let switchTo = switchLua(name)
        return layers.filter { $0.name != name }.map { layer in
            layer.mappingActions { $0.lua == switchTo ? nil : $0 }
        }
    }

    /// `layer` placed into `layers` after the last layer `order`
    /// puts before it, or first; a list already holding it is
    /// returned as it is (#2022).
    public static func insertLayer(
        _ layer: KeyLayer,
        into layers: [KeyLayer],
        order: [String]
    ) -> [KeyLayer] {
        guard !layers.contains(where: { $0.name == layer.name }) else {
            return layers
        }
        let earlier = order.prefix { $0 != layer.name }
        let at =
            layers.lastIndex { earlier.contains($0.name) }.map { $0 + 1 }
            ?? 0
        var result = layers
        result.insert(layer, at: at)
        return result
    }
}
