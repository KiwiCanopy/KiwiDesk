import Foundation
import Testing

@testable import KiwiDeskCore

/// The search over kept items, and what it leaves in memory (#4167).
@Suite("Clipboard search (#4167)")
struct ClipboardSearchTests {
    private let desk = ClipboardDesk()
    private let long = String(repeating: "word ", count: 200)

    private func filled(_ copies: ClipboardCopy...) async throws
        -> ClipboardStore
    {
        let store = try await desk.opened()
        var settings = ClipboardSettings()
        settings.isEnabled = true
        for copy in copies { _ = await store.record(copy, settings: settings) }
        return store
    }

    private func found(
        _ query: String,
        _ search: ClipboardSearch,
        _ store: ClipboardStore,
        names: [String: String] = [:],
        session: Int = 1
    ) async throws -> [ClipboardMatch] {
        try await search.matches(
            query,
            in: try await store.items,
            appNames: names,
            store: store,
            session: session
        )
    }

    @Test("A match past the preview comes with the text around it")
    func deep() async throws {
        let store = try await filled(clipboardText(long + "a kíwi\n\nhere"))
        let match = try #require(
            try await found("KIWI", ClipboardSearch(), store).first
        )
        #expect(match.place == .text)
        #expect(String(match.text[match.range]) == "kíwi")
        #expect(match.text.hasPrefix("…"))
        #expect(match.text.hasSuffix("a kíwi here"))
    }

    /// A mark alone after a line break joins the space made of it, so
    /// counting characters ran past the end.
    @Test(
        "A match that joins what is ahead of it is still in the line",
        arguments: ["\u{93E}", "\u{1F3FD}", "\u{301}"]
    )
    func joined(_ mark: String) throws {
        for text in ["k\n" + mark, "k\n" + mark + " tail"] {
            let match = try #require(text.range(of: mark, options: .literal))
            let line = ClipboardSearch.excerpt(of: text, around: match)
            #expect(
                line.text[line.range].unicodeScalars.contains(
                    mark.unicodeScalars.first!
                )
            )
        }
    }

    /// A long search shows rows before it ends, and none may move:
    /// ⌘1 names the first.
    @Test("Parts are the start of the answer, favorites first")
    func parts() async throws {
        let store = try await filled(
            clipboardText(long + "kiwi one", at: 1),
            clipboardText("nothing", at: 2),
            clipboardText(long + "kiwi three", at: 3),
            clipboardText("kiwi four", at: 4)
        )
        let oldest = try #require(try await store.items.last)
        _ = try await store.setFavorite(oldest.id, true)
        let parts = Parts()
        let answer = try await ClipboardSearch(partsAfter: .zero).matches(
            "kiwi",
            in: try await store.items,
            appNames: [:],
            store: store,
            session: 1,
            onPart: { await parts.add($0) }
        )
        #expect(
            answer.map { $0.text.split(separator: " ").last }
                == ["one", "four", "three"]
        )
        let seen = await parts.all
        #expect(seen.map(\.count) == [1, 2, 3])
        #expect(seen.allSatisfy { $0 == Array(answer.prefix($0.count)) })
        // A quick one answers once.
        let quiet = Parts()
        _ = try await ClipboardSearch(partsAfter: .seconds(60)).matches(
            "kiwi",
            in: try await store.items,
            appNames: [:],
            store: store,
            session: 1,
            onPart: { await quiet.add($0) }
        )
        #expect(await quiet.all.isEmpty)
    }

    private actor Parts {
        var all: [[ClipboardMatch]] = []
        func add(_ part: [ClipboardMatch]) { all.append(part) }
    }

    @Test("A blank query finds nothing and opens nothing")
    func blank() async throws {
        let store = try await filled(clipboardText(long))
        let search = ClipboardSearch()
        #expect(try await found(" ", search, store).isEmpty)
        #expect(await search.heldBytes == 0)
    }

    @Test("Items are found by app name, in the list's order")
    func byApp() async throws {
        let store = try await filled(
            clipboardText("plum", at: 1, from: "com.example.a"),
            clipboardText("lime", at: 2, from: "com.example.b"),
            clipboardText("safari park", at: 3, from: nil)
        )
        let matches = try await found(
            "safari",
            ClipboardSearch(),
            store,
            names: ["com.example.a": "Safari"]
        )
        #expect(matches.map(\.place) == [.text, .app])
        #expect(matches.map(\.text) == ["safari park", "Safari"])
    }

    @Test("A file is found by the name that matched")
    func byFile() async throws {
        let store = try await filled(
            ClipboardCopy(
                .files([
                    URL(fileURLWithPath: "/nowhere/kiwi/a.txt"),
                    URL(fileURLWithPath: "/nowhere/b-kiwi.txt"),
                ]),
                date: clipboardNoon,
                sourceApp: nil
            )
        )
        let match = try #require(
            try await found("kiwi", ClipboardSearch(), store).first
        )
        #expect(match.place == .file(1))
        #expect(match.text == "b-kiwi.txt")
    }

    @Test("Text over the budget is still found, and not kept")
    func overBudget() async throws {
        let store = try await filled(
            clipboardText(long + "kiwi one", at: 1),
            clipboardText(long + "kiwi two", at: 2)
        )
        let search = ClipboardSearch(budget: 1_100)
        for _ in 0..<2 {
            #expect(try await found("kiwi", search, store).count == 2)
            #expect(await search.heldBytes == 1_008)
        }
        await search.drop(through: 1)
        #expect(await search.heldBytes == 0)
        // One asked for before the drop still answers, and keeps none.
        #expect(try await found("kiwi", search, store).count == 2)
        #expect(await search.heldBytes == 0)
        _ = try await found("kiwi", search, store, session: 2)
        #expect(await search.heldBytes == 1_008)
    }

    @Test("A deleted item's text is let go at the next search")
    func deleted() async throws {
        let store = try await filled(clipboardText(long))
        let search = ClipboardSearch()
        _ = try await found("kiwi", search, store)
        #expect(await search.heldBytes == 1_000)
        try await store.delete(try await store.items[0].id)
        _ = try await found("kiwi", search, store)
        #expect(await search.heldBytes == 0)
    }

    @Test("The store hands texts over in parts, one at least")
    func batches() async throws {
        let store = try await filled(
            clipboardText("aaaa", at: 1),
            clipboardText("bbbb", at: 2),
            clipboardText("cccc", at: 3)
        )
        let ids = try await store.items.map(\.id)[...]
        #expect(try await store.texts(of: ids, upTo: 0) == ["cccc"])
        #expect(try await store.texts(of: ids, upTo: 5) == ["cccc", "bbbb"])
        #expect(try await store.texts(of: ids, upTo: 99).count == 3)
    }

    @Test("A cancelled search, or a closed store, answers nothing")
    func refuses() async throws {
        let store = try await filled(clipboardText(long))
        let items = try await store.items
        let search = ClipboardSearch()
        let late = Task {
            withUnsafeCurrentTask { $0?.cancel() }
            return try await search.matches(
                "word",
                in: items,
                appNames: [:],
                store: store,
                session: 1
            )
        }
        await #expect(throws: CancellationError.self) { try await late.value }
        let closed = desk.store()
        await #expect(throws: ClipboardStore.NotOpen.self) {
            try await search.matches(
                "kiwi",
                in: items,
                appNames: [:],
                store: closed,
                session: 1
            )
        }
    }
}
