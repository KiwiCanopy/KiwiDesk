import Foundation

// Every value a key holds (#4312). A table files one value per key;
// an action can have more chords, shared (`baseExtras`,
// `sharedExtras`) or a profile's own (`extras`). A reader asking which
// chords an action holds takes them all here, never `resolved`.

extension RuleReachTable {
    /// Every value `profile` holds for `key`, the filed one first. A
    /// name no profile has reads the base, as `resolved` does.
    public func values(_ key: String, for profile: String) -> [Value] {
        let shared =
            profiles.contains(profile)
            ? sharedExtras[profile]?[key] : baseExtras[key]
        return Self.distinct(
            (resolved(key, for: profile).map { [$0] } ?? [])
                + (shared ?? []) + (extras[profile]?[key] ?? [])
        )
    }

    /// Every shared value of `key`, the filed one first.
    public func baseValues(_ key: String) -> [Value] {
        guard let first = base[key] else { return [] }
        return Self.distinct([first] + (baseExtras[key] ?? []))
    }

    /// Every key any file names, sorted.
    public var allKeys: [String] {
        Set(base.keys).union(entries.values.flatMap(\.keys))
            .union(extras.values.flatMap(\.keys)).sorted()
    }

    /// The keys holding more than one value somewhere.
    public var keysWithExtras: Set<String> {
        Set(baseExtras.keys).union(sharedExtras.values.flatMap(\.keys))
            .union(extras.values.flatMap(\.keys))
    }

    /// This table with `key` filed at `value`, one of its shared ones:
    /// a profile holding it follows, any other leaves it out.
    public func filing(_ key: String, at value: Value) -> Self {
        var table = self
        table.base[key] = value
        for profile in profiles {
            if values(key, for: profile).contains(value) {
                table.entries[profile]?.removeValue(forKey: key)
            } else {
                table.entries[profile, default: [:]]
                    .updateValue(nil, forKey: key)
            }
        }
        return table
    }

    private static func distinct(_ values: [Value]) -> [Value] {
        var seen: Set<Value> = []
        return values.filter { seen.insert($0).inserted }
    }

    /// Drops the further shared values of a key the base no longer
    /// has.
    mutating func dropSharedExtras(_ key: String) {
        baseExtras[key] = nil
        for profile in profiles { sharedExtras[profile]?[key] = nil }
    }
}
