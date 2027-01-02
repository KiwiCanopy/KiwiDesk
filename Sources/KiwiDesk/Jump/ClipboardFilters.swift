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
    var kinds: Set<ClipboardKind> = [] {
        didSet { if !kinds.contains(.files) { fileType = nil } }
    }
    var span = ClipboardSpan.anyTime
    /// What Files is narrowed to (#4640), nil for any type. It goes
    /// with Files, so no hidden filter comes back later.
    private(set) var fileType: ClipboardFileType?

    var isOn: Bool { self != ClipboardFilters() }

    func admits(
        _ item: ClipboardItem,
        now: Date,
        calendar: Calendar
    ) -> Bool {
        admits(item)
            && span.contains(item.date, now: now, calendar: calendar)
    }

    private func admits(_ item: ClipboardItem) -> Bool {
        if kinds.isEmpty { return true }
        // Images finds a copied picture file too, beside a narrowed
        // Files as well as alone.
        guard item.kind == .files, asksForAFile
        else { return kinds.contains(item.kind) }
        return file(of: item) != nil
    }

    /// Whether the chips want some files of an item and not others.
    private var asksForAFile: Bool {
        kinds.contains(.files)
            ? fileType != nil : kinds.contains(.image)
    }

    /// The place of the first file the chips ask for, which then names
    /// the row; nil where they ask for none in particular.
    func file(of item: ClipboardItem) -> Int? {
        guard asksForAFile else { return nil }
        let findsImages = kinds.contains(.image)
        return item.files.firstIndex {
            fileType?.holds($0) == true
                || findsImages && ClipboardFileType.isImage($0)
        }
    }

    /// Turns Files on with it, so a type always shows.
    mutating func pick(_ type: ClipboardFileType?) {
        if type != nil { kinds.insert(.files) }
        fileType = type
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

    /// ⌥← and ⌥→: the types in the menu's order. From any other filter
    /// they turn Files on alone, with the first or the last type.
    mutating func stepFileType(_ delta: Int, wrap: Bool) {
        let all = ClipboardFileType.allCases
        guard kinds.contains(.files) else {
            kinds = []
            return pick(delta < 0 ? all.last : all.first)
        }
        let stops = [nil] + all.map(Optional.some)
        let next = JumpList.stepped(
            stops.firstIndex(of: fileType) ?? 0,
            by: delta,
            count: stops.count,
            wrap: wrap
        )
        pick(stops[next])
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
