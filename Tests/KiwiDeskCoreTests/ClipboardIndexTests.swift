import Foundation
import Testing

@testable import KiwiDeskCore

/// The pure list: order, copies again, expiry and clears (#4167).
@Suite("Clipboard index (#4167)")
struct ClipboardIndexTests {
    static func item(
        _ digest: String,
        at offset: TimeInterval,
        favorite: Bool = false,
        kind: ClipboardKind = .text,
        bytes: Int = 100
    ) -> ClipboardItem {
        ClipboardItem(
            id: UUID(),
            kind: kind,
            date: clipboardNoon.addingTimeInterval(offset),
            sourceApp: "a",
            isFavorite: favorite,
            preview: digest,
            files: [],
            digest: Data(digest.utf8),
            blobs: [
                ClipboardBlob(
                    name: "blob-\(digest)",
                    role: .original,
                    type: "t",
                    bytes: bytes
                )
            ]
        )
    }

    private func names(_ index: ClipboardIndex) -> [String?] {
        index.items.map(\.preview)
    }

    @Test("Items are ordered by date, newest first")
    func ordered() {
        let index = ClipboardIndex(items: [
            Self.item("b", at: 2), Self.item("c", at: 3),
            Self.item("a", at: 1),
        ])
        #expect(names(index) == ["c", "b", "a"])
    }

    @Test("A copy again moves date, app and place, and stays favorite")
    func recopied() {
        let old = Self.item("a", at: 1, favorite: true)
        var index = ClipboardIndex(items: [Self.item("b", at: 2), old])
        let date = clipboardNoon.addingTimeInterval(9)
        index.recopy(old.id, date: date, sourceApp: "new")
        #expect(names(index) == ["a", "b"])
        #expect(index.items[0].date == date)
        #expect(index.items[0].sourceApp == "new")
        #expect(index.items[0].isFavorite)
        #expect(index.items[0].id == old.id)
    }

    @Test("Identical means the same content and the same kind")
    func identical() {
        let item = Self.item("a", at: 1)
        let index = ClipboardIndex(items: [item])
        #expect(
            index.identical(kind: .text, digest: item.digest)?.id == item.id
        )
        #expect(index.identical(kind: .image, digest: item.digest) == nil)
    }

    @Test("Expiry drops what is older, never a favorite")
    func expires() throws {
        var index = ClipboardIndex(items: [
            Self.item("edge", at: -60), Self.item("old", at: -61),
            Self.item("kept", at: -900, favorite: true),
        ])
        index.expire(now: clipboardNoon, after: 60)
        #expect(names(index) == ["edge", "kept"])
        // Un-favorited, it goes at the next cleanup.
        let kept = try #require(index.items.last)
        index.setFavorite(kept.id, false)
        index.expire(now: clipboardNoon, after: 60)
        #expect(names(index) == ["edge"])
    }

    @Test("Only the newest plain text inside the window may merge")
    func mergeable() {
        let at = clipboardNoon
        func found(
            _ item: ClipboardItem,
            window: TimeInterval = 30
        ) -> Bool {
            ClipboardIndex(items: [item, Self.item("older", at: -99)])
                .mergeable(at: at, within: window)?.id == item.id
        }
        #expect(found(Self.item("a", at: -30)))
        #expect(!found(Self.item("a", at: -31)))
        #expect(!found(Self.item("a", at: 0), window: 0))
        #expect(!found(Self.item("a", at: 1)))
        #expect(!found(Self.item("a", at: -1, favorite: true)))
        #expect(!found(Self.item("a", at: -1, kind: .image)))
    }

    @Test("A clear takes its dates, and favorites only when asked")
    func matching() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try #require(TimeZone(identifier: "UTC"))
        let now = calendar.startOfDay(for: clipboardNoon)
            .addingTimeInterval(12 * 3_600)
        let hour: TimeInterval = 3_600
        let start = now.timeIntervalSince(clipboardNoon)
        let index = ClipboardIndex(items: [
            Self.item("now", at: start),
            Self.item("morning", at: start - 11 * hour),
            Self.item("yesterday", at: start - 13 * hour),
            Self.item("before", at: start - 37 * hour),
            Self.item("star", at: start - hour / 2, favorite: true),
        ])
        func cleared(
            _ range: ClipboardClearRange,
            favorites: Bool = false
        ) -> [String?] {
            index.matching(
                range.dates(now: now, calendar: calendar),
                includingFavorites: favorites
            ).map(\.preview)
        }
        #expect(cleared(.lastHour) == ["now"])
        #expect(cleared(.lastHour, favorites: true) == ["now", "star"])
        #expect(cleared(.today) == ["now", "morning"])
        #expect(
            cleared(.todayAndYesterday) == ["now", "morning", "yesterday"]
        )
        #expect(cleared(.all).count == 4)
        let from = now.addingTimeInterval(-13 * hour)
        let to = now.addingTimeInterval(-11 * hour)
        #expect(
            cleared(.custom(from: from, to: to))
                == ["now", "morning", "yesterday"]
        )
        #expect(
            cleared(.custom(from: to, to: from))
                == ["now", "morning", "yesterday"]
        )
    }
}
