import Foundation

/// Whom a rename on one profile's page reaches (#4441, #4442): an entry
/// follows it in the profiles that no longer have the old name. The one
/// answer the Settings encode, the change list and the rename verbs
/// share; `RuleReachSnapshot.renameReach` makes it.
public struct RenameReach: Equatable, Sendable {
    public let names: PageRenames
    let editing: String
    /// The other profiles that have each old or new name.
    let spaceHolders: [SpaceID: Set<String>]
    let lineupHolders: [String: Set<String>]

    init(
        _ names: PageRenames,
        editing: String,
        spaceHolders: [SpaceID: Set<String>],
        lineupHolders: [String: Set<String>]
    ) {
        self.names = names
        self.editing = editing
        self.spaceHolders = spaceHolders
        self.lineupHolders = lineupHolders
    }

    /// An edit that renames nothing.
    public static let none = RenameReach(
        PageRenames(),
        editing: "",
        spaceHolders: [:],
        lineupHolders: [:]
    )

    /// `standard`, less the profiles that keep `old`, where the page has
    /// `new` for no reason but the rename.
    public func reach(
        _ standard: RuleReach,
        of old: SpaceID?,
        as new: SpaceID?
    ) -> RuleReach {
        guard let old, let new, names.spaces[old] == new else {
            return standard
        }
        return narrowed(standard, by: spaceHolders[old] ?? [])
    }

    public func reach(
        _ standard: RuleReach,
        of old: GestureAction?,
        as new: GestureAction?
    ) -> RuleReach {
        guard let old, let new,
            let keeping = keeping(old.luaBodies, as: new.luaBodies)
        else { return standard }
        return narrowed(standard, by: keeping)
    }

    /// Whether the rename alone turns `old` into `new`.
    public func explains(_ old: SpaceID?, _ new: SpaceID?) -> Bool {
        old != nil && old.flatMap { names.spaces[$0] } == new
    }

    public func explains(_ old: GestureAction?, _ new: GestureAction?)
        -> Bool
    {
        guard !names.isEmpty, let old, let new, old != new else {
            return false
        }
        return old.mappingLua(names.renamed) == new
    }

    /// The other profiles that keep the old names of a row: what `old`
    /// runs, where `new` runs it renamed; nil where nothing is.
    func keeping(_ old: KeyBinding, as new: KeyBinding) -> Set<String>? {
        keeping(Self.bodies(old), as: Self.bodies(new))
    }

    /// Whether another profile has a renamed Space or lineup `row`
    /// names, under its old name or its new one.
    func isHeld(_ row: KeyBinding) -> Bool {
        guard !names.isEmpty else { return false }
        return Self.bodies(row).contains { lua in
            spaceHolders.contains {
                !$0.value.isEmpty && SpaceLuaArg.names(lua, [$0.key])
            }
                || LineupLuaArg.target(of: lua).map {
                    lineupHolders[$0]?.isEmpty == false
                } ?? false
        }
    }

    func narrowed(_ standard: RuleReach, by keeping: Set<String>)
        -> RuleReach
    {
        switch standard {
        case .shared where keeping.isEmpty: standard
        case .shared: .listed([editing])
        case .listed(let members):
            .listed(members.subtracting(keeping).union([editing]))
        }
    }

    private func keeping(_ old: [String], as new: [String]) -> Set<String>? {
        guard !names.isEmpty else { return nil }
        let now = Set(new)
        var result: Set<String>?
        for lua in Set(old) {
            let renamed = names.renamed(lua)
            guard renamed != lua, now.contains(renamed) else { continue }
            result = (result ?? []).union(holders(of: lua))
        }
        return result
    }

    /// The other profiles that have an old name `lua` calls.
    private func holders(of lua: String) -> Set<String> {
        var result: Set<String> = []
        for (old, new) in names.spaces
        where PageRenames(spaces: [old: new]).renamed(lua) != lua {
            result.formUnion(spaceHolders[old] ?? [])
        }
        if let name = LineupLuaArg.target(of: lua),
            names.lineups[name] != nil
        {
            result.formUnion(lineupHolders[name] ?? [])
        }
        return result
    }

    private static func bodies(_ row: KeyBinding) -> [String] {
        KeyLayer(name: "", bindings: [row]).actionBindings.map(\.lua)
    }
}

extension GestureAction {
    /// The Lua it runs, a split's every direction.
    var luaBodies: [String] {
        switch self {
        case .run(let action): [action.lua]
        case .split(let split): split.arms.values.map(\.lua)
        case .family, .grab: []
        }
    }

    func mappingLua(_ transform: (String) -> String) -> GestureAction {
        func mapped(_ action: LuaAction) -> LuaAction {
            var action = action
            action.lua = transform(action.lua)
            return action
        }
        switch self {
        case .run(let action): return .run(mapped(action))
        case .split(var split):
            split.arms = split.arms.mapValues(mapped)
            return .split(split)
        case .family, .grab: return self
        }
    }
}
