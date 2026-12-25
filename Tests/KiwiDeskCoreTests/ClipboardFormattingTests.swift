import AppKit
import Testing

@testable import KiwiDeskCore

private let rtf = ClipboardFormatting(
    type: "public.rtf",
    data: Data("{\\rtf1 kiwi}".utf8)
)
/// Not UTF-8, so a decode on the way would show.
private let html = ClipboardFormatting(
    type: "public.html",
    data: Data("<b>kiwi</b>".utf8) + Data([0xFF, 0xFE, 0x00])
)

/// What a capture takes and a pick puts back of a text's
/// formatting, over a pasteboard of the test's own (#4167).
@Suite("Clipboard formatting on the pasteboard (#4167)")
struct ClipboardFormattingPasteboardTests {
    private let subject = ClipboardPasteboard(
        name: NSPasteboard.Name("kiwi-test-\(UUID().uuidString)")
    )
    private var board: NSPasteboard { NSPasteboard(name: subject.name) }
    private let types = ClipboardCopy.formattingTypes.map {
        NSPasteboard.PasteboardType($0)
    }

    private func put(_ items: [[ClipboardFormatting]], text: String = "kiwi") {
        board.clearContents()
        board.writeObjects(
            items.map { parts in
                let item = NSPasteboardItem()
                item.setString(text, forType: .string)
                for part in parts {
                    item.setData(part.data, forType: .init(part.type))
                }
                return item
            }
        )
    }

    /// The text read and its formatting, nil where none was taken.
    private func read(limit: Int? = nil) -> (String, [ClipboardFormatting])? {
        let reading = subject.read(
            at: subject.changeCount,
            limit: limit,
            takingRemote: true
        )
        guard case .copy(.text(let text, let formatting), _) = reading
        else { return nil }
        return (text, formatting)
    }

    @Test("A text keeps its RTF and its HTML, byte for byte")
    func kept() throws {
        // Offered the other way round, and beside a type not kept.
        let other = ClipboardFormatting(
            type: "com.example.private",
            data: Data([1])
        )
        put([[other, html, rtf]])
        let (text, formatting) = try #require(read())
        #expect(text == "kiwi")
        #expect(formatting == [rtf, html])
    }

    @Test("Formatting without a text is no copy to keep")
    func noText() {
        board.clearContents()
        let item = NSPasteboardItem()
        item.setData(html.data, forType: .init(html.type))
        board.writeObjects([item])
        #expect(read() == nil)
    }

    @Test("Formatting that is not handed over leaves the text")
    func undelivered() throws {
        let owner = FormattingOwner()
        board.declareTypes([.string] + types, owner: owner)
        board.setString("kiwi", forType: .string)
        let (text, formatting) = try #require(read())
        #expect(text == "kiwi")
        #expect(formatting.isEmpty)
        #expect(owner.asked == types)
        // Handed over empty.
        put([[ClipboardFormatting(type: html.type, data: Data()), rtf]])
        #expect(try #require(read()).1 == [rtf])
    }

    @Test("A mark that arrives with the formatting skips the copy")
    func lateMark() {
        let owner = FormattingOwner(
            adding: .init("org.nspasteboard.ConcealedType")
        )
        board.declareTypes([.string] + types, owner: owner)
        board.setString("secret", forType: .string)
        #expect(read() == nil)
        #expect(!owner.asked.isEmpty)
    }

    @Test("A marked or too large text is not asked for its formatting")
    func notAsked() {
        let owner = FormattingOwner()
        let mark = NSPasteboard.PasteboardType(
            "org.nspasteboard.ConcealedType"
        )
        board.declareTypes([.string, mark] + types, owner: owner)
        board.setString("secret", forType: .string)
        #expect(read() == nil)
        board.declareTypes([.string] + types, owner: owner)
        board.setString("kiwi", forType: .string)
        #expect(read(limit: 3) == nil)
        #expect(owner.asked.isEmpty)
    }

    @Test("The limit counts text and formatting, and spares the text")
    func limit() throws {
        put([[rtf, html]])
        let both = 4 + rtf.data.count + html.data.count
        #expect(try #require(read(limit: both)).1 == [rtf, html])
        #expect(try #require(read(limit: both - 1)).1 == [rtf])
        #expect(try #require(read(limit: 4)).1.isEmpty)
    }

    @Test("Several texts are joined without formatting")
    func severalItems() throws {
        put([[rtf], [html]])
        let (text, formatting) = try #require(read())
        #expect(text == "kiwi\nkiwi")
        #expect(formatting.isEmpty)
    }

    @Test("A write puts the text and its formatting on one item")
    func write() throws {
        let written = subject.write(.text("kiwi", formatting: [rtf, html]))
        #expect(written == (subject.changeCount, true))
        let items = try #require(board.pasteboardItems)
        #expect(items.count == 1)
        let item = try #require(items.first)
        #expect(item.string(forType: .string) == "kiwi")
        for part in [rtf, html] {
            #expect(item.data(forType: .init(part.type)) == part.data)
        }
    }
}

/// How the store keeps formatting: it never costs the text, and a
/// text is one item however it is formatted (#4167).
@Suite("Clipboard formatting in the store (#4167)")
struct ClipboardFormattingStoreTests {
    private let desk = ClipboardDesk()
    private let settings = ClipboardSettings()

    private func copy(
        _ formatting: [ClipboardFormatting],
        _ text: String = "kiwi",
        at offset: TimeInterval = 0
    ) -> ClipboardCopy {
        clipboardText(text, at: offset).formatted(formatting)
    }

    private func bulk(_ bytes: Int) -> ClipboardFormatting {
        ClipboardFormatting(
            type: "public.html",
            data: Data(repeating: 7, count: bytes)
        )
    }

    /// The one item there is, with what it holds.
    private func only(
        _ store: ClipboardStore
    ) async throws -> (item: ClipboardItem, formatting: [ClipboardFormatting])
    {
        let items = try await store.items
        #expect(items.count == 1)
        let item = try #require(items.first)
        #expect(try await store.text(of: item.id) == "kiwi")
        #expect(
            try desk.vault.blobNames() == Set(item.blobs.map(\.name))
        )
        return (item, try await store.formatting(of: item.id))
    }

    @Test("Formatting comes back after a reopen, sealed and counted")
    func roundTrip() async throws {
        let store = try await desk.opened()
        #expect(
            await store.record(copy([rtf, html]), settings: settings)
                == .recorded
        )
        let again = try await desk.opened()
        let (item, formatting) = try await only(again)
        #expect(formatting == [rtf, html])
        guard
            case .text("kiwi", let picked)? =
                try await again.content(of: item.id)
        else {
            Issue.record("no text")
            return
        }
        #expect(picked == [rtf, html])
        let bytes = 4 + rtf.data.count + html.data.count
        #expect(item.blobBytes == bytes + 3 * ClipboardSeal.overhead)
        for data in desk.files().values {
            #expect(data.range(of: Data("<b>kiwi".utf8)) == nil)
        }
    }

    @Test(
        "Another formatting replaces the old as a set, in place",
        arguments: [false, true]
    )
    func replaced(isFavorite: Bool) async throws {
        let store = try await desk.opened()
        _ = await store.record(copy([rtf, html]), settings: settings)
        let before = try await only(store).item
        try await store.setFavorite(before.id, isFavorite)
        let new = ClipboardFormatting(type: rtf.type, data: Data([1, 2]))
        _ = await store.record(copy([new], at: 99), settings: settings)
        let (item, formatting) = try await only(store)
        #expect(formatting == [new])
        #expect(item.id == before.id)
        #expect(item.isFavorite == isFavorite)
        #expect(item.date == clipboardNoon.addingTimeInterval(99))
        // As many files, but other bytes.
        _ = await store.record(copy([rtf], at: 150), settings: settings)
        #expect(try await only(store).formatting == [rtf])
    }

    @Test("The same words without formatting, or with the same, keep it")
    func keeps() async throws {
        let store = try await desk.opened()
        _ = await store.record(copy([rtf, html]), settings: settings)
        let before = try await only(store).item
        for (formatting, at) in [([], 99.0), ([rtf, html], 200)] {
            _ = await store.record(
                copy(formatting, at: at),
                settings: settings
            )
            let (item, kept) = try await only(store)
            #expect(kept == [rtf, html])
            #expect(item.date == clipboardNoon.addingTimeInterval(at))
            // No file is rewritten.
            #expect(item.blobs == before.blobs)
        }
    }

    @Test("A text that extends a formatted one takes none of it")
    func merge() async throws {
        let store = try await desk.opened()
        _ = await store.record(copy([rtf], "kiw"), settings: settings)
        _ = await store.record(copy([], at: 5), settings: settings)
        #expect(try await only(store).formatting.isEmpty)
    }

    @Test("Formatting too large for the history leaves the text")
    func refused() async throws {
        let store = try await desk.opened()
        var small = settings
        small.historyLimit = 1
        #expect(
            await store.record(copy([bulk(1_200_000)]), settings: small)
                == .recorded
        )
        #expect(try await only(store).formatting.isEmpty)
        // The same words, formatted smaller, then too large again.
        _ = await store.record(copy([html], at: 1), settings: small)
        _ = await store.record(
            copy([bulk(1_200_000)], at: 2),
            settings: small
        )
        #expect(try await only(store).formatting == [html])
    }

    @Test("Favorites that fill the history cost the formatting alone")
    func favoritesFill() async throws {
        let store = try await desk.opened()
        var small = settings
        small.historyLimit = 1
        let big = String(repeating: "x", count: 700_000)
        _ = await store.record(clipboardText(big), settings: small)
        let star = try #require(try await store.items.first)
        try await store.setFavorite(star.id, true)
        #expect(
            await store.record(
                copy([bulk(500_000)], at: 99),
                settings: small
            ) == .recorded
        )
        let items = try await store.items
        #expect(items.map(\.id).last == star.id)
        #expect(items.count == 2)
        #expect(items[0].formattingBlobs.isEmpty)
    }

    @Test("A damaged formatting file costs itself, until copied again")
    func damaged() async throws {
        let store = try await desk.opened()
        _ = await store.record(copy([rtf, html]), settings: settings)
        let item = try await only(store).item
        try desk.vault.writeBlob(
            Data("bad".utf8),
            name: item.formattingBlobs[0].name
        )
        #expect(try await only(store).formatting == [html])
        // A plain copy strips nothing, a file that fails to read once
        // included.
        _ = await store.record(copy([], at: 99), settings: settings)
        #expect(try await only(store).item.blobs == item.blobs)
        // One with formatting replaces the set, the damaged file too.
        _ = await store.record(copy([html], at: 150), settings: settings)
        #expect(try await only(store).item.formattingBlobs.count == 1)
        _ = await store.record(copy([rtf, html], at: 200), settings: settings)
        #expect(try await only(store).formatting == [rtf, html])
    }
}

/// Promises formatting it never hands over.
private final class FormattingOwner: NSObject {
    private(set) var asked: [NSPasteboard.PasteboardType] = []
    private let marker: NSPasteboard.PasteboardType?

    init(adding marker: NSPasteboard.PasteboardType? = nil) {
        self.marker = marker
    }

    @objc func pasteboard(
        _ sender: NSPasteboard,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        asked.append(type)
        guard let marker else { return }
        sender.addTypes([marker], owner: nil)
        sender.setData(Data([1]), forType: marker)
    }
}
