import Foundation

/// Reads of the monitor combinations a profile covers (#1530).
extension Profile {
    /// Every screen count this profile knows (#3644): its sets' and
    /// the dormant one, never empty — a profile built while no screen
    /// was known knows count 0. A reader judging "is this profile for
    /// these screens" asks `knows(count:)`, and one naming a single
    /// count takes `filingCount(connected:)`, never a set's length or
    /// an element picked from this set (`ScreenCountReaderCensusTests`).
    public var screenCounts: Set<Int> {
        let counts = Set(monitorSets.map(\.monitors.count))
            .union(dormantScreenCount.map { [$0] } ?? [])
        return counts.isEmpty ? [0] : counts
    }

    /// Whether this profile knows `count` screens: it holds a set of
    /// that many, or kept the count when its last set was claimed
    /// (#1530).
    public func knows(count: Int) -> Bool {
        screenCounts.contains(count)
    }

    /// `counts` for a machine reply, ascending: `2`, `1 or 2`.
    public static func spelled(_ counts: Set<Int>) -> String {
        counts.sorted().map(String.init).joined(separator: " or ")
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

}

extension Profile {
    /// All entries must share one `monitors` length — the first
    /// entry's length is canonical, mismatched entries dropped.
    static func sanitized(_ sets: [MonitorSet]) -> [MonitorSet] {
        guard let canonical = sets.first?.monitors.count else {
            return []
        }
        return sets.filter { $0.monitors.count == canonical }
    }
}
