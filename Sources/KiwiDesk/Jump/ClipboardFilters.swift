import Foundation
import KiwiDeskCore

/// The Clipboard side's date chip (#4167): the days it shows.
enum ClipboardSpan: CaseIterable, Hashable {
    case anyTime
    case today
    case yesterday
    case last7Days
    case last30Days
    case lastYear

    /// Whole days, counted back from the day of `now`.
    func contains(_ date: Date, now: Date, calendar: Calendar) -> Bool {
        let today = calendar.startOfDay(for: now)
        func back(_ component: Calendar.Component, _ count: Int) -> Date {
            calendar.date(byAdding: component, value: -count, to: today)
                ?? today
        }
        switch self {
        case .anyTime: return true
        case .today: return date >= today
        case .yesterday: return date >= back(.day, 1) && date < today
        case .last7Days: return date >= back(.day, 6)
        case .last30Days: return date >= back(.day, 29)
        case .lastYear: return date >= back(.year, 1)
        }
    }
}

/// What the chips under the field let through. No kind on means
/// every kind.
struct ClipboardFilters: Equatable {
    var kinds: Set<ClipboardKind> = []
    var span = ClipboardSpan.anyTime

    var isOn: Bool { self != ClipboardFilters() }

    func admits(
        _ item: ClipboardItem,
        now: Date,
        calendar: Calendar
    ) -> Bool {
        (kinds.isEmpty || kinds.contains(item.kind))
            && span.contains(item.date, now: now, calendar: calendar)
    }

    mutating func toggle(_ kind: ClipboardKind) {
        if kinds.remove(kind) == nil { kinds.insert(kind) }
    }

    /// ← and →: All, Text, Images, Files. Two kinds at once, which
    /// only a click makes, step from the first or the last of them.
    mutating func stepKind(_ delta: Int, wrap: Bool) {
        let stops = [nil] + ClipboardKind.allCases.map(Optional.some)
        let on = stops.indices.filter { index in
            stops[index].map(kinds.contains) ?? false
        }
        let at = (delta < 0 ? on.first : on.last) ?? 0
        let next = JumpList.stepped(
            at,
            by: delta,
            count: stops.count,
            wrap: wrap
        )
        kinds = Set([stops[next]].compactMap { $0 })
    }

    /// ⌘← and ⌘→: the date chip's choices in their order.
    mutating func stepSpan(_ delta: Int, wrap: Bool) {
        let all = ClipboardSpan.allCases
        let next = JumpList.stepped(
            all.firstIndex(of: span) ?? 0,
            by: delta,
            count: all.count,
            wrap: wrap
        )
        span = all[next]
    }
}
