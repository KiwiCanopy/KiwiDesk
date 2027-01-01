import Foundation
import Testing

@testable import KiwiDeskCore

/// Clearing and turning off on a full disk, through the recorder.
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

    /// macOS does not call that failure a full disk.
    @Test("A folder that lost its Time Machine mark does not stop it")
    func offUnmarked() async throws {
        try await begin()
        bench.desk.disk.refuseMark()
        #expect(throws: ClipboardSettingsFailure.notWritten) {
            try recorder.turnOff()
        }
        #expect(recorder.isOn)
        #expect(bench.desk.vault.hasHistory)
        bench.desk.disk.fill()
        #expect(try await recorder.turnOff().value)
        #expect(!recorder.isOn)
        #expect(!bench.desk.vault.hasHistory)
        #expect(bench.file.read() == .absent)
    }

    /// The mark fails on, now with room for the write that explains it.
    @Test("No failure stops an off whose settings file is gone")
    func offUnmarkedWithRoom() async throws {
        try await begin()
        let file = bench.file
        bench.desk.disk.refuseMark()
        bench.desk.disk.fill { file.read() == .absent }
        #expect(try await recorder.turnOff().value)
        #expect(!recorder.isOn)
        #expect(!bench.desk.vault.hasHistory)
    }

    @Test("Off is stored in the room its own file made")
    func offStoredAtOnce() async throws {
        try await begin()
        let file = bench.file
        bench.desk.disk.fill { file.read() == .absent }
        let delete = try recorder.turnOff()
        // Before the delete runs: it starts on this actor's next turn.
        guard case .loaded(let found) = file.read() else {
            Issue.record("nothing stored")
            return
        }
        #expect(!found.isEnabled)
        #expect(await delete.value)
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

    /// Losing it would leave a history that reads as unreadable.
    @Test("A second try keeps an off that is stored")
    func storedOffStays() async throws {
        try await begin()
        bench.desk.keys.failDeletes(errSecInteractionNotAllowed)
        #expect(try await !recorder.turnOff().value)
        let off = bench.file.read()
        bench.desk.disk.fill()
        #expect(try await !recorder.turnOff().value)
        #expect(bench.file.read() == off)
        let next = bench.relaunched()
        next.adoptStored()
        #expect(next.owesDelete)
    }

    @Test("A cleanup that left something shows what is left")
    func sweepShows() async throws {
        try await begin()
        let star = try #require(try await bench.items().first)
        #expect(await recorder.setFavorite(star.id, true))
        bench.now += 60
        bench.copy("other")
        await bench.tick()
        await recorder.lastSweep?.value
        bench.desk.disk.fill()
        bench.now += 8 * 86_400
        let changes = bench.changes
        for _ in 0...ClipboardRecorder.sweepTicks { await bench.tick() }
        await recorder.lastSweep?.value
        #expect(try await bench.items().map(\.id) == [star.id])
        #expect(bench.changes > changes)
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
