import Foundation

extension RuleReach {
    /// Every profile, joining the shared base — the reach "Restore in
    /// every profile" writes (#3248), one spelling for the write and
    /// the count of what it takes.
    public static func everyProfile(_ profiles: [String]) -> RuleReach {
        .shared(joining: Set(profiles))
    }
}

extension RuleReachTable {
    /// Profiles other than `editing` in which at least one of
    /// `seeds`' keys resolves away from its seed (#3248): the union
    /// over the keys, in listing order, so a Restore Defaults asks
    /// once and names everyone it could change.
    public func profilesAway(
        from seeds: [String: Value],
        editing: String
    ) -> [String] {
        profiles.filter { profile in
            profile != editing
                && seeds.contains {
                    resolved($0.key, for: profile) != $0.value
                }
        }
    }
}

extension KeyRowTable {
    /// `RuleReachTable.profilesAway` for shortcuts: a profile is away
    /// where a seed's chord is not among the action's (#4312).
    public func profilesAway(
        from seeds: [String: String],
        editing: String
    ) -> [String] {
        profiles.filter { profile in
            profile != editing
                && seeds.contains {
                    !values($0.key, for: profile).contains($0.value)
                }
        }
    }

    /// What sharing `seeds` with every profile takes from the others
    /// (#3248): per profile other than `editing`, the count of its
    /// rows outside the seeds on a chord a seed takes over. Profiles
    /// that lose nothing are absent.
    public func lostSharing(
        _ seeds: [String: String],
        editing: String
    ) -> [String: Int] {
        var taking: [KeyRowPlace: [KeyRow]] = [:]
        for (key, value) in seeds {
            let parts = RuleReachTable<String>.keyParts(key)
            let row = KeyRow(
                layer: parts.layer,
                binding: RuleReachTable<String>.sequenceTree(value)
                    ?? KeyBinding(combo: value, lua: parts.lua)
            )
            guard let place = KeyRowPlace(row) else { continue }
            taking[place, default: []].append(row)
        }
        var lost: [String: Int] = [:]
        for profile in profiles where profile != editing {
            let gone = held(by: profile).filter { held in
                guard let key = held.row.key, seeds[key] == nil,
                    let place = KeyRowPlace(held.row)
                else { return false }
                return taking[place]?.contains {
                    // A key sequence of its own is refused, not taken.
                    !(held.isOwn && Self.clashes($0, held.row))
                } ?? false
            }.count
            if gone > 0 { lost[profile] = gone }
        }
        return lost
    }
}
