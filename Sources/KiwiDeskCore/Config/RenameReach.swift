import Foundation

/// Whom a rename on one profile's page reaches (#4441, #4442): an entry
/// follows it in the profiles that no longer have the old name. Every
/// writer or reader of a rename's reach asks here;
/// `RuleReachSnapshot.renameReach` makes it.
public struct RenameReach: Equatable, Sendable {
    public let record: RenameRecord
    let editing: String
    /// The other profiles that have each old or new name.
    let spaceHolders: [SpaceID: Set<String>]
    let lineupHolders: [String: Set<String>]

    init(
        _ record: RenameRecord,
        editing: String,
        spaceHolders: [SpaceID: Set<String>],
        lineupHolders: [String: Set<String>]
    ) {
        self.record = record
        self.editing = editing
        self.spaceHolders = spaceHolders
        self.lineupHolders = lineupHolders
    }

    /// An edit that renames nothing.
    public static let none = RenameReach(
        RenameRecord(),
        editing: "",
        spaceHolders: [:],
        lineupHolders: [:]
    )

    /// `standard`, less the profiles that keep `old`, where the page has
    /// `new` for no reason but the rename. `place` is the page's entry.
    public func reach(
        _ standard: RuleReach,
        of old: SpaceID?,
        as new: SpaceID?,
        at place: RenameRecord.Place
    ) -> RuleReach {
        guard let old, explains(old, new, at: place) else { return standard }
        return narrowed(standard, by: spaceHolders[old] ?? [])
    }

    /// `key` spells the page's gesture. One renamed arm narrows it whole.
    public func reach(
        _ standard: RuleReach,
        of old: GestureAction?,
        as new: GestureAction?,
        at key: String
    ) -> RuleReach {
        guard let old, let new else { return standard }
        return reach(standard, of: old, record.unrenamed(new, at: key), new)
    }

    /// The same where `was`, the page's `new` without the rename, is
    /// known.
    func reach(
        _ standard: RuleReach,
        of old: GestureAction,
        _ was: GestureAction,
        _ new: GestureAction
    ) -> RuleReach {
        let arms = Array(zip(was.luaBodies, new.luaBodies))
        guard let keeping = keeping(old.luaBodies, arms) else {
            return standard
        }
        return narrowed(standard, by: keeping)
    }

    /// `standard` for an entry that is off the page, which left it under
    /// the name a rename gave it.
    public func reach(
        _ standard: RuleReach,
        leaving old: SpaceID?,
        at place: RenameRecord.Place
    ) -> RuleReach {
        guard let old, let gone = record.ruleHalf.texts[place],
            gone.was != gone.now,
            gone.was == old.raw
        else { return standard }
        return narrowed(standard, by: spaceHolders[old] ?? [])
    }

    public func reach(
        _ standard: RuleReach,
        leaving old: GestureAction?,
        at key: String
    ) -> RuleReach {
        let gone = record.ruleHalf.texts.filter {
            $0.key.family == .gesture && $0.key.key == key
        }.map { ($0.value.was, $0.value.now) }
        guard let keeping = keeping(old?.luaBodies ?? [], gone) else {
            return standard
        }
        return narrowed(standard, by: keeping)
    }

    /// Whether the rename alone turns `old` into `new`.
    public func explains(
        _ old: SpaceID?,
        _ new: SpaceID?,
        at place: RenameRecord.Place
    ) -> Bool {
        guard let old, let new, old != new else { return false }
        return record.unrenamed(new, at: place) == old
    }

    public func explains(
        _ old: GestureAction?,
        _ new: GestureAction?,
        at key: String
    ) -> Bool {
        guard let old, let new, old != new else { return false }
        return record.unrenamed(new, at: key) == old
    }

    /// The other profiles that keep the old names of the page's `row`,
    /// which stands for `old`; nil where nothing in it is renamed.
    func keeping(_ old: KeyBinding, as row: KeyBinding) -> Set<String>? {
        guard !record.isEmpty else { return nil }
        let was = Self.bodies(record.unrenamed(row))
        return keeping(
            Self.bodies(old),
            Array(zip(was, Self.bodies(row)))
        )
    }

    /// Whether another profile has a renamed Space or lineup `row`
    /// names, under its old name or its new one.
    func isHeld(_ row: KeyBinding) -> Bool {
        guard !record.isEmpty else { return false }
        return Self.bodies(row).contains { lua in
            spaceHolders.contains {
                !$0.value.isEmpty && SpaceLuaArg.names(lua, [$0.key])
            }
                || LineupLuaArg.named(in: lua).map {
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

    /// `texts` are the parts of the page's entry, without the rename and
    /// with it; one counts where `old` ran it.
    private func keeping(
        _ old: [String],
        _ texts: [(String, String)]
    ) -> Set<String>? {
        guard !record.isEmpty else { return nil }
        let old = Set(old)
        var result: Set<String>?
        for (was, now) in texts where was != now && old.contains(was) {
            result = (result ?? []).union(holders(of: was, now))
        }
        return result
    }

    /// The other profiles that have a name `was` calls and `now` does
    /// not: a move call has two, and a rename may leave one (#4472).
    private func holders(of was: String, _ now: String) -> Set<String> {
        let lineup = LineupLuaArg.named(in: was)
        let isRenamed = lineup != LineupLuaArg.named(in: now)
        let place = PageRenames.placeholder(0)
        func calls(_ lua: String, _ space: SpaceID) -> Bool {
            SpaceLuaArg.rename(in: lua, from: space.raw, to: place) != lua
        }
        return spaceHolders.filter {
            calls(was, $0.key) && !calls(now, $0.key)
        }.reduce(
            into: lineup.flatMap { isRenamed ? lineupHolders[$0] : nil }
                ?? []
        ) { $0.formUnion($1.value) }
    }

    /// Each Lua body of `row`, in the order `unrenamed` keeps.
    private static func bodies(_ row: KeyBinding) -> [String] {
        var bodies: [String] = []
        _ = row.mappingEndKeys { end in
            bodies.append(end.lua)
            return end
        }
        return bodies
    }
}

extension GestureAction {
    /// The Lua it runs, a split's every direction in one order.
    var luaBodies: [String] {
        switch self {
        case .run(let action): [action.lua]
        case .split(let split):
            split.arms.sorted {
                $0.key.rawValue < $1.key.rawValue
            }.map(\.value.lua)
        case .family, .grab: []
        }
    }

    func mappingLua(_ transform: (String) -> String) -> GestureAction {
        mappingArms { _, lua in transform(lua) }
    }

    /// The same with the direction each runs on, nil outside a split.
    func mappingArms(_ transform: (GestureDirection?, String) -> String)
        -> GestureAction
    {
        switch self {
        case .run(var action):
            action.lua = transform(nil, action.lua)
            return .run(action)
        case .split(var split):
            for (arm, action) in split.arms {
                split.arms[arm]?.lua = transform(arm, action.lua)
            }
            return .split(split)
        case .family, .grab: return self
        }
    }
}
