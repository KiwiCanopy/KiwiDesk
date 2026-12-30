import Foundation

/// The lens a `kiwivision.toggle("…")` binding names, read and renamed
/// (#2103 rulings 28, 39), as `LineupLuaArg` reads a lineup's.
public enum LensLuaArg {
    private static let prefix = "kiwivision.toggle("

    /// The call toggling `name`, as the catalogue spells it.
    public static func toggle(_ name: String) -> String {
        prefix + LuaLiteral.string(name) + ")"
    }

    /// The stored label of the row toggling `name`.
    public static func label(_ name: String) -> String {
        "Toggle \(name) lens"
    }

    /// The lens a toggle binding names, or nil for any other Lua — a
    /// bare `kiwivision.toggle()` included. Only the double-quoted
    /// form the catalogue writes is read.
    public static func target(of lua: String) -> String? {
        guard lua.hasPrefix(prefix), lua.hasSuffix(")") else { return nil }
        return LuaLiteral.parseString(
            String(lua.dropFirst(prefix.count).dropLast())
        )
    }

    /// Whether `binding` toggles `lens`, by the one lens comparison.
    public static func names(_ binding: KeyBinding, _ lens: String) -> Bool {
        target(of: binding.lua).map {
            AppWideSettings.sameLens($0, lens)
        } ?? false
    }

    /// Every rename in `map` (old → new) at once, so a chain or a
    /// swap cannot merge two lenses' chords, each label following
    /// only where the catalog wrote it. A stale row for a new
    /// name, in a layer that holds the renamed lens's own, is
    /// dropped, so no lens gains a second chord (profiles-keymap.md ▸ one
    /// chord per navigation action).
    public static func renamed(
        in layers: [KeyLayer],
        _ map: [String: String]
    ) -> [KeyLayer] {
        func new(_ lens: String) -> String? {
            map.first { AppWideSettings.sameLens($0.key, lens) }?.value
        }
        return layers.map { layer in
            var layer = layer
            let targets = map.filter { old, _ in
                layer.bindings.contains { names($0, old) }
            }.values
            // A stale row of a new name gives way to the renamed
            // lens's own chord.
            layer.bindings.removeAll { binding in
                guard let lens = target(of: binding.lua),
                    new(lens) == nil
                else { return false }
                return targets.contains {
                    AppWideSettings.sameLens($0, lens)
                }
            }
            // A sequence's end keys follow too (#1871).
            return layer.mappingActions { binding in
                guard let lens = target(of: binding.lua),
                    let name = new(lens)
                else { return binding }
                var binding = binding
                binding.lua = toggle(name)
                // A label the catalog wrote follows; the user's own
                // stays.
                if binding.label == label(lens) {
                    binding.label = label(name)
                }
                return binding
            }
        }
    }
}
