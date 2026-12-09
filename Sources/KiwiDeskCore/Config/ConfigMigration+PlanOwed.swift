import Foundation

/// A profile written before #3805 notes which screen counts still owe
/// the numbered plan's crossing (`PlanOwedMigrationTests`): a Space
/// with no pin went where the frozen plan put it, and from now on it
/// follows the main screen, so each count of two or more screens the
/// profile knows, at which a Space has no pin or the Main list names
/// one, is listed in `plan_owed` for the crossing to pin
/// (`migratingPlanCrossed`). Where none owes, the Main list leaves with
/// nothing to read it. A count the profile knows is one its sets, its
/// `screen_counts` or its pins name. Reaches a profile root and a
/// bundle's `profiles[]`; `gui.json` stores neither. Gated on the
/// format, since no key is renamed.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history.
    static let planOwedProfileFormat = 48
    static let planOwedBundleFormat = 61
    /// The keys it reads and writes, spelled as history.
    static let planOwedKey = "plan_owed"
    static let planOwedMainKey = "main_spaces"
    static let planOwedSpacesKey = "spaces"
    static let planOwedModesKey = "space_modes"

    @Sendable
    static func migratingPlanOwed(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            gate: { data in
                stampBelow(
                    data,
                    file: planOwedProfileFormat,
                    bundle: planOwedBundleFormat
                )
            },
            rewriting: withPlanOwed,
            editing: { _ in nil }
        )
    }

    /// The root, where it is a profile, and a bundle's inline
    /// profiles.
    static func withPlanOwed(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else {
            return (node, false)
        }
        switch shape(of: root) {
        case .profile:
            let changed = stampPlanOwed(&root)
            return (root, changed)
        case .bundle:
            guard
                var profiles = root[slotCountsProfilesKey]
                    as? [[String: Any]]
            else { return (root, false) }
            var changed = false
            for index in profiles.indices
            where stampPlanOwed(&profiles[index]) {
                changed = true
            }
            if changed { root[slotCountsProfilesKey] = profiles }
            return (root, changed)
        case .gui, .palettes, .looks:
            return (root, false)
        }
    }

    /// One profile's owed counts; true where it changed.
    static func stampPlanOwed(_ profile: inout [String: Any]) -> Bool {
        let mains = profile[planOwedMainKey] as? [String] ?? []
        let pins =
            profile[slotCountsPinsKey] as? [String: [String]] ?? [:]
        var spaces = Set(profile[planOwedSpacesKey] as? [String] ?? [])
        if let modes = profile[planOwedModesKey] as? [String: Any] {
            spaces.formUnion(modes.keys)
        }
        spaces.formUnion(pins.keys)
        spaces.formUnion(mains)
        let owed = planCounts(of: profile, pins: pins).filter { count in
            !mains.isEmpty
                || spaces.contains { space in
                    !(pins[space] ?? []).contains {
                        pinCount(of: $0) == count
                    }
                }
        }
        guard owed.isEmpty else {
            profile[planOwedKey] = owed.sorted()
            return true
        }
        return profile.removeValue(forKey: planOwedMainKey) != nil
    }

    /// The counts of two or more screens `profile` knows.
    private static func planCounts(
        of profile: [String: Any],
        pins: [String: [String]]
    ) -> Set<Int> {
        var counts = Set(profile[slotCountsCountsKey] as? [Int] ?? [])
        for set in profile[slotCountsSetsKey] as? [[String: Any]] ?? [] {
            if let monitors = set[slotCountsMonitorsKey] as? [String] {
                counts.insert(monitors.count)
            }
        }
        for keys in pins.values {
            counts.formUnion(keys.compactMap(pinCount))
        }
        return counts.filter { $0 >= 2 }
    }

    /// Format 47's `C/N` or `C/N#id`'s count C.
    private static func pinCount(of key: String) -> Int? {
        key.split(separator: "/", maxSplits: 1).first.flatMap {
            Int($0)
        }
    }
}
