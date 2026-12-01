import Foundation

/// Reads of the monitor combinations a profile covers (#1530), of
/// any screen counts (#3644).
extension Profile {
    /// Every screen count this profile knows (#3644): its sets' and
    /// the dormant ones, never empty — a profile built while no screen
    /// was known knows count 0. A reader judging "is this profile for
    /// these screens" asks `knows(count:)`, and one naming a single
    /// count takes `filingCount(connected:)`, never a set's length or
    /// an element picked from this set (`ScreenCountReaderCensusTests`).
    public var screenCounts: Set<Int> {
        let counts = Set(monitorSets.map(\.monitors.count))
            .union(dormantScreenCounts ?? [])
        return counts.isEmpty ? [0] : counts
    }

    /// Whether this profile knows `count` screens: it holds a set of
    /// that many, or kept the count when its last such set was
    /// claimed (#1530).
    public func knows(count: Int) -> Bool {
        screenCounts.contains(count)
    }

    /// `counts` for a machine reply, ascending: `2`, `1 or 2`.
    public static func spelled(_ counts: Set<Int>) -> String {
        counts.sorted().map(String.init).joined(separator: " or ")
    }

    /// Holds no monitor combination: never auto-matched, loadable
    /// by hand, re-claiming a set on its next save or load (#1530).
    public var isDormant: Bool { monitorSets.isEmpty }

    /// The stored set covering `fingerprints` (compared as
    /// sorted arrays, not sets), if any.
    public func set(
        matching fingerprints: [String]
    ) -> MonitorSet? {
        monitorSets.first { $0.matches(fingerprints) }
    }

    /// The count a deliberate act on this profile files under — a
    /// default, a last used: `connected` where it knows that many
    /// screens, else the one count it knows; nil for a profile that
    /// knows several counts and not `connected`.
    public func filingCount(connected: Int) -> Int? {
        if knows(count: connected) { return connected }
        let counts = screenCounts
        return counts.count == 1 ? counts.first : nil
    }

    /// The stored sets of `count` screens, in stored order.
    public func sets(count: Int) -> [MonitorSet] {
        monitorSets.filter { $0.monitors.count == count }
    }
}

extension Profile {
    /// `counts` less those a set of `sets` holds, ascending; nil
    /// where none is left, so a profile holding every count it knows
    /// stores no `screen_counts`.
    static func dormant(
        _ counts: Set<Int>,
        beside sets: [MonitorSet]
    ) -> [Int]? {
        let held = Set(sets.map(\.monitors.count))
        let dormant = counts.filter { $0 > 0 && !held.contains($0) }
        return dormant.isEmpty ? nil : dormant.sorted()
    }
}

extension Profile {
    /// Adds `set` with `arrangement`, numbered in `order`, as its
    /// count's pins — the count's admission at the New Screen Setup
    /// window's Use and the Profiles page's pick (#3644, #3768). A
    /// pin moves to the number its screen holds in `set`, the k-th
    /// twin of a screen to its k-th copy there.
    mutating func upsert(
        _ set: MonitorSet,
        arrangement: [SpaceID: ScreenSlotKey],
        shownIn order: ScreenOrder
    ) {
        upsert(set, reordering: true)
        let stored = ScreenOrder(set.monitors)
        let shown = order.fingerprints
        takePins(
            arrangement.compactMapValues { slot in
                guard order.holds(slot) else { return nil }
                let screen = shown[slot.number - 1]
                let copy = shown[..<(slot.number - 1)]
                    .filter { $0 == screen }.count
                let numbers = stored.numbers(of: screen)
                guard numbers.indices.contains(copy) else { return nil }
                return stored.key(number: numbers[copy], areaID: slot.areaID)
            },
            through: stored
        )
    }
}
