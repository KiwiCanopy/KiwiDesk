import KiwiDeskCore

/// What the shared base and each profile hold per subject, in the one
/// shape the save pill compares (`reachDiffRows`): a rule table has one
/// value for a subject, a shortcut action any number (#4312).
struct ReachValues<Value: Hashable> {
    let profiles: [String]
    let shared: [String: [Value]]
    private let byProfile: [String: [String: [Value]]]

    func held(_ key: String, _ profile: String) -> [Value] {
        byProfile[profile]?[key] ?? []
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
    }
}
