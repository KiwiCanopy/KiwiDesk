import KiwiDeskCore

/// What the shared base and each profile hold per subject, in the one
/// shape the save pill compares (`reachDiffRows`): a rule table has one
/// value for a subject, a shortcut action any number (#4312).
struct ReachValues<Value: Hashable> {
    let profiles: [String]
    let shared: [String: [Value]]
    private let byProfile: [String: [String: [Value]]]
    /// How a profile's value reaches, nil where the family keeps no
    /// value equal to the shared one as its own (a shortcut's).
    private let reach: (String, String) -> RuleReach?

    func held(_ key: String, _ profile: String) -> [Value] {
        byProfile[profile]?[key] ?? []
    }

    /// Whether `profile` follows the shared value, equal to it or not;
    /// nil where the family does not tell.
    func isShared(_ key: String, _ profile: String) -> Bool? {
        reach(key, profile)?.isShared
    }

    /// The profiles whose value moved between following the shared one
    /// and being their own, the value itself staying (#4448).
    func regrounded(_ key: String, to new: Self) -> [String] {
        profiles.filter { profile in
            guard !held(key, profile).isEmpty,
                held(key, profile) == new.held(key, profile),
                let old = reach(key, profile),
                let now = new.reach(key, profile)
            else { return false }
            return old.isShared != now.isShared
        }
    }

    /// The reach column's words for `profile`'s value.
    @MainActor
    func reachWords(_ key: String, _ profile: String) -> String? {
        switch reach(key, profile) {
        case .shared?: RuleReachWords.allProfiles
        case .listed(let members)?:
            RuleReachWords.listed(profiles.filter(members.contains))
        case nil: nil
        }
    }

    /// Every subject the base or a profile holds a value for.
    var keys: Set<String> {
        Set(shared.keys).union(byProfile.values.flatMap(\.keys))
    }
}

extension ReachValues where Value: Sendable {
    init(_ table: RuleReachTable<Value>) {
        profiles = table.profiles
        shared = table.base.mapValues { [$0] }
        byProfile = Dictionary(
            uniqueKeysWithValues: table.profiles.map {
                ($0, table.resolved(for: $0).mapValues { [$0] })
            }
        )
        reach = { table.reach(of: $0, editing: $1) }
    }
}

extension ReachValues where Value == String {
    init(_ table: KeyRowTable) {
        func values(_ rows: [KeyRow]) -> [String: [String]] {
            rows.reduce(into: [:]) { result, row in
                guard let key = row.key else { return }
                let value = row.value
                if result[key]?.contains(value) != true {
                    result[key, default: []].append(value)
                }
            }
        }
        profiles = table.profiles
        shared = values(table.shared)
        byProfile = Dictionary(
            uniqueKeysWithValues: table.profiles.map {
                ($0, values(table.rows(for: $0)))
            }
        )
        reach = { _, _ in nil }
    }
}
