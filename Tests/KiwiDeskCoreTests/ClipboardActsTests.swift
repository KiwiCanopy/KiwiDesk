import AppKit
import Testing
import os

@testable import KiwiDeskCore

/// Changes to the kept items and the one signal that tells of them
/// (#4167).
@Suite("Clipboard acts (#4167)")
@MainActor
struct ClipboardActsTests {
    private func bench(_ texts: String...) async -> ClipboardBench {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.recorder.enter()
        for text in texts {
            bench.now += 1
            bench.copy(text)
            await bench.tick()
        }
        return bench
    }

    private func signals(
        _ bench: ClipboardBench,
        _ act: () async throws -> Void
    ) async rethrows -> Int {
        let before = bench.changes
        try await act()
        return bench.changes - before
    }

    @Test("Each change signals once, and an idle tick never")
    func signal() async throws {
        let bench = await bench("kiwi")
        #expect(await signals(bench) { await bench.tick() } == 0)
        bench.copy("lime")
        #expect(await signals(bench) { await bench.tick() } == 1)
        let id = try #require(try await bench.items().first?.id)
        let acts: [() async -> Void] = [
            { _ = await bench.recorder.setFavorite(id, true) },
            { _ = await bench.recorder.delete(id) },
            { _ = await bench.recorder.undoDelete() },
        ]
        for act in acts { #expect(await signals(bench, act) == 1) }
        bench.isDenied = true
        #expect(await signals(bench) { await bench.tick() } == 1)
    }

    @Test("An act that changed nothing neither signals nor claims it")
    func noChange() async throws {
        let bench = await bench("kiwi")
        let id = try #require(try await bench.items().first?.id)
        let quiet = await signals(bench) {
            #expect(await bench.recorder.setFavorite(id, false) == false)
            #expect(await bench.recorder.setFavorite(UUID(), true) == false)
            #expect(await bench.recorder.delete(UUID()) == false)
            #expect(await bench.recorder.undoDelete() == .nothingToUndo)
        }
        #expect(quiet == 0)
    }

    /// Ticks until a cleanup is due, and waits for it.
    private func sweep(_ bench: ClipboardBench) async {
        for _ in 0...ClipboardRecorder.sweepTicks { await bench.tick() }
        await bench.recorder.lastSweep?.value
    }

    @Test("A cleanup signals only where it dropped something")
    func cleanup() async throws {
        let bench = await bench("kiwi")
        #expect(await signals(bench) { await sweep(bench) } == 0)
        bench.now += 400 * 86_400
        #expect(await signals(bench) { await sweep(bench) } == 1)
        #expect(try await bench.items().isEmpty)
    }

    @Test("Room made for copies takes back that there was none")
    func room() async throws {
        let bench = await bench("kiwi", "lime")
        let ids = try await bench.items().map(\.id)
        _ = await bench.recorder.setFavorite(ids[0], true)
        let recorder = bench.recorder
        var roomier = bench.settings
        roomier.historyLimit = 5_000
        let acts: [(cleared: Bool, () async -> Void)] = [
            (false, { _ = await recorder.setFavorite(UUID(), false) }),
            (true, { _ = await recorder.setFavorite(ids[0], false) }),
            (false, { _ = await recorder.setFavorite(ids[0], true) }),
            (false, { _ = await recorder.delete(ids[1]) }),
            (true, { _ = await recorder.delete(ids[0]) }),
            (true, { bench.apply(roomier) }),
        ]
        for (cleared, act) in acts {
            recorder.refusal = .favoritesFillLimit
            await act()
            #expect((recorder.refusal == nil) == cleared)
        }
    }

    @Test("Favorites are measured against a limit before it is set")
    func favoritesAgainstALimit() async throws {
        let bench = await bench(String(repeating: "x", count: 700_000))
        let recorder = bench.recorder
        #expect(await !recorder.favoritesFill(500_000))
        let id = try #require(try await bench.items().first?.id)
        _ = await recorder.setFavorite(id, true)
        #expect(await recorder.favoritesFill(500_000))
        #expect(await !recorder.favoritesFill(1_000_000))
        #expect(await !recorder.favoritesFill(nil))
    }

    @Test("A deleted item comes back as it was, until the side closes")
    func undo() async throws {
        let bench = await bench("kiwi", "lime")
        let before = try await bench.items()
        let vault = bench.desk.vault
        #expect(await bench.recorder.delete(before[1].id))
        #expect(await bench.recorder.delete(before[0].id))
        #expect(try await bench.items().isEmpty)
        #expect(await bench.recorder.undoDelete() == .restored(before[0].id))
        #expect(await bench.recorder.undoDelete() == .restored(before[1].id))
        #expect(await bench.recorder.undoDelete() == .nothingToUndo)
        #expect(try await bench.items() == before)
        #expect(
            try await bench.recorder.store.text(of: before[1].id) == "kiwi"
        )
        #expect(await bench.recorder.delete(before[1].id))
        #expect(try vault.blobNames().count == 2)
        bench.recorder.leave()
        await bench.recorder.closing?.value
        #expect(try vault.blobNames().count == 1)
        #expect(await bench.recorder.undoDelete() == .nothingToUndo)
        // With no side open there is no undo to keep files for.
        #expect(await bench.recorder.delete(before[0].id))
        #expect(try vault.blobNames().isEmpty)
    }

    @Test("Other changes leave a deleted item's files for the undo")
    func undoAfterMore() async throws {
        let bench = await bench("kiwi", "lime")
        let items = try await bench.items()
        #expect(await bench.recorder.delete(items[1].id))
        bench.copy("plum")
        await bench.tick()
        #expect(await bench.recorder.undoDelete() == .restored(items[1].id))
        #expect(
            try await bench.recorder.store.text(of: items[1].id) == "kiwi"
        )
    }

    @Test("Undo of what was copied again keeps one item, still a favorite")
    func undoTwin() async throws {
        let bench = await bench("kiwi")
        let old = try #require(try await bench.items().first?.id)
        _ = await bench.recorder.setFavorite(old, true)
        _ = await bench.recorder.delete(old)
        bench.copy("other")
        await bench.tick()
        bench.copy("kiwi")
        await bench.tick()
        let new = try #require(try await bench.items().first?.id)
        #expect(await bench.recorder.undoDelete() == .restored(new))
        let items = try await bench.items()
        #expect(items.count == 2)
        #expect(items.first?.isFavorite == true)
        #expect(try bench.desk.vault.blobNames().count == 2)
    }

    @Test("Undo gives a plain twin the formatting that was deleted")
    func undoFormatting() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.recorder.enter()
        bench.copy("kiwi")
        let rtf = Data("{\\rtf1 kiwi}".utf8)
        bench.board.setData(rtf, forType: .rtf)
        await bench.tick()
        let old = try #require(try await bench.items().first)
        #expect(await bench.recorder.delete(old.id))
        bench.copy("other")
        await bench.tick()
        bench.copy("kiwi")
        await bench.tick()
        let twin = try #require(try await bench.items().first)
        #expect(!twin.hasFormatting)
        #expect(await bench.recorder.undoDelete() == .restored(twin.id))
        let store = bench.recorder.store
        #expect(try await store.formatting(of: twin.id).map(\.data) == [rtf])
        // Two texts and the formatting; the old text is erased.
        #expect(try bench.desk.vault.blobNames().count == 3)
    }

    /// A crash leaves the files; the next open takes them.
    @Test("An open erases what was deleted before it")
    func crash() async throws {
        let bench = await bench("kiwi")
        let id = try #require(try await bench.items().first?.id)
        _ = await bench.recorder.delete(id)
        #expect(try bench.desk.vault.blobNames().count == 1)
        _ = try await bench.desk.opened()
        #expect(try bench.desk.vault.blobNames().isEmpty)
    }

    /// Each end of a side: its own, a stop, and the feature's.
    @Test("A side's end lets its texts and deletes go", arguments: 0..<3)
    func ends(_ way: Int) async throws {
        let bench = await bench("kiwi " + String(repeating: "x", count: 500))
        let recorder = bench.recorder
        #expect(await recorder.find("nowhere", appNames: [:]) { _ in } == [])
        #expect(await recorder.search.heldBytes == 505)
        let id = try #require(try await bench.items().first?.id)
        #expect(await recorder.delete(id))
        switch way {
        case 0: recorder.leave()
        case 1: recorder.stop()
        default: _ = try await recorder.turnOff().value
        }
        await recorder.closing?.value
        #expect(await recorder.search.heldBytes == 0)
        #expect(await recorder.store.deleted.isEmpty)
        #expect(await recorder.find("kiwi", appNames: [:]) { _ in } == nil)
        #expect(recorder.isOn == (way < 2))
    }

    @Test("A side's delete outlives the end of the one before it")
    func quickReturn() async throws {
        let bench = await bench("kiwi")
        let id = try #require(try await bench.items().first?.id)
        bench.recorder.leave()
        bench.recorder.enter()
        #expect(await bench.recorder.delete(id))
        await bench.recorder.closing?.value
        #expect(await bench.recorder.undoDelete() == .restored(id))
    }

    /// The yield lets the search start before the side closes.
    @Test("A search still running when its side closes answers nothing")
    func lateAnswer() async {
        let bench = await bench("kiwi")
        let search = Task {
            await bench.recorder.find("kiwi", appNames: [:]) { _ in }
        }
        await Task.yield()
        bench.recorder.leave()
        #expect(await search.value == nil)
    }

    @Test("A side that closes during a search gets no more of it")
    func lateParts() async {
        let bench = await bench("kiwi 1", "kiwi 2", "kiwi 3")
        bench.recorder.search = ClipboardSearch(partsAfter: .zero)
        let parts = OSAllocatedUnfairLock(initialState: 0)
        let recorder = bench.recorder
        let answer = await recorder.find("kiwi", appNames: [:]) { _ in
            parts.withLock { $0 += 1 }
            await recorder.leave()
        }
        #expect(parts.withLock { $0 } == 1)
        #expect(answer == nil)
    }

    @Test("Trying again keeps the open side, however it goes")
    func retry() async throws {
        let bench = await bench("kiwi")
        let stored = try? Data(contentsOf: bench.file.url)
        try Data("{".utf8).write(to: bench.file.url)
        await bench.recorder.resume()
        #expect(bench.recorder.status == .unavailable(.settings))
        try stored?.write(to: bench.file.url)
        await bench.recorder.start(bench.settings)
        #expect(
            await bench.recorder.find("kiwi", appNames: [:]) { _ in }?.count
                == 1
        )
    }

    @Test("Past the limit is what the next cleanup would take")
    func pastLimit() async throws {
        let bench = await bench("kiwi")
        let item = try #require(try await bench.items().first)
        #expect(!bench.recorder.isPastLimit(item))
        bench.now += 400 * 86_400
        #expect(bench.recorder.isPastLimit(item))
    }
}
