import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Clipboard side's list (#4167): its groups, its filters, and a
/// selection that stays on an item rather than on a place.
@Suite("Clipboard list (#4167)")
@MainActor
struct ClipboardListStateTests {
    private static let hour: TimeInterval = 3_600
    private static let day: TimeInterval = 86_400

    private func state(
        _ items: [ClipboardItem],
        _ filters: ClipboardFilters = ClipboardFilters()
    ) -> ClipboardListState {
        ClipboardListState(
            items: items,
            filters: filters,
            now: ClipboardSideRig.now,
            calendar: ClipboardSideRig.calendar
        )
    }

    private func names(_ state: ClipboardListState) -> [String?] {
        state.rows.map(\.item.preview)
    }

    /// Now is 15:00, so 15 h back is still today and 16 h is not.
    @Test("favorites lead, then the days, each newest first")
    func groups() {
        let list = state([
            ClipboardSideRig.item("now"),
            ClipboardSideRig.item("dawn", ago: 15 * Self.hour),
            ClipboardSideRig.item("last night", ago: 16 * Self.hour),
            ClipboardSideRig.item("kept", ago: 9 * Self.day, favorite: true),
            ClipboardSideRig.item("old", ago: 40 * Self.hour),
        ])
        #expect(names(list) == ["kept", "now", "dawn", "last night", "old"])
        #expect(
            list.rows.map(\.group)
                == [.favorites, .today, .today, .yesterday, .earlier]
        )
        #expect(
            list.rows.map(\.opensGroup) == [true, true, false, true, true]
        )
        #expect(list.selected?.item.preview == "kept")
    }

    @Test("a span counts whole days back from today")
    func spans() {
        let ages: [TimeInterval] = [
            0, 16, 39, 40, 144, 168, 696, 744, 9_600,
        ]
        let items: [ClipboardItem] = ages.map { hours in
            ClipboardSideRig.item("\(hours)", ago: hours * Self.hour)
        }
        func shown(_ span: ClipboardSpan) -> Int {
            state(items, ClipboardFilters(span: span)).rows.count
        }
        #expect(shown(.anyTime) == 9)
        #expect(shown(.today) == 1)
        #expect(shown(.yesterday) == 2)
        #expect(shown(.last7Days) == 5)
        #expect(shown(.last30Days) == 7)
        #expect(shown(.lastYear) == 8)
    }

    @Test("no kind on shows every kind, and two show both")
    func kinds() {
        let items = [
            ClipboardSideRig.item("a"),
            ClipboardSideRig.item(kind: .image),
            ClipboardSideRig.item(kind: .files, files: ["/files/a"]),
        ]
        #expect(state(items).rows.count == 3)
        #expect(
            state(items, ClipboardFilters(kinds: [.image, .files])).rows
                .map(\.item.kind) == [.image, .files]
        )
    }

    @Test("the arrows step the kinds and, with ⌘, the date")
    func steps() {
        var filters = ClipboardFilters()
        var seen: [Set<ClipboardKind>] = []
        for _ in 0..<4 {
            filters.stepKind(1, wrap: true)
            seen.append(filters.kinds)
        }
        #expect(seen == [[.text], [.image], [.files], []])
        filters.stepKind(-1, wrap: false)
        #expect(filters.kinds.isEmpty)
        filters.kinds = [.text, .image]
        filters.stepKind(1, wrap: false)
        #expect(filters.kinds == [.files])
        filters.kinds = [.text, .image]
        filters.stepKind(-1, wrap: false)
        #expect(filters.kinds.isEmpty)
        filters.stepSpan(-1, wrap: true)
        #expect(filters.span == .lastYear)
        filters.stepSpan(1, wrap: false)
        #expect(filters.span == .lastYear)
    }

    @Test("the selection follows its item, else takes the place")
    func selection() {
        let items = ["a", "b", "c"].map { ClipboardSideRig.item($0) }
        var list = state(items)
        list.select(items[1].id)
        var newer = items
        newer.insert(ClipboardSideRig.item("new"), at: 0)
        list.refresh(items: newer, matches: nil, now: ClipboardSideRig.now)
        #expect(list.selected?.item.preview == "b")
        list.refresh(
            items: newer.filter { $0.preview != "b" },
            matches: nil,
            now: ClipboardSideRig.now
        )
        #expect(list.selected?.item.preview == "c")
        // The last row gone: the one above.
        list.refresh(
            items: [newer[0], newer[1]],
            matches: nil,
            now: ClipboardSideRig.now
        )
        #expect(list.selected?.item.preview == "a")
        list.refresh(items: [], matches: nil, now: ClipboardSideRig.now)
        #expect(list.selectedID == nil)
    }
}
