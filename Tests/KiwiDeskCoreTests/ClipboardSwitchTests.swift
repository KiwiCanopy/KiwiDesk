import Foundation
import Testing

@testable import KiwiDeskCore

/// Turning the history on and off, and changing its settings (#4167).
@Suite("Clipboard switch (#4167)")
@MainActor
struct ClipboardSwitchTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    /// What the file holds, nil where it does not read as settings.
    private var onFile: ClipboardSettings? {
        guard case .loaded(let found) = bench.file.read() else { return nil }
        return found
    }

    /// Waits for a history that opens or is deleted by a task.
    private func opened() async -> Bool {
        await pollUntil { recorder.status == .recording }
    }

    @Test("On is stored, then recorded from the next copy on")
    func turnOn() async throws {
        recorder.launch()
        #expect(bench.desk.files().isEmpty)
        bench.copy("before")
        try recorder.turnOn()
        #expect(onFile == bench.settings)
        #expect(await opened())
        await bench.tick()
        #expect(try await bench.items().isEmpty)
        bench.copy("kiwi")
        await bench.tick()
        #expect(try await bench.items().map(\.preview) == ["kiwi"])
    }

    @Test("A file that cannot be written turns nothing on")
    func notWritten() throws {
        recorder.launch()
        // A file where the machine folder goes.
        try Data().write(to: bench.desk.machine)
        #expect(throws: ClipboardSettingsFailure.notWritten) {
            try recorder.turnOn()
        }
        #expect(!recorder.isOn)
        #expect(recorder.status == .off)
        #expect(bench.desk.keys.reads == 0)
    }

    @Test("A locked key is a state, not a failure to turn on")
    func lockedKey() async throws {
        bench.desk.keys.failReads(errSecInteractionNotAllowed)
        recorder.launch()
        try recorder.turnOn()
        #expect(
            await pollUntil {
                recorder.status
                    == .unavailable(.store(.key(errSecInteractionNotAllowed)))
            }
        )
        #expect(recorder.isOn)
        #expect(onFile?.isEnabled == true)
    }

    @Test("Outside window management it is on, and opens nothing")
    func notLive() async throws {
        try recorder.turnOn()
        #expect(recorder.isOn)
        #expect(recorder.status == .off)
        #expect(bench.desk.keys.reads == 0)
        recorder.launch()
        #expect(await opened())
    }

    @Test("A stop right after the launch opens nothing")
    func stopAtLaunch() async throws {
        try bench.file.write(bench.settings)
        recorder.isLive = true
        let opening = recorder.follow()
        recorder.shutDown()
        await opening.value
        #expect(recorder.status == .off)
        #expect(bench.timers == 0)
        #expect(bench.desk.keys.reads == 0)
    }

    @Test("A history still to be deleted is not opened again")
    func deleteOwed() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        bench.desk.keys.failDeletes(errSecInteractionNotAllowed)
        #expect(try await !recorder.turnOff().value)
        #expect(throws: ClipboardSettingsFailure.deleteOwed) {
            try recorder.turnOn()
        }
        #expect(!recorder.isOn)
        #expect(onFile?.isEnabled == false)
        bench.desk.keys.failDeletes(nil)
        #expect(try await recorder.turnOff().value)
        try recorder.turnOn()
        #expect(await opened())
    }

    @Test("Unreadable settings keep the history, under the defaults")
    func defaults() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        bench.copy("kiwi")
        await bench.tick()
        try Data("{".utf8).write(to: bench.file.url)
        await recorder.resume()
        #expect(recorder.status == .unavailable(.settings))
        #expect(throws: ClipboardSettingsFailure.unreadable) {
            try recorder.turnOn()
        }
        #expect(throws: ClipboardSettingsFailure.unreadable) {
            try recorder.change(.historyLimit(250))
        }
        try recorder.turnOnWithDefaults()
        #expect(await opened())
        #expect(onFile == bench.settings)
        #expect(try await bench.items().map(\.preview) == ["kiwi"])
    }

    @Test("Unreadable settings with no history to lose turn on")
    func corruptAlone() async throws {
        try bench.file.write(ClipboardSettings())
        try Data("{".utf8).write(to: bench.file.url)
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        #expect(onFile == bench.settings)
    }

    @Test("A newer build's settings are never written over")
    func newer() async throws {
        try bench.file.write(bench.settings)
        try Data(#"{"format": 9}"#.utf8).write(to: bench.file.url)
        let before = bench.desk.files()
        recorder.launch()
        recorder.isOn = true
        for act: () throws -> Void in [
            { try recorder.turnOn() },
            { try recorder.turnOnWithDefaults() },
            { try recorder.change(.historyLimit(250)) },
            { _ = try recorder.turnOff() },
        ] {
            #expect(throws: ClipboardSettingsFailure.newerFormat) {
                try act()
            }
        }
        #expect(bench.desk.files() == before)
    }

    @Test("Each row of the card changes its own value alone")
    func change() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        var want = bench.settings
        want.removeAfter = .month
        try recorder.change(.removeAfter(.month))
        #expect(onFile == want)
        want.historyLimit = 250
        try recorder.change(.historyLimit(250))
        #expect(onFile == want)
        want.skipLargerThan = 0
        try recorder.change(.skipLargerThan(-1))
        #expect(onFile == want)
        want.recordsRemoteCopies = false
        try recorder.change(.recordsRemoteCopies(false))
        #expect(onFile == want)
        want.mergeWithin = 5
        try recorder.change(.mergeWithin(5))
        #expect(onFile == want)
        want.skipApps = ["com.example.vault"]
        try recorder.change(.skipApps(want.skipApps))
        #expect(onFile == want)
        #expect(recorder.settings == want)
    }

    @Test("Off, a change writes nothing")
    func changeWhileOff() {
        recorder.launch()
        #expect(throws: ClipboardSettingsFailure.off) {
            try recorder.change(.historyLimit(250))
        }
        #expect(bench.desk.files().isEmpty)
    }

    @Test("Off where it was never on leaves no trace")
    func offAlready() async throws {
        recorder.launch()
        #expect(try await recorder.turnOff().value)
        #expect(bench.desk.files().isEmpty)
    }

    @Test("On again asks the keychain once")
    func onAgain() async throws {
        recorder.launch()
        try recorder.turnOn()
        try recorder.turnOn()
        #expect(await opened())
        try recorder.turnOn()
        #expect(recorder.status == .recording)
        #expect(bench.desk.keys.reads == 1)
    }

    @Test("A delete under way is told from one still owed")
    func deleting() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        let delete = try recorder.turnOff()
        #expect(recorder.isDeleting)
        #expect(throws: ClipboardSettingsFailure.deleting) {
            try recorder.turnOn()
        }
        #expect(await delete.value)
        #expect(!recorder.isDeleting)
    }

    @Test("A shorter time deletes at the next tick")
    func shorter() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        await bench.tick()
        bench.copy("old")
        await bench.tick()
        await recorder.lastSweep?.value
        bench.now += 2 * 86_400
        try recorder.change(.removeAfter(.day))
        await bench.tick()
        await recorder.lastSweep?.value
        #expect(try await bench.items().isEmpty)
    }

    @Test("The count and the clear cover the same items")
    func clear() async throws {
        #expect(
            await recorder.tally(all, includingFavorites: true) == nil
        )
        #expect(await !recorder.clear(all, includingFavorites: true))
        await recorder.start(bench.settings)
        for text in ["kept", "early", "late"] {
            bench.copy(text)
            await bench.tick()
            bench.now += 3_600
        }
        let ids = try await bench.items().map(\.id)
        #expect(await recorder.setFavorite(ids[2], true))
        let early = ClipboardClearScope(
            dates: clipboardNoon...clipboardNoon.addingTimeInterval(3_600)
        )
        #expect(
            await recorder.tally(early, includingFavorites: true)?.count == 2
        )
        #expect(
            await recorder.tally(early, includingFavorites: false)?.count == 1
        )
        #expect(await recorder.clear(early, includingFavorites: false))
        #expect(
            try await bench.items().map(\.preview) == ["late", "kept"]
        )
        recorder.refusal = .favoritesFillLimit
        let changes = bench.changes
        #expect(await recorder.clear(all, includingFavorites: true))
        #expect(bench.changes > changes)
        #expect(recorder.refusal == nil)
        #expect(try await bench.items().isEmpty)
    }

    private var all: ClipboardClearScope {
        ClipboardClearScope(dates: .distantPast ... .distantFuture)
    }
}
