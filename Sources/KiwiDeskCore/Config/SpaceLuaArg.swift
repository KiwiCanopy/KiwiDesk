import Foundation

/// Serialization and parsing of SpaceID arguments in Lua call strings (#13).
public enum SpaceLuaArg {
    /// Quoted Lua string literal for a SpaceID (`LuaLiteral.string`).
    public static func quote(_ raw: String) -> String {
        LuaLiteral.string(raw)
    }

    /// The regular expression of a Space argument as a call may spell
    /// it: every reader of a call with more behind it uses this one.
    static let argumentPattern = #"(?:\#(LuaLiteral.stringPattern)|\d+)"#

    /// One more argument of such a call, a plain literal.
    private static let tailPattern =
        #"(?:\s*,\s*(?:\#(LuaLiteral.stringPattern)|\d+|nil))"#

    /// The verbs a shortcut calls with a SpaceID argument, each with
    /// its catalogue label around the Space's name.
    public enum Call: String, CaseIterable, Sendable {
        case focus = "focus_space"
        case focusAndShowLineup = "focus_space_and_show_lineup"
        case move = "move_to_space"
        case moveAndFollow = "move_to_space_and_follow"
        case moveAndFollowLineup = "move_to_space_and_follow_lineup"
    }

    static let spaceCalls = Call.allCases.map(\.rawValue)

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
        var result = lua
        for call in calls(in: lua).reversed() where call.space == from {
            result.replaceSubrange(call.argument, with: quote(to))
        }
        return result
    }

    /// The Space each call in `lua` names, in order: a rename changes
    /// the names and never the order.
    static func called(in lua: String) -> [SpaceID] {
        calls(in: lua).map { SpaceID($0.space) }
    }

    /// A quoted Space counts anywhere in `lua`; a bare number only where
    /// the one call is all of it, as text in a string can read like one.
    private static func calls(
        in lua: String
    ) -> [(argument: Range<String.Index>, space: String)] {
        let call = #"(?:\#(spaceCalls.joined(separator: "|")))\("#
        let lone = #"\AKiwiDesk\.\#(call)\d+(?=\#(tailPattern)*\)\z)"#
        let quoted = call + LuaLiteral.stringPattern + #"(?=\s*[,)])"#
        var found: [(argument: Range<String.Index>, space: String)] = []
        func file(_ hit: Range<String.Index>) {
            guard let open = lua[hit].firstIndex(of: "(") else { return }
            let argument = lua.index(after: open)..<hit.upperBound
            let text = String(lua[argument])
            let space =
                LuaLiteral.parseString(text)
                ?? Int(text).map(String.init) ?? text
            found.append((argument, space))
        }
        if let hit = lua.range(of: lone, options: .regularExpression) {
            file(hit)
            return found
        }
        var rest = lua.startIndex..<lua.endIndex
        while let hit = lua.range(
            of: quoted,
            options: .regularExpression,
            range: rest
        ) {
            rest = hit.upperBound..<lua.endIndex
            file(hit)
        }
        return found
    }

    /// The stored label of the row calling `call` on `space`, the
    /// one spelling a rename and the catalogue share (#4459).
    public static func label(_ call: Call, _ space: SpaceID) -> String {
        switch call {
        case .focus: "Go to Space \(space.raw)"
        case .focusAndShowLineup:
            "Go to Space \(space.raw) & show lineup"
        case .move: "Move to Space \(space.raw)"
        case .moveAndFollow: "Move to Space \(space.raw) & follow"
        case .moveAndFollowLineup:
            "Move to Space \(space.raw) & show lineup"
        }
    }

    /// `binding` calling `to` where it called `from`, its catalogue
    /// label following (#4459).
    static func renamed(
        _ binding: KeyBinding,
        from: String,
        to: String
    ) -> KeyBinding {
        binding.running(rename(in: binding.lua, from: from, to: to))
    }

    /// The catalogue label of the row running `lua`; nil where that is
    /// no call on a Space alone.
    static func label(of lua: String) -> String? {
        guard let target = target(of: lua),
            let call = Call(rawValue: target.verb)
        else { return nil }
        return label(call, target.space)
    }

    /// Whether `lua` is a Space call naming one of `spaces`, its
    /// argument quoted or a bare number, and any after it a plain
    /// literal (#4472): Lua that does more is the user's to keep.
    static func names(_ lua: String, _ spaces: Set<SpaceID>) -> Bool {
        let call = lua.replacingOccurrences(
            of: #"\A(KiwiDesk\.\w+\(\#(argumentPattern))"#
                + #"\#(tailPattern)+\)\z"#,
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
