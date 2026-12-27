import Foundation

/// The choices of Clear History… (#4167), by an item's date.
public enum ClipboardClearRange: Equatable, Sendable {
    case lastHour
    case today
    case todayAndYesterday
    case all
    /// Whole days, both included, in either order.
    case custom(from: Date, to: Date)

    /// The dates it covers. Every choice but a custom one is open
    /// at the end: a clock set back leaves items dated after now.
    func dates(now: Date, calendar: Calendar) -> ClosedRange<Date> {
        let today = calendar.startOfDay(for: now)
        switch self {
        case .lastHour:
            return now.addingTimeInterval(-3_600)...Date.distantFuture
        case .today:
            return today...Date.distantFuture
        case .todayAndYesterday:
            let yesterday = calendar.date(
                byAdding: .day,
                value: -1,
                to: today
            )
            return (yesterday ?? today)...Date.distantFuture
        case .all:
            return Date.distantPast...Date.distantFuture
        case .custom(let from, let to):
            let first = calendar.startOfDay(for: min(from, to))
            let last = calendar.startOfDay(for: max(from, to))
            let next =
                calendar.date(byAdding: .day, value: 1, to: last)
                ?? max(from, to)
            // Up to the next midnight, which belongs to that day.
            let end = next.timeIntervalSinceReferenceDate.nextDown
            return first...Date(timeIntervalSinceReferenceDate: end)
        }
    }
}

/// A range with its dates settled once, so the sheet counts the very
/// items its Clear removes, midnight between the two or not.
public struct ClipboardClearScope: Equatable, Sendable {
    let dates: ClosedRange<Date>
}

/// How a clear went, as `clipboard.current` says it.
enum ClipboardClearOutcome: String {
    case running
    case done
    case failed
}

/// What a clear would remove: the count and size its sheet names.
public struct ClipboardTally: Equatable, Sendable {
    public let count: Int
    public let bytes: Int
}
