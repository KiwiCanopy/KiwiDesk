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
            return running(focus(new), binding)
        }
    }

    /// `row` running `lua`: where both show a lineup, the catalogue's
    /// label follows the name.
    static func running(_ lua: String, _ row: KeyBinding) -> KeyBinding {
        var row = row
        if let old = target(of: row.lua), let new = target(of: lua),
            row.label == label(old)
        {
            row.label = label(new)
        }
        row.lua = lua
        return row
    }

    /// The lineup `lua` names: the one it shows, or the second argument
    /// of `move_to_space_and_follow_lineup` (#4472). Whom a rename
    /// reaches asks this, never `target(of:)`.
    static func named(in lua: String) -> String? {
        if let shown = target(of: lua) { return shown }
        return moveName(in: lua).flatMap {
            LuaLiteral.parseString(String(lua[$0]))
        }
    }

    /// `lua` naming `new` where a move call names `old`.
    static func moveRenamed(
        _ lua: String,
        from old: String,
        to new: String
    ) -> String {
        guard let range = moveName(in: lua),
            LuaLiteral.parseString(String(lua[range])) == old
        else { return lua }
        return lua.replacingCharacters(
            in: range,
            with: LuaLiteral.string(new)
        )
    }

    /// Where a move call has its lineup's literal: after the Space's,
    /// so a name inside that one never matches.
    private static func moveName(in lua: String) -> Range<String.Index>? {
        let string = #""(?:[^"\\]|\\.)*""#
        let start =
            #"\AKiwiDesk\.\#(KiwiCore.moveFollowingLineupCommand)\("#
            + #"(?:\#(string)|\d+)\s*,\s*"#
        guard
            let head = lua.range(of: start, options: .regularExpression)
        else { return nil }
        return lua.range(
            of: string,
            options: [.regularExpression, .anchored],
            range: head.upperBound..<lua.endIndex
        )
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
