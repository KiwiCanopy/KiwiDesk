import Foundation
import KiwiDeskCore

/// The headings of the Clipboard side's list, in their order.
enum ClipboardGroup: CaseIterable, Hashable {
    case favorites
    case today
    case yesterday
    case earlier

    static func of(
        _ item: ClipboardItem,
        now: Date,
        calendar: Calendar
    ) -> ClipboardGroup {
        if item.isFavorite { return .favorites }
        let today = calendar.startOfDay(for: now)
        if item.date >= today { return .today }
        let before = calendar.date(byAdding: .day, value: -1, to: today)
        return item.date >= before ?? today ? .yesterday : .earlier
    }
}

/// The Clipboard side's list (#4167): the items a query and the
/// chips let through, grouped, and the selected one. Pure. The
/// selection is an item's id and never a place, so an item that
/// moves keeps it.
struct ClipboardListState: Equatable {
    struct Row: Equatable, Identifiable {
        let item: ClipboardItem
        /// Where the query was found, nil without one.
        let match: ClipboardMatch?
        /// The place of the file it is named after, nil where it has
        /// none: the one the query found, else the one the chips
        /// found, else the first.
        let namedFile: Int?
        let group: ClipboardGroup
        /// The first of its group, which draws the heading.
        let opensGroup: Bool

        var id: UUID { item.id }
    }

    /// Newest copy first, as Core hands them over.
    private(set) var items: [ClipboardItem]
    /// What the query found, nil without a query.
    private(set) var matches: [UUID: ClipboardMatch]?
    private(set) var filters: ClipboardFilters
    private(set) var now: Date
    let calendar: Calendar
    private(set) var rows: [Row] = []
    private(set) var selectedID: UUID?

    init(
        items: [ClipboardItem],
        matches: [ClipboardMatch]? = nil,
        filters: ClipboardFilters = ClipboardFilters(),
        now: Date,
        calendar: Calendar = .current
    ) {
        self.items = items
        self.matches = matches.map(Self.byID)
        self.filters = filters
        self.now = now
        self.calendar = calendar
        build()
        selectedID = rows.first?.id
    }

    var selection: Int? {
        selectedID.flatMap { id in rows.firstIndex { $0.id == id } }
    }

    var selected: Row? { selection.map { rows[$0] } }

    var groupCount: Int { rows.filter(\.opensGroup).count }

    /// A new answer to the query, or another filter, starts at the
    /// first row, which ⌘1 names too.
    mutating func show(
        matches: [ClipboardMatch]?,
        filters: ClipboardFilters
    ) {
        self.matches = matches.map(Self.byID)
        self.filters = filters
        build()
        selectedID = rows.first?.id
    }

    /// The history changed, and the query is not searched again yet:
    /// what it found so far holds.
    mutating func refresh(items: [ClipboardItem], now: Date) {
        refresh(
            items: items,
            matches: matches.map { Array($0.values) },
            now: now
        )
    }

    /// More of what the query finds, beside what it found so far.
    mutating func add(matches more: [ClipboardMatch]) {
        let all = (matches ?? [:]).merging(Self.byID(more)) { $1 }
        refresh(items: items, matches: Array(all.values), now: now)
    }

    /// The history changed. The selection stays on its item; where
    /// that one is gone, it goes to the row that took its place, else
    /// to the one above.
    mutating func refresh(
        items: [ClipboardItem],
        matches: [ClipboardMatch]?,
        now: Date
    ) {
        let place = selection
        self.items = items
        self.matches = matches.map(Self.byID)
        self.now = now
        build()
        if selection == nil {
            selectedID = place.flatMap { place in
                rows.isEmpty ? nil : rows[min(place, rows.count - 1)].id
            }
            if selectedID == nil { selectedID = rows.first?.id }
        }
    }

    mutating func select(_ id: UUID) {
        if rows.contains(where: { $0.id == id }) { selectedID = id }
    }

    mutating func step(_ delta: Int, wrap: Bool) {
        guard let selection else { return }
        let next = JumpList.stepped(
            selection,
            by: delta,
            count: rows.count,
            wrap: wrap
        )
        selectedID = rows[next].id
    }

    private mutating func build() {
        let shown = items.filter { item in
            (matches.map { $0[item.id] != nil } ?? true)
                && filters.admits(item, now: now, calendar: calendar)
        }
        let grouped = Dictionary(grouping: shown) {
            ClipboardGroup.of($0, now: now, calendar: calendar)
        }
        rows = ClipboardGroup.allCases.flatMap { group in
            (grouped[group] ?? []).enumerated().map { place, item in
                Row(
                    item: item,
                    match: matches?[item.id],
                    namedFile: namedFile(of: item),
                    group: group,
                    opensGroup: place == 0
                )
            }
        }
    }

    private func namedFile(of item: ClipboardItem) -> Int? {
        if case .file(let place)? = matches?[item.id]?.place,
            item.files.indices.contains(place)
        {
            return place
        }
        return filters.file(of: item) ?? item.files.indices.first
    }

    private static func byID(
        _ matches: [ClipboardMatch]
    ) -> [UUID: ClipboardMatch] {
        Dictionary(matches.map { ($0.id, $0) }) { first, _ in first }
    }
}
