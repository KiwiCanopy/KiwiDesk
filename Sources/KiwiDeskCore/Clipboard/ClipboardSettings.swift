import Foundation

/// The clipboard history's settings (#4167 ▸ Settings).
public struct ClipboardSettings: Equatable, Sendable {
    /// The steps of *Remove items after*. The raw value is stored.
    public enum RemoveAfter: String, Codable, Sendable, CaseIterable {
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

    public var isEnabled = false
    public var removeAfter = RemoveAfter.week
    /// Megabytes of 1,000,000 bytes; 0 is no limit.
    public var historyLimit = 1_000
    /// Megabytes; a larger copy is not recorded, 0 records any.
    public var skipLargerThan = 50
    /// Seconds in which a copy that extends or trims the newest
    /// item replaces it; 0 turns merging off.
    public var mergeWithin: TimeInterval = 30

    /// Apps whose copies are not recorded, by `AppRef.listKey`,
    /// beside the built-in ones (`ClipboardSkipRules`).
    public var skipApps: [String] = []
    /// Whether a copy made on another device (Universal Clipboard) is
    /// recorded. Off, it is on the pasteboard alone, and its data is
    /// never asked for. On, a password copied on an iPhone may land in
    /// the history: only a marker on the copy tells it.
    public var recordsRemoteCopies = true

    public init() {}

    /// `historyLimit` in bytes, nil for no limit.
    var historyLimitBytes: Int? { Self.bytes(megabytes: historyLimit) }

    /// `skipLargerThan` in bytes, nil for no limit.
    var skipLargerThanBytes: Int? { Self.bytes(megabytes: skipLargerThan) }

    static func bytes(megabytes: Int) -> Int? {
        guard megabytes > 0 else { return nil }
        let (bytes, overflow) = megabytes.multipliedReportingOverflow(
            by: 1_000_000
        )
        return overflow ? nil : bytes
    }
}
