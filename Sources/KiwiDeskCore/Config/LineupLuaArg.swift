import Foundation

/// The lineup a `focus_lineup("…")` binding shows, read and renamed
/// (#3821 ruling 4), as `SpaceLuaArg` reads a Space verb's Space.
public enum LineupLuaArg {
    private static let prefix =
        "KiwiDesk.\(KiwiCore.focusLineupCommand)("

    /// The call showing `name`, as the catalogue spells it.
    public static func focus(_ name: String) -> String {
        prefix + LuaLiteral.string(name) + ")"
    }

    /// The stored label of the row showing `name`, which a rename
    /// rewrites where the user wrote no label of their own.
    public static func label(_ name: String) -> String {
        "Show lineup \(name)"
    }

    /// The lineup `lua` shows; nil for any other Lua, and for a
    /// spelling the catalogue does not write.
    public static func target(of lua: String) -> String? {
        guard lua.hasPrefix(prefix), lua.hasSuffix(")") else { return nil }
        return LuaLiteral.parseString(
            String(lua.dropFirst(prefix.count).dropLast())
        )
    }

    /// `layer` with every binding of `old`, sequence end keys
    /// included, showing `new`, its catalogue label following. A row
    /// a deleted `new` left behind gives way where `old` has one, so
    /// an action keeps one chord (profiles-keymap.md).
    static func renamed(
        in layer: KeyLayer,
        from old: String,
        to new: String
    ) -> KeyLayer {
        var layer = layer
        if layer.bindings.contains(where: { target(of: $0.lua) == old }) {
            layer.bindings.removeAll { target(of: $0.lua) == new }
        }
        return layer.mappingActions { binding in
            guard target(of: binding.lua) == old else {
                var binding = binding
                binding.lua = moveRenamed(binding.lua, from: old, to: new)
                return binding
            }
            var binding = binding
            binding.lua = focus(new)
            if binding.label == label(old) { binding.label = label(new) }
            return binding
        }
    }

    /// `lua` with the lineup a `move_to_space_and_follow_lineup` call
    /// names second following the rename (#4472), where the call is
    /// spelled with one space after the comma. A name never matches
    /// inside the Space's literal, whose own quotes are escaped.
    static func moveRenamed(
        _ lua: String,
        from old: String,
        to new: String
    ) -> String {
        guard
            lua.hasPrefix("KiwiDesk.\(KiwiCore.moveFollowingLineupCommand)(")
        else { return lua }
        var lua = lua
        for end in [")", ","] {
            lua = lua.replacingOccurrences(
                of: ", \(LuaLiteral.string(old))\(end)",
                with: ", \(LuaLiteral.string(new))\(end)"
            )
        }
        return lua
    }

    /// `action` showing `new` where it showed `old`.
    static func renamed(
        _ action: LuaAction,
        from old: String,
        to new: String
    ) -> LuaAction {
        var action = action
        guard target(of: action.lua) == old else {
            action.lua = moveRenamed(action.lua, from: old, to: new)
            return action
        }
        action.lua = focus(new)
        return action
    }
}
