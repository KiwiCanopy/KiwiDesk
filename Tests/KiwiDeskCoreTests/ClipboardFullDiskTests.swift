import Foundation
import Testing

@testable import KiwiDeskCore

/// Deleting while no file can be written, when the history may be
/// what fills the disk (#4355).
@Suite("Clipboard store on a full disk (#4355)")
struct ClipboardFullDiskTests {
    private let desk = ClipboardDesk()
    private let settings = ClipboardSettings()
    private let all = Date.distantPast...Date.distantFuture
    private typealias Incomplete = ClipboardStore.Incomplete

    /// Oldest first, a minute apart.
    private func seeded(_ texts: String...) async throws -> ClipboardStore {
        let store = try await desk.opened()
        for (place, text) in texts.enumerated() {
            let copy = clipboardText(text, at: Double(place) * 60)
            #expect(
                await store.record(copy, settings: settings) == .recorded
            )
        }
        return store
    }

    private func previews(_ store: ClipboardStore) async throws -> [String?] {
        try await store.items.map(\.preview)
    }

    /// What the next launch would show, read from a copy: an open
    /// writes.
    private func reopened() async throws -> [ClipboardItem] {
        let copy = ClipboardDesk()
        try FileManager.default.copyItem(at: desk.machine, to: copy.machine)
        copy.keys.set(desk.keys.stored)
        return try await copy.opened().items
    }

    @Test("Clearing everything works while no file can be written")
    func clearAll() async throws {
        let store = try await seeded("a", "b", "held")
        try await store.delete(try await store.items[0].id)
        desk.disk.fill()
        #expect(try await store.clear(all, includingFavorites: true))
        #expect(try await store.items.isEmpty)
        #expect(try desk.vault.blobNames().isEmpty)
        #expect(try desk.vault.readIndex() == nil)
        // Still full, the next launch finds an empty history.
        #expect(try await desk.opened().items.isEmpty)
        desk.disk.free()
        #expect(
            await store.record(clipboardText("new"), settings: settings)
                == .recorded
        )
        #expect(try await reopened().map(\.preview) == ["new"])
    }

    @Test("A favorite stays where the files that go make room")
    func favoriteKept() async throws {
        let store = try await seeded("star", "b")
        try await store.setFavorite(try await store.items[1].id, true)
        let vault = desk.vault
        desk.disk.fill { (try? vault.blobNames().count) == 1 }
        #expect(try await store.clear(all, includingFavorites: false))
        #expect(try await previews(store) == ["star"])
        #expect(try await store.items == reopened())
        #expect(try desk.vault.blobNames().count == 1)
    }

    /// The old list still holds the previews of what was deleted.
    @Test("A list that cannot be written is owed, and said each time")
    func owed() async throws {
        let store = try await seeded("star", "b")
        try await store.setFavorite(try await store.items[1].id, true)
        let old = try desk.vault.readIndex()
        desk.disk.fill()
        await #expect(throws: Incomplete(changed: true)) {
            try await store.clear(all, includingFavorites: false)
        }
        #expect(try await previews(store) == ["star"])
        #expect(try await store.items == reopened())
        await #expect(throws: Incomplete(changed: false)) {
            try await store.clear(all, includingFavorites: false)
        }
        #expect(try desk.vault.readIndex() == old)
        desk.disk.free()
        // A cleanup that drops nothing pays it too.
        #expect(
            try await !store.cleanUp(now: clipboardNoon, settings: settings)
        )
        #expect(try desk.vault.readIndex() != old)
        #expect(try await store.items == reopened())
    }

    /// Copied files live in the list alone, so a reopen shows them.
    @Test("What a failed clear leaves is what a reopen shows")
    func shownAsStored() async throws {
        let store = try await seeded("star", "b")
        try await store.setFavorite(try await store.items[1].id, true)
        let url = URL(fileURLWithPath: "/clip/report.pdf")
        _ = await store.record(
            ClipboardCopy(
                .files([url]),
                date: clipboardNoon.addingTimeInterval(300),
                sourceApp: nil
            ),
            settings: settings
        )
        desk.disk.fill()
        await #expect(throws: Incomplete(changed: true)) {
            try await store.clear(all, includingFavorites: false)
        }
        #expect(try await store.items.map(\.kind) == [.files, .text])
        #expect(try await store.items == reopened())
        desk.disk.free()
        #expect(try await store.clear(all, includingFavorites: false))
        #expect(try await previews(store) == ["star"])
    }

    @Test("A file that stays is said, and goes with the next try")
    func fileStays() async throws {
        let store = try await seeded("a")
        desk.disk.fill()
        let blobs = desk.vault.history.appendingPathComponent("blobs").path
        func allow(_ mode: Int) throws {
            try FileManager.default.setAttributes(
                [.posixPermissions: mode],
                ofItemAtPath: blobs
            )
        }
        try allow(0o500)
        await #expect(throws: Incomplete(changed: true)) {
            try await store.clear(all, includingFavorites: true)
        }
        #expect(try desk.vault.blobNames().count == 1)
        try allow(0o700)
        #expect(try await !store.clear(all, includingFavorites: true))
        #expect(try desk.vault.blobNames().isEmpty)
    }

    @Test("A cleanup makes room and leaves the undo its file")
    func cleanupKeepsTheUndo() async throws {
        let store = try await seeded("old", "held")
        try await store.delete(try await store.items[0].id)
        desk.disk.fill()
        let later = clipboardNoon.addingTimeInterval(8 * 86_400)
        #expect(try await store.cleanUp(now: later, settings: settings))
        #expect(try await store.items.isEmpty)
        desk.disk.free()
        let id = try #require(try await store.undoDelete())
        #expect(try await store.text(of: id) == "held")
    }

    @Test("Any other failed write deletes no file")
    func otherFailure() async throws {
        let store = try await seeded("a")
        let before = desk.files()
        desk.disk.fill(with: CocoaError(.fileWriteNoPermission))
        await #expect(throws: CocoaError.self) {
            try await store.clear(all, includingFavorites: true)
        }
        #expect(desk.files() == before)
        #expect(try await previews(store) == ["a"])
    }

    @Test("A full disk is told from any other failure")
    func reason() {
        func wrapped(_ code: Int32) -> NSError {
            NSError(
                domain: NSCocoaErrorDomain,
                code: NSFileWriteUnknownError,
                userInfo: [
                    NSUnderlyingErrorKey: NSError(
                        domain: NSPOSIXErrorDomain,
                        code: Int(code)
                    )
                ]
            )
        }
        #expect(OutOfSpace.caused(CocoaError(.fileWriteOutOfSpace)))
        #expect(OutOfSpace.caused(POSIXError(.ENOSPC)))
        #expect(OutOfSpace.caused(wrapped(EDQUOT)))
        #expect(!OutOfSpace.caused(wrapped(EACCES)))
        #expect(!OutOfSpace.caused(CocoaError(.fileWriteNoPermission)))
    }
}

/// The same through the recorder, and turning off.
@Suite("Clipboard switch on a full disk (#4355)")
@MainActor
struct ClipboardFullDiskSwitchTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    /// On, with one copy and a limit of the user's own.
    private func begin() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await pollUntil { recorder.status == .recording })
        try recorder.change(.historyLimit(5_000))
        bench.copy("kiwi")
        await bench.tick()
        #expect(try await bench.items().count == 1)
    }

    @Test("Off deletes the history while no file can be written")
    func off() async throws {
        try await begin()
        bench.desk.disk.fill()
        #expect(try await recorder.turnOff().value)
        #expect(!recorder.isOn)
        #expect(!bench.desk.vault.hasHistory)
        #expect(bench.desk.keys.stored == nil)
        #expect(bench.file.read() == .absent)
        #expect(!recorder.owesDelete)
        let next = bench.relaunched()
        next.launch()
        #expect(!next.isOn)
        #expect(next.status == .off)
    }

    @Test("Off is stored once the history made room")
    func offStored() async throws {
        try await begin()
        let vault = bench.desk.vault
        bench.desk.disk.fill { !vault.hasHistory }
        #expect(try await recorder.turnOff().value)
        var want = bench.settings
        want.historyLimit = 5_000
        want.isEnabled = false
        #expect(bench.file.read() == .loaded(want))
    }

    /// A missing file beside a history reads as damage otherwise.
    @Test("A delete owed beside an off not stored is finished")
    func offOwed() async throws {
        try await begin()
        bench.desk.disk.fill()
        bench.desk.keys.failDeletes(errSecInteractionNotAllowed)
        #expect(try await !recorder.turnOff().value)
        #expect(bench.file.read() == .absent)
        #expect(recorder.owesDelete)
        #expect(throws: ClipboardSettingsFailure.deleteOwed) {
            try recorder.turnOn()
        }
        bench.desk.keys.failDeletes(nil)
        bench.desk.disk.free()
        await recorder.resume()
        #expect(!recorder.isOn)
        #expect(!bench.desk.vault.hasHistory)
        #expect(
            await pollUntil {
                if case .loaded(let found) = bench.file.read() {
                    return !found.isEnabled
                }
                return false
            }
        )
    }

    @Test("A clear that left something fails, and shows what is left")
    func clearFails() async throws {
        try await begin()
        let star = try #require(try await bench.items().first)
        #expect(await recorder.setFavorite(star.id, true))
        bench.now += 60
        bench.copy("other")
        await bench.tick()
        await recorder.lastSweep?.value
        bench.desk.disk.fill()
        let all = ClipboardClearScope(
            dates: .distantPast ... .distantFuture
        )
        let changes = bench.changes
        #expect(await !recorder.clear(all, includingFavorites: false))
        #expect(recorder.lastClear == .failed)
        #expect(bench.changes > changes)
        #expect(try await bench.items().map(\.id) == [star.id])
        bench.desk.disk.free()
        #expect(await recorder.clear(all, includingFavorites: false))
        #expect(recorder.lastClear == .done)
    }
}
