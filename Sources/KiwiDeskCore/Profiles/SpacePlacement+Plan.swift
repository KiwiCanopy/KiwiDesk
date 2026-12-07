import Foundation

/// The frozen positional plan (#53, #3294), kept for one release as
/// the #3805 upgrade crossing's input alone: no placement reads it.
/// The next minor deletes it with the crossing (profiles.md).
extension SpacePlacement {
    /// Where the plan put each numbered Space on `displays`: Spaces
    /// 1–4 on the main screen; 5–8 on a second; with three, 5–7 and
    /// 8–10; each further screen the next number. Main first, then
    /// left to right (`PositionalDisplays`).
    public static func numberedPlan(
        displays: [Display],
        mainID: DisplayID?
    ) -> [SpaceID: DisplayID] {
        let ordered = PositionalDisplays.ordered(displays, mainID: mainID)
        guard !ordered.isEmpty else { return [:] }
        let plan = frozenPlan[min(ordered.count, frozenPlan.count) - 1]
        var assignment: [SpaceID: DisplayID] = [:]
        for (screen, numbers) in plan.enumerated() {
            for number in numbers {
                assignment[SpaceID(number)] = ordered[screen].id
            }
        }
        var next = (plan.last?.upperBound ?? 0) + 1
        for screen in plan.count..<ordered.count {
            assignment[SpaceID(next)] = ordered[screen].id
            next += 1
        }
        return assignment
    }

    /// The plan's screen for `space` at `count` screens, 1-based and
    /// main first, with no geometry: what the byte step that ends the
    /// crossing writes as a Screen number (#3805 ruling 5). Nil for a
    /// Space the plan does not name.
    public static func positionalScreenIndex(
        space: SpaceID,
        count: Int
    ) -> Int? {
        guard count > 0, let number = Int(space.raw) else { return nil }
        let plan = frozenPlan[min(count, frozenPlan.count) - 1]
        if let index = plan.firstIndex(where: { $0.contains(number) }) {
            return index + 1
        }
        let past = (plan.last?.upperBound ?? 0) + 1
        let extra = plan.count + (number - past)
        return number >= past && extra < count ? extra + 1 : nil
    }

    /// Each screen's Space numbers, per connected-screen count up to
    /// three, main screen first.
    private static let frozenPlan: [[ClosedRange<Int>]] = [
        [1...4],
        [1...4, 5...8],
        [1...4, 5...7, 8...10],
    ]
}
