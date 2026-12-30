import Foundation

/// The other profiles a Space's rename changes an entry of (#4435).
public struct RenameFollowers: Equatable, Sendable {
    public var profiles: Set<String> = []
    /// Whether the base changed too, which a profile made later gets.
    public var shared = false

    public init() {}
}

extension RuleReachSnapshot {
    /// Who follows the rename of `old` on `editing`'s page: the others
    /// with a rule, shortcut or gesture that names it here and is gone
    /// from `carried`, this snapshot after `carryRenames`.
    public func followers(
        of old: SpaceID,
        in carried: RuleReachSnapshot,
        editing: String
    ) -> RenameFollowers {
        // A profile with the Space keeps its entries, whatever another
        // rename beside this one did to them.
        let keeping = Set(
            profileNames.filter { $0.value.spaces.contains(old) }.keys
        ).union(unreadable).union([editing])
        var result = RenameFollowers()
        func collect<Value>(
            _ table: RuleReachTable<Value>,
            _ after: RuleReachTable<Value>,
            _ names: (Value) -> Bool
        ) {
            func moved(
                _ was: [String: Value],
                _ now: [String: Value]
            ) -> Bool {
                was.contains { names($0.value) && now[$0.key] != $0.value }
            }
            if moved(table.base, after.base) { result.shared = true }
            for profile in table.profiles where !keeping.contains(profile) {
                if moved(
                    table.resolved(for: profile),
                    after.resolved(for: profile)
                ) {
                    result.profiles.insert(profile)
                }
            }
        }
        collect(appRules, carried.appRules) { $0 == old }
        collect(titledAppRules, carried.titledAppRules) { $0 == old }
        collect(gestures, carried.gestures) { action in
            action.luaBodies.contains { SpaceLuaArg.names($0, [old]) }
        }
        func moved(_ was: [KeyRow], _ now: [KeyRow]) -> Bool {
            was.contains { row in
                row.names(old) && !now.contains { $0.runsAs(row) }
            }
        }
        if moved(keyLayers.shared, carried.keyLayers.shared) {
            result.shared = true
        }
        for profile in keyLayers.profiles where !keeping.contains(profile) {
            if moved(
                keyLayers.rows(for: profile),
                carried.keyLayers.rows(for: profile)
            ) {
                result.profiles.insert(profile)
            }
        }
        return result
    }
}

extension KeyRow {
    /// Whether it, or an end key of its sequence, calls `space`.
    fileprivate func names(_ space: SpaceID) -> Bool {
        var found = false
        _ = binding.mappingEndKeys { end in
            found = found || SpaceLuaArg.names(end.lua, [space])
            return end
        }
        return found
    }
}
