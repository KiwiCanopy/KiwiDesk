import Foundation

/// What the store keeps and for how long (#4167 ▸ Settings).
public struct ClipboardSettings: Equatable, Sendable {
    /// The steps of *Remove items after*. The raw value is stored.
    public enum RemoveAfter: String, Sendable, CaseIterable {
        case hour
        case day
        case week
        case month
        case year

        /// In seconds; a month is 30 days and a year 365.
        public var interval: TimeInterval {
            let day: TimeInterval = 86_400
            switch self {
            case .hour: return 3_600
            case .day: return day
            case .week: return 7 * day
            case .month: return 30 * day
            case .year: return 365 * day
            }
        }
    }

    public var removeAfter = RemoveAfter.week
    /// Megabytes of 1,000,000 bytes; 0 is no limit.
    public var historyLimit = 1_000
    /// Seconds in which a copy that extends or trims the newest
    /// item replaces it; 0 turns merging off.
    public var mergeWithin: TimeInterval = 30

    public init() {}

    /// `historyLimit` in bytes, nil for no limit.
    var historyLimitBytes: Int? { Self.bytes(megabytes: historyLimit) }

    static func bytes(megabytes: Int) -> Int? {
        guard megabytes > 0 else { return nil }
        let (bytes, overflow) = megabytes.multipliedReportingOverflow(
            by: 1_000_000
        )
        return overflow ? nil : bytes
    }
}
