import Foundation

/// Whom a rename on one profile's page reaches (#4441, #4442): an entry
/// follows it in the profiles that no longer have the old name. Every
/// writer or reader of a rename's reach asks here;
/// `RuleReachSnapshot.renameReach` makes it.
public struct RenameReach: Equatable, Sendable {
    public let trail: RenameTrail
    let editing: String
    /// The other profiles that have each old or new name.
    let spaceHolders: [SpaceID: Set<String>]
    let lineupHolders: [String: Set<String>]

    init(
        _ trail: RenameTrail,
        editing: String,
        spaceHolders: [SpaceID: Set<String>],
        lineupHolders: [String: Set<String>]
    ) {
        self.trail = trail
        self.editing = editing
        self.spaceHolders = spaceHolders
        self.lineupHolders = lineupHolders
    }

    /// An edit that renames nothing.
    public static let none = RenameReach(
        RenameTrail(),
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
        guard let old, explains(old, new) else { return standard }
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

    /// `standard` for an entry that is off the page, which left it under
    /// the name a rename gave it.
    public func reach(_ standard: RuleReach, leaving old: SpaceID?)
        -> RuleReach
    {
        guard let old, trail.spaces[old] != nil else { return standard }
        return narrowed(standard, by: spaceHolders[old] ?? [])
    }

    public func reach(_ standard: RuleReach, leaving old: GestureAction?)
        -> RuleReach
    {
        let held = (old?.luaBodies ?? []).map(holders)
        return narrowed(
            standard,
            by: held.reduce(into: []) { $0.formUnion($1) }
        )
    }

    /// Whether the rename alone turns `old` into `new`.
    public func explains(_ old: SpaceID?, _ new: SpaceID?) -> Bool {
        guard let old, let new else { return false }
        return trail.renames(old, to: new)
    }

    public func explains(_ old: GestureAction?, _ new: GestureAction?)
        -> Bool
    {
        guard let old, let new else { return false }
        return trail.renames(old, to: new)
    }

    /// The other profiles that keep the old names of a row: what `old`
    /// runs, where `new` runs it renamed; nil where nothing is.
    func keeping(_ old: KeyBinding, as new: KeyBinding) -> Set<String>? {
        keeping(Self.bodies(old), as: Self.bodies(new))
    }

    /// Whether another profile has a renamed Space or lineup `row`
    /// names, under its old name or its new one.
    func isHeld(_ row: KeyBinding) -> Bool {
        guard !trail.isEmpty else { return false }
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
        guard !trail.isEmpty else { return nil }
        let now = Set(new)
        var result: Set<String>?
        for lua in Set(old) where !trail.luas(from: lua).isDisjoint(with: now)
        {
            result = (result ?? []).union(holders(of: lua))
        }
        return result
    }

    /// The other profiles that have an old name `lua` calls.
    private func holders(of lua: String) -> Set<String> {
        if let name = LineupLuaArg.target(of: lua) {
            return trail.lineups[name] == nil
                ? [] : lineupHolders[name] ?? []
        }
        let place = PageRenames.placeholder(0)
        return trail.spaces.keys.filter {
            SpaceLuaArg.rename(in: lua, from: $0.raw, to: place) != lua
        }.reduce(into: []) { $0.formUnion(spaceHolders[$1] ?? []) }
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
