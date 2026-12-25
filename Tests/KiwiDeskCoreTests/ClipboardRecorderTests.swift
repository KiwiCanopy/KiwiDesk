import AppKit
import Testing
import os

@testable import KiwiDeskCore

/// The recorder over a pasteboard of its own, a scratch folder and
/// ticks the test fires (#4167).
@Suite("Clipboard recorder (#4167)")
@MainActor
struct ClipboardRecorderTests {
    @Test("A copy after the start is kept, with its app and date")
    func records() async throws {
        let bench = ClipboardBench()
        bench.copy("before")
        await bench.recorder.start(bench.settings)
        #expect(bench.recorder.status == .recording)
        await bench.tick()
        #expect(try await bench.items().isEmpty)
        bench.copy("kiwi")
        await bench.tick()
        let items = try await bench.items()
        #expect(items.map(\.preview) == ["kiwi"])
        #expect(items.first?.sourceApp == "com.example.editor")
        #expect(items.first?.date == bench.now)
    }

    @Test("A copy from another device is kept under no app")
    func remoteApp() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.copy("kiwi")
        await bench.tick()
        #expect(try await bench.items().first?.sourceApp == bench.app)
        // The same text again, so the item's own app gives way too.
        bench.copy("kiwi")
        bench.board.setData(
            Data([1]),
            forType: .init("com.apple.is-remote-clipboard")
        )
        bench.now += 60
        await bench.tick()
        let items = try await bench.items()
        #expect(items.map(\.date) == [bench.now])
        #expect(items.map(\.sourceApp) == [nil])
    }

    @Test("A pick changes neither date, app nor place")
    func pick() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        for text in ["first", "second"] {
            bench.copy(text)
            await bench.tick()
        }
        let before = try await bench.items()
        bench.now += 60
        bench.app = "com.example.other"
        await bench.tick()
        #expect(try await bench.recorder.pick(before[1].id))
        #expect(bench.board.string(forType: .string) == "first")
        await bench.tick()
        #expect(try await bench.items() == before)
        // The next copy by another app is recorded again.
        bench.copy("third")
        await bench.tick()
        #expect(try await bench.items().count == 3)
    }

    @Test("Secure input that starts during the read drops the copy")
    func secureAfterRead() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.copy("secret")
        bench.fire()
        bench.isSecure = true
        await bench.settle()
        #expect(try await bench.items().isEmpty)
        bench.isSecure = false
        await bench.tick()
        #expect(try await bench.items().isEmpty)
    }

    @Test("Refused reads are unavailable, and nothing is made up for")
    func denied() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.isDenied = true
        await bench.tick()
        #expect(bench.recorder.status == .unavailable(.readsDenied))
        bench.copy("meanwhile")
        await bench.tick()
        bench.isDenied = false
        await bench.tick()
        #expect(bench.recorder.status == .recording)
        #expect(try await bench.items().isEmpty)
        bench.copy("after")
        await bench.tick()
        #expect(try await bench.items().count == 1)
    }

    @Test("A locked key is unavailable, and a second start recovers")
    func lockedKey() async throws {
        let bench = ClipboardBench()
        bench.desk.keys.failReads(errSecInteractionNotAllowed)
        await bench.recorder.start(bench.settings)
        #expect(
            bench.recorder.status
                == .unavailable(.store(.key(errSecInteractionNotAllowed)))
        )
        // Nothing asks again by itself: each ask may be a prompt.
        #expect(bench.timers == 0)
        for text in ["a", "b", "c"] {
            bench.copy(text)
            await bench.tick()
        }
        #expect(bench.desk.keys.reads == 1)
        bench.desk.keys.failReads(nil)
        await bench.recorder.start(bench.settings)
        #expect(bench.recorder.status == .recording)
    }

    @Test("A newer build's history records nothing and stays")
    func newerHistory() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.copy("kept")
        await bench.tick()
        var index = try Data(contentsOf: bench.desk.indexURL)
        index[5] = UInt8(ClipboardSeal.format + 1)
        try index.write(to: bench.desk.indexURL)
        let before = bench.desk.files()
        await bench.recorder.start(bench.settings)
        #expect(
            bench.recorder.status
                == .unavailable(
                    .store(.newerFormat(ClipboardSeal.format + 1))
                )
        )
        #expect(bench.timers == 0)
        bench.copy("kiwi")
        await bench.tick()
        #expect(bench.desk.files() == before)
    }

    @Test("A copy still being read when recording stops is dropped")
    func stopDuringRead() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let gate = DispatchSemaphore(value: 0)
        let owner = HungOwner(gate)
        bench.board.declareTypes([.string], owner: owner)
        bench.fire()
        let reading = try #require(bench.recorder.captureInFlight)
        #expect(await pollUntil { owner.isAsked })
        bench.recorder.stop()
        gate.signal()
        await reading.value
        #expect(bench.timers == 0)
        #expect(bench.recorder.status == .off)
        #expect(try await bench.items().isEmpty)
    }

    @Test("Data added after the clear is still recorded")
    func lateData() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let name = bench.board.name
        let looks = OSAllocatedUnfairLock(initialState: 0)
        bench.whileSettling = {
            let look = looks.withLock {
                $0 += 1
                return $0
            }
            guard look == 3 else { return }
            NSPasteboard(name: name).setString("late", forType: .string)
        }
        bench.board.clearContents()
        await bench.tick()
        #expect(try await bench.items().map(\.preview) == ["late"])
        // A pasteboard only cleared is given up on.
        bench.whileSettling = nil
        bench.board.clearContents()
        await bench.tick()
        #expect(try await bench.items().count == 1)
    }

    @Test("An app that never answers does not hold up the next copy")
    func hungApp() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let gate = DispatchSemaphore(value: 0)
        let owner = HungOwner(gate)
        bench.board.declareTypes([.string], owner: owner)
        bench.fire()
        let hung = try #require(bench.recorder.captureInFlight)
        #expect(await pollUntil { owner.isAsked })
        let other = NSPasteboard(
            name: NSPasteboard.Name("kiwi-test-\(UUID().uuidString)")
        )
        bench.recorder.machine.pasteboard = ClipboardPasteboard(
            name: other.name
        )
        // Past the first one's count, or it reads as no change.
        for _ in 0..<5 { other.clearContents() }
        other.setString("next", forType: .string)
        for _ in 0...ClipboardReadTurn.patienceTicks { bench.fire() }
        await bench.settle()
        #expect(try await bench.items().map(\.preview) == ["next"])
        gate.signal()
        await hung.value
        #expect(try await bench.items().map(\.preview) == ["next"])
    }

    @Test("A stop before the read asks no app for its data")
    func stopWhileSettling() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let gate = DispatchSemaphore(value: 0)
        gate.signal()
        let owner = HungOwner(gate)
        bench.whileSettling = { await bench.recorder.stop() }
        bench.board.declareTypes([.string], owner: owner)
        bench.fire()
        let read = try #require(bench.recorder.captureInFlight)
        await read.value
        #expect(!owner.isAsked)
    }

    @Test("Turning off stores off, then deletes the history and key")
    func turnOff() async throws {
        let bench = ClipboardBench()
        try bench.file.write(bench.settings)
        await bench.recorder.resume()
        bench.copy("kiwi")
        await bench.tick()
        #expect(try await bench.recorder.turnOff())
        #expect(bench.timers == 0)
        #expect(!bench.desk.vault.hasHistory)
        #expect(bench.desk.keys.stored == nil)
        var off = bench.settings
        off.isEnabled = false
        #expect(bench.file.read() == .loaded(off))
    }

    @Test("A delete cut short is finished at the next resume")
    func owedDelete() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.desk.keys.failDeletes(errSecInteractionNotAllowed)
        #expect(try await !bench.recorder.turnOff())
        bench.desk.keys.failDeletes(nil)
        // Said each time it fails.
        bench.desk.keys.failDeletes(errSecInteractionNotAllowed)
        let lines = bench.log.count
        await bench.recorder.resume()
        #expect(bench.log.count == lines + 1)
        bench.desk.keys.failDeletes(nil)
        await bench.recorder.resume()
        #expect(!bench.desk.vault.hasHistory)
        #expect(bench.desk.keys.stored == nil)
        #expect(bench.recorder.status == .off)
    }

    @Test(
        "Settings that do not read record nothing and delete nothing",
        arguments: ["{", #"{"format": 9, "enabled": false}"#]
    )
    func unreadableSettings(_ text: String) async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.recorder.stop()
        try Data(text.utf8).write(to: bench.file.url)
        let before = bench.desk.files()
        await bench.recorder.resume()
        #expect(bench.recorder.status == .unavailable(.settings))
        #expect(bench.timers == 0)
        #expect(bench.desk.files() == before)
    }

    @Test("With no settings file, a resume leaves no trace")
    func neverOn() async {
        let bench = ClipboardBench()
        await bench.recorder.resume()
        #expect(bench.recorder.status == .off)
        #expect(bench.timers == 0)
        #expect(bench.desk.files().isEmpty)
        #expect(bench.desk.keys.stored == nil)
    }

    @Test("An old item goes at the next cleanup, without a copy")
    func sweep() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        bench.copy("old")
        await bench.tick()
        bench.now += 8 * 86_400
        // macOS refusing the reads does not keep an old item.
        bench.isDenied = true
        for _ in 0...ClipboardRecorder.sweepTicks { bench.fire() }
        let sweep = try #require(bench.recorder.lastSweep)
        await sweep.value
        #expect(try await bench.items().isEmpty)
    }

    @Test("A refused copy says why until one is kept")
    func refusal() async throws {
        let bench = ClipboardBench()
        var settings = bench.settings
        settings.historyLimit = 1
        await bench.recorder.start(settings)
        bench.copy(String(repeating: "k", count: 1_000_001))
        await bench.tick()
        #expect(bench.recorder.refusal != nil)
        bench.copy("small")
        await bench.tick()
        #expect(bench.recorder.refusal == nil)
        #expect(try await bench.items().count == 1)
    }

    @Test("The log carries no content, no app and no line per copy")
    func quietLog() async throws {
        let bench = ClipboardBench()
        await bench.recorder.start(bench.settings)
        let lines = bench.log
        for text in ["kiwi one", "melon two"] {
            bench.copy(text)
            await bench.tick()
        }
        #expect(try await bench.items().count == 2)
        #expect(!lines.isEmpty)
        #expect(bench.log == lines)
    }
}
