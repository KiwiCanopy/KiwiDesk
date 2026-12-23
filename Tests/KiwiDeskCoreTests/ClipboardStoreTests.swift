import Foundation
import Testing

@testable import KiwiDeskCore

/// Recording and changing, over real files and a fake key (#4167).
@Suite("Clipboard store (#4167)")
struct ClipboardStoreTests {
    private let desk = ClipboardDesk()
    private let settings = ClipboardSettings()

    private func texts(_ store: ClipboardStore) async throws -> [String?] {
        var out: [String?] = []
        for item in try await store.items {
            out.append(try await store.text(of: item.id))
        }
        return out
    }

    @Test("A text comes back whole, and after a reopen")
    func roundTrip() async throws {
        let store = try await desk.opened()
        let text = "first line\nand the rest"
        #expect(
            await store.record(clipboardText(text), settings: settings)
                == .recorded
        )
        let again = try await desk.opened()
        #expect(try await again.items == store.items)
        let item = try #require(try await again.items.first)
        #expect(item.preview == "first line")
        #expect(item.sourceApp == "com.example.editor")
        #expect(try await again.text(of: item.id) == text)
    }

    @Test("An image keeps its bytes and its preview; files, locations")
    func otherKinds() async throws {
        let store = try await desk.opened()
        let gif = Data("GIF89a bytes".utf8)
        let small = Data("small".utf8)
        _ = await store.record(
            ClipboardCopy(
                .image(gif, type: "com.compuserve.gif", preview: small),
                date: clipboardNoon,
                sourceApp: nil
            ),
            settings: settings
        )
        let url = URL(fileURLWithPath: "/clip/report.pdf")
        _ = await store.record(
            ClipboardCopy(.files([url]), date: clipboardNoon, sourceApp: nil),
            settings: settings
        )
        let items = try await store.items
        #expect(items.map(\.kind) == [.files, .image])
        #expect(items[0].files == [url])
        #expect(try await store.data(of: items[0].id) == nil)
        #expect(try await store.data(of: items[1].id) == gif)
        #expect(try await store.data(of: items[1].id, .preview) == small)
        #expect(try await store.text(of: items[1].id) == nil)
        #expect(try desk.vault.blobNames().count == 2)
    }

    @Test("No content, app or readable date is on disk in the clear")
    func sealedOnDisk() async throws {
        let store = try await desk.opened()
        _ = await store.record(
            clipboardText("topsecret", from: "com.example.bank"),
            settings: settings
        )
        let files = FileManager.default
        let sealed = desk.files().filter { !$0.value.isEmpty }
        #expect(sealed.count == 2)
        for (path, data) in sealed {
            let url = desk.machine.appendingPathComponent(path)
            #expect(data.range(of: Data("topsecret".utf8)) == nil)
            #expect(data.range(of: Data("com.example".utf8)) == nil)
            let facts = try files.attributesOfItem(atPath: url.path)
            #expect(facts[.posixPermissions] as? Int == 0o600)
            #expect(
                facts[.modificationDate] as? Date == ClipboardVault.fileDate
            )
            #expect(facts[.creationDate] as? Date == ClipboardVault.fileDate)
        }
        for name in ["history", "history/blobs"] {
            let facts = try files.attributesOfItem(
                atPath: desk.vault.directory
                    .appendingPathComponent(name).path
            )
            #expect(
                facts[.modificationDate] as? Date == ClipboardVault.fileDate
            )
        }
        let folder = try files.attributesOfItem(
            atPath: desk.vault.directory.path
        )
        #expect(folder[.posixPermissions] as? Int == 0o700)
        let excluded = try desk.vault.directory.resourceValues(
            forKeys: [.isExcludedFromBackupKey]
        )
        #expect(excluded.isExcludedFromBackup == true)
    }

    @Test("An identical copy is kept once, its file never rewritten")
    func identical() async throws {
        let store = try await desk.opened()
        _ = await store.record(clipboardText("a"), settings: settings)
        let first = try #require(try await store.items.first)
        try await store.setFavorite(first.id, true)
        _ = await store.record(clipboardText("b", at: 100), settings: settings)
        let blobs = try desk.vault.blobNames()
        _ = await store.record(
            clipboardText("a", at: 200, from: "other"),
            settings: settings
        )
        let items = try await store.items
        #expect(items.map(\.preview) == ["a", "b"])
        #expect(items[0].id == first.id)
        #expect(items[0].isFavorite)
        #expect(items[0].sourceApp == "other")
        #expect(items[0].date == clipboardNoon.addingTimeInterval(200))
        #expect(try desk.vault.blobNames() == blobs)
    }

    @Test("A copy replaces an identical item whose file is damaged")
    func damagedTwin() async throws {
        let store = try await desk.opened()
        _ = await store.record(clipboardText("a"), settings: settings)
        let old = try #require(try await store.items.first)
        try await store.setFavorite(old.id, true)
        try desk.vault.writeBlob(Data("bad".utf8), name: old.blobs[0].name)
        _ = await store.record(clipboardText("a", at: 99), settings: settings)
        let items = try await store.items
        #expect(items.count == 1)
        #expect(items[0].isFavorite)
        #expect(try await store.text(of: items[0].id) == "a")
        #expect(try desk.vault.blobNames().count == 1)
    }

    @Test("A copy that extends or trims the newest replaces it")
    func merges() async throws {
        let store = try await desk.opened()
        for (text, at) in [("hello", 0.0), ("hello world", 20), ("world", 40)]
        {
            _ = await store.record(
                clipboardText(text, at: at),
                settings: settings
            )
        }
        #expect(try await texts(store) == ["world"])
        #expect(try desk.vault.blobNames().count == 1)
        // Past the window, unrelated, and with merging off.
        var off = settings
        off.mergeWithin = 0
        _ = await store.record(
            clipboardText("world!", at: 71),
            settings: settings
        )
        _ = await store.record(clipboardText("x", at: 72), settings: settings)
        _ = await store.record(clipboardText("xy", at: 73), settings: off)
        #expect(try await texts(store) == ["xy", "x", "world!", "world"])
    }

    @Test("A merge onto an older identical item leaves one of each")
    func mergeOntoTwin() async throws {
        let store = try await desk.opened()
        _ = await store.record(clipboardText("hello"), settings: settings)
        _ = await store.record(
            clipboardText("other", at: 100),
            settings: settings
        )
        _ = await store.record(
            clipboardText("hel", at: 200),
            settings: settings
        )
        _ = await store.record(
            clipboardText("hello", at: 210),
            settings: settings
        )
        #expect(try await texts(store) == ["hello", "other"])
    }

    @Test("A refused copy writes nothing and evicts nothing")
    func refused() async throws {
        let store = try await desk.opened()
        var small = settings
        small.historyLimit = 1
        let big = String(repeating: "x", count: 700_000)
        _ = await store.record(clipboardText(big), settings: small)
        let item = try #require(try await store.items.first)
        try await store.setFavorite(item.id, true)
        let blobs = try desk.vault.blobNames()
        #expect(
            await store.record(
                clipboardText("y" + big + "z", at: 100),
                settings: small
            ) == .refused(.favoritesFillLimit)
        )
        #expect(
            await store.record(
                clipboardText(big + big, at: 100),
                settings: small
            ) == .refused(.largerThanLimit)
        )
        #expect(try await store.items.map(\.id) == [item.id])
        #expect(try desk.vault.blobNames() == blobs)
        // Without the favorite the oldest makes room, file and all.
        try await store.setFavorite(item.id, false)
        #expect(
            await store.record(
                clipboardText("y" + big + "z", at: 100),
                settings: small
            ) == .recorded
        )
        #expect(try await store.items.count == 1)
        #expect(try desk.vault.blobNames().isDisjoint(with: blobs))
    }

    @Test("A copy again is refused, not lost, where favorites fill it")
    func recopyRefused() async throws {
        let store = try await desk.opened()
        let big = String(repeating: "x", count: 1_200_000)
        _ = await store.record(clipboardText(big), settings: settings)
        let star = try #require(try await store.items.first)
        try await store.setFavorite(star.id, true)
        _ = await store.record(clipboardText("a", at: 99), settings: settings)
        let before = try await store.items
        var small = settings
        small.historyLimit = 1
        #expect(
            await store.record(clipboardText("a", at: 200), settings: small)
                == .refused(.favoritesFillLimit)
        )
        #expect(try await store.items == before)
        // The favorite itself is only dated again.
        #expect(
            await store.record(clipboardText(big, at: 300), settings: small)
                == .recorded
        )
        #expect(try await store.items.map(\.id) == [star.id])
    }

    @Test("A write that fails leaves the list as it was")
    func failedWrite() async throws {
        let store = try await desk.opened()
        _ = await store.record(clipboardText("a"), settings: settings)
        let before = try await store.items
        // A folder where the index goes refuses the atomic write.
        try FileManager.default.removeItem(at: desk.indexURL)
        try FileManager.default.createDirectory(
            at: desk.indexURL.appendingPathComponent("full"),
            withIntermediateDirectories: true
        )
        #expect(
            await store.record(clipboardText("b", at: 99), settings: settings)
                == .failed
        )
        #expect(try await store.items == before)
        #expect(try desk.vault.blobNames() == Set(before[0].blobs.map(\.name)))
        await #expect(throws: (any Error).self) {
            try await store.delete(before[0].id)
        }
        #expect(try await store.text(of: before[0].id) == "a")
    }

    @Test("Cleanup, delete and clear take the files with the items")
    func removals() async throws {
        let store = try await desk.opened()
        let day: TimeInterval = 86_400
        for (name, at) in [("a", -8 * day), ("b", -60), ("c", -50), ("d", 0)] {
            _ = await store.record(
                clipboardText(name, at: at),
                settings: settings
            )
        }
        try await store.cleanUp(now: clipboardNoon, settings: settings)
        #expect(try await texts(store) == ["d", "c", "b"])
        try await store.delete(try await store.items[1].id)
        #expect(try await texts(store) == ["d", "b"])
        let range = ClipboardClearRange.all.dates(
            now: clipboardNoon,
            calendar: .current
        )
        try await store.setFavorite(try await store.items[0].id, true)
        let tally = try await store.tally(range, includingFavorites: false)
        #expect(tally.count == 1)
        #expect(tally.bytes == 1 + ClipboardSeal.overhead)
        try await store.clear(range, includingFavorites: false)
        #expect(try await texts(store) == ["d"])
        #expect(try desk.vault.blobNames().count == 1)
        try await store.clear(range, includingFavorites: true)
        #expect(try desk.vault.blobNames().isEmpty)
    }
}
