import Foundation

/// Serialization and parsing of SpaceID arguments in Lua call strings (#13).
public enum SpaceLuaArg {
    /// Quoted Lua string literal for a SpaceID (`LuaLiteral.string`).
    public static func quote(_ raw: String) -> String {
        LuaLiteral.string(raw)
    }

    /// Space-targeting Lua function call prefixes with SpaceID arguments.
    static let spaceCalls = [
        "focus_space",
        "move_to_space",
        "move_to_space_and_follow",
        KiwiCore.moveFollowingLineupCommand,
    ]

    /// A Space binding's action: the verb and the Space it
    /// targets, `"1"` and `1` alike — what "the same action"
    /// compares, never the raw Lua string (#1797).
    public struct Target: Hashable, Sendable {
        public let verb: String
        public let space: SpaceID
    }

    /// Extracts target SpaceID from catalog-authored Lua binding
    /// (`SpaceID`, #92) — a quoted argument only.
    public static func targetSpace(
        of lua: String
    ) -> SpaceID? {
        parsed(lua, acceptingNumber: false)?.space
    }

    /// Extracts the verb and Space of a Space binding, its argument
    /// quoted or a bare number, or nil for anything else.
    public static func target(of lua: String) -> Target? {
        parsed(lua, acceptingNumber: true)
    }

    /// A Space call spelled as the catalog spells it, its Space
    /// quoted — `focus_space(3)` reads `focus_space("3")` — and
    /// any other Lua unchanged, so a bare-number body matches its
    /// catalog row (#2485).
    public static func catalogSpelling(of lua: String) -> String {
        guard let target = target(of: lua) else { return lua }
        return "KiwiDesk.\(target.verb)(\(quote(target.space.raw)))"
    }

    private static func parsed(
        _ lua: String,
        acceptingNumber: Bool
    ) -> Target? {
        guard lua.hasSuffix(")") else { return nil }
        for call in spaceCalls {
            let prefix = "KiwiDesk.\(call)("
            guard lua.hasPrefix(prefix) else { continue }
            let inner = String(
                lua.dropFirst(prefix.count).dropLast(1)
            )
            let number =
                acceptingNumber ? Int(inner).map(String.init) : nil
            guard let raw = LuaLiteral.parseString(inner) ?? number
            else { return nil }
            return Target(verb: call, space: SpaceID(raw))
        }
        return nil
    }

    /// Renames SpaceID argument in matching Lua call bodies (#13),
    /// also where a lineup or a window follows it (#4472).
    public static func rename(
        in lua: String,
        from: String,
        to: String
    ) -> String {
        let old = quote(from)
        let new = quote(to)
        var result = lua
        for call in spaceCalls {
            for end in [")", ","] {
                result = result.replacingOccurrences(
                    of: "\(call)(\(old)\(end)",
                    with: "\(call)(\(new)\(end)"
                )
            }
        }
        return result
    }

    /// Whether `lua` is a Space call naming one of `spaces`, its
    /// argument quoted or a bare number, and any after it a plain
    /// literal (#4472): Lua that does more is the user's to keep.
    static func names(_ lua: String, _ spaces: Set<SpaceID>) -> Bool {
        let string = #""(?:[^"\\]|\\.)*""#
        let call = lua.replacingOccurrences(
            of: #"\A(KiwiDesk\.\w+\((?:\#(string)|\d+))"#
                + #"(?:\s*,\s*(?:\#(string)|\d+|nil))+\)\z"#,
            with: "$1)",
            options: .regularExpression
        )
        return target(of: call).map { spaces.contains($0.space) } ?? false
    }

    /// `action` with every Space call naming `from` naming `to`.
    static func renamed(
        _ action: LuaAction,
        from: String,
        to: String
    ) -> LuaAction {
        var action = action
        action.lua = rename(in: action.lua, from: from, to: to)
        return action
    }
}
