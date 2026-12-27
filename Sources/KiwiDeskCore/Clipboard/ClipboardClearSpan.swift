import Foundation

/// `ClipboardClearRange` as a command names it (#4167).
enum ClipboardClearSpan: String, APIChoiceType {
    case lastHour = "last_hour"
    case today
    case todayAndYesterday = "today_and_yesterday"
    case all
    case custom

    /// nil where `days` do not fit: two for `custom`, else none.
    func range(days: [String]) -> ClipboardClearRange? {
        guard self == .custom else {
            guard days.isEmpty else { return nil }
            switch self {
            case .lastHour: return .lastHour
            case .today: return .today
            case .todayAndYesterday: return .todayAndYesterday
            case .all: return .all
            case .custom: return nil
            }
        }
        let dates = days.compactMap(Self.day)
        guard days.count == 2, dates.count == 2 else { return nil }
        return .custom(from: dates[0], to: dates[1])
    }

    /// Noon of a `YYYY-MM-DD`, which every time zone has.
    static func day(_ text: String) -> Date? {
        guard text.wholeMatch(of: /[0-9]{4}-[0-9]{2}-[0-9]{2}/) != nil
        else { return nil }
        let parts = text.split(separator: "-").compactMap { Int($0) }
        let calendar = Calendar(identifier: .gregorian)
        let wanted = DateComponents(
            year: parts[0],
            month: parts[1],
            day: parts[2],
            hour: 12
        )
        guard let date = calendar.date(from: wanted) else { return nil }
        // The 31st of a short month would run on into the next.
        let found = calendar.dateComponents([.month, .day], from: date)
        return found.month == parts[1] && found.day == parts[2]
            ? date : nil
    }
}
