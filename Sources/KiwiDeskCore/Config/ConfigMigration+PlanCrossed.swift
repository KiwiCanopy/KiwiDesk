import Foundation

/// Crosses in the bytes whatever #3805's crossing still owes, and
/// drops the debt (#3810, `PlanCrossedMigrationTests`): at each
/// count in `plan_owed`, a Space pinned at that count keeps its pin,
/// an unpinned Space on the Main list follows main, and any other
/// Space is pinned to the screen the frozen plan gave it, as its
/// positional index (main first) at that count, unless that is
/// main. Then `plan_owed` and `main_spaces` leave every profile.
/// The accepted cost is `docs/design-decisions.md`'s (*The crossing
/// ends after one release*). Reaches a profile root and a bundle's
/// `profiles[]`; `gui.json` stores neither. Gated on the format,
/// since no key is renamed.
extension ConfigMigration {
    /// The formats this step introduced, per shape, spelled as
    /// history.
    static let planCrossedProfileFormat = 49
    static let planCrossedBundleFormat = 62

    @Sendable
    static func migratingPlanCrossed(_ data: Data) -> Data? {
        surgicallyApplying(
            data,
            gate: { data in
                stampBelow(
                    data,
                    file: planCrossedProfileFormat,
                    bundle: planCrossedBundleFormat
                )
            },
            rewriting: withPlanCrossed,
            editing: { _ in nil }
        )
    }

    /// The root, where it is a profile, and a bundle's inline
    /// profiles.
    static func withPlanCrossed(_ node: Any) -> (Any, Bool) {
        guard var root = node as? [String: Any] else {
            return (node, false)
        }
        switch shape(of: root) {
        case .profile:
            let changed = crossPlan(&root)
            return (root, changed)
        case .bundle:
            guard
                var profiles = root[slotCountsProfilesKey]
                    as? [[String: Any]]
            else { return (root, false) }
            var changed = false
            for index in profiles.indices
            where crossPlan(&profiles[index]) {
                changed = true
            }
            if changed { root[slotCountsProfilesKey] = profiles }
            return (root, changed)
        case .gui, .palettes, .looks:
            return (root, false)
        }
    }

    /// One profile crossed at every owed count, its debt dropped;
    /// true where it changed.
    static func crossPlan(_ profile: inout [String: Any]) -> Bool {
        let owed = profile[planOwedKey] as? [Int] ?? []
        let mains = Set(spaceIDs(profile[planOwedMainKey]))
        var pins =
            profile[slotCountsPinsKey] as? [String: [String]] ?? [:]
        var spaces = Set(spaceIDs(profile[planOwedSpacesKey]))
        if let modes = profile[planOwedModesKey] as? [String: Any] {
            spaces.formUnion(modes.keys)
        }
        spaces.formUnion(pins.keys)
        spaces.formUnion(mains)
        var pinned = false
        for count in owed where count >= 2 {
            for space in spaces.sorted() where !mains.contains(space) {
                let keys = pins[space] ?? []
                guard
                    !keys.contains(where: {
                        crossedPinCount(of: $0) == count
                    }),
                    let screen = planScreen(of: space, count: count),
                    screen != 1
                else { continue }
                pins[space] = keys + ["\(count)/\(screen)"]
                pinned = true
            }
        }
        if pinned { profile[slotCountsPinsKey] = pins }
        let owedLeft = profile.removeValue(forKey: planOwedKey) != nil
        let mainLeft = profile.removeValue(forKey: planOwedMainKey) != nil
        return pinned || owedLeft || mainLeft
    }

    /// The frozen plan's screen for `space` at `count` screens,
    /// 1-based and main first: Spaces 1–4 on the first; 5–8 on a
    /// second; with three, 5–7 and 8–10; each further screen the
    /// next number. Nil for a Space it does not name.
    static func planScreen(of space: String, count: Int) -> Int? {
        guard count > 0, let number = Int(space) else { return nil }
        let plan = frozenPlan[min(count, frozenPlan.count) - 1]
        if let index = plan.firstIndex(where: { $0.contains(number) }) {
            return index + 1
        }
        let past = (plan.last?.upperBound ?? 0) + 1
        let extra = plan.count + (number - past)
        return number >= past && extra < count ? extra + 1 : nil
    }

    /// Each screen's Space numbers, per screen count up to three,
    /// spelled as history (#53, #3294).
    private static let frozenPlan: [[ClosedRange<Int>]] = [
        [1...4],
        [1...4, 5...8],
        [1...4, 5...7, 8...10],
    ]

    /// A stored Space id list, a number spelled as an integer read as
    /// its string (AGENTS.md §5).
    static func spaceIDs(_ value: Any?) -> [String] {
        (value as? [Any] ?? []).compactMap { element in
            if let string = element as? String { return string }
            return (element as? Int).map(String.init)
        }
    }

    /// A stored `C/N` or `C/N#id` key's count C.
    private static func crossedPinCount(of key: String) -> Int? {
        key.split(separator: "/", maxSplits: 1).first.flatMap {
            Int($0)
        }
    }
}
