import Foundation
import Testing

@testable import KiwiDeskCore

/// The size limit counts every stored byte and spares favorites.
@Suite("Clipboard size limit (#4167)")
struct ClipboardSizeTests {
    private let overhead = ClipboardSeal.overhead

    private func item(
        _ name: String,
        at offset: TimeInterval,
        favorite: Bool = false,
        bytes: Int = 1_000
    ) -> ClipboardItem {
        ClipboardIndexTests.item(
            name,
            at: offset,
            favorite: favorite,
            bytes: bytes
        )
    }

    @Test("One item's cost is exactly what it adds to the store")
    func costIsExact() throws {
        let first = item("a", at: 1)
        let second = item("b", at: 2)
        let one = try ClipboardIndex(items: [first])
            .storedBytes(overhead: overhead)
        let two = try ClipboardIndex(items: [first, second])
            .storedBytes(overhead: overhead)
        #expect(try two - one == ClipboardIndex.cost(of: second))
    }

    @Test("The oldest that is no favorite goes, and no more than needed")
    func evictsOldest() throws {
        var index = ClipboardIndex(items: [
            item("star", at: 0, favorite: true), item("a", at: 1),
            item("b", at: 2), item("c", at: 3),
        ])
        let full = try index.storedBytes(overhead: overhead)
        try index.evict(toFit: full, overhead: overhead)
        #expect(index.items.count == 4)
        try index.evict(toFit: full - 1, overhead: overhead)
        #expect(index.items.map(\.preview) == ["c", "b", "star"])
        #expect(try index.storedBytes(overhead: overhead) <= full - 1)
        try index.evict(toFit: nil, overhead: overhead)
        #expect(index.items.count == 3)
    }

    @Test("Favorites that fill the limit refuse a copy, evicting nothing")
    func favoritesFill() throws {
        let new = item("new", at: 9)
        var index = ClipboardIndex(items: [
            item("star", at: 0, favorite: true, bytes: 5_000),
            item("a", at: 1), new,
        ])
        let before = index
        #expect(throws: ClipboardIndex.Refusal.favoritesFillLimit) {
            try index.evict(toFit: 5_500, overhead: overhead, adding: new.id)
        }
        #expect(index == before)
    }

    @Test("A copy larger than the whole limit is refused as that")
    func largerThanLimit() throws {
        let new = item("new", at: 9, bytes: 9_000)
        var index = ClipboardIndex(items: [item("a", at: 1), new])
        let before = index
        #expect(throws: ClipboardIndex.Refusal.largerThanLimit) {
            try index.evict(toFit: 8_000, overhead: overhead, adding: new.id)
        }
        #expect(index == before)
    }

    @Test("A megabyte is 1,000,000 bytes and 0 is no limit")
    func megabytes() {
        #expect(ClipboardSettings.bytes(megabytes: 250) == 250_000_000)
        #expect(ClipboardSettings.bytes(megabytes: 0) == nil)
        #expect(ClipboardSettings.bytes(megabytes: .max) == nil)
        #expect(ClipboardSettings().historyLimitBytes == 1_000_000_000)
        #expect(ClipboardSettings().removeAfter == .week)
        #expect(ClipboardSettings().mergeWithin == 30)
    }
}
