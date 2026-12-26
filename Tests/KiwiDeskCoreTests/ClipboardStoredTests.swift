import Foundation
import Testing

@testable import KiwiDeskCore

/// What the settings file says beside a history that is there
/// (#4167): before a launch, across one, and where it does not read.
@Suite("Clipboard stored settings (#4167)")
@MainActor
struct ClipboardStoredTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    /// What the file holds, nil where it does not read as settings.
    private var onFile: ClipboardSettings? {
        guard case .loaded(let found) = bench.file.read() else { return nil }
        return found
    }

    private func opened() async -> Bool {
        await pollUntil { recorder.status == .recording }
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
        #expect(await recorder.preview(.historyLimit(1)) == nil)
        try recorder.turnOnWithDefaults()
        #expect(await opened())
        #expect(onFile == bench.settings)
        #expect(try await bench.items().map(\.preview) == ["kiwi"])
        // Settings that read are never replaced.
        #expect(throws: ClipboardSettingsFailure.notNeeded) {
            try recorder.turnOnWithDefaults()
        }
    }

    @Test("A file damaged while recording is written back as it was")
    func damagedWhileOpen() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        try recorder.change(.historyLimit(5_000))
        try Data("{".utf8).write(to: bench.file.url)
        // Another run would ask the keychain again, only later.
        let run = recorder.run
        try recorder.turnOnWithDefaults()
        #expect(recorder.run == run)
        #expect(recorder.status == .recording)
        #expect(onFile?.historyLimit == 5_000)
        #expect(recorder.settings.historyLimit == 5_000)
    }

    @Test("A file damaged behind a locked key keeps its limits too")
    func damagedWhileLocked() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        try recorder.change(.historyLimit(5_000))
        recorder.shutDown()
        bench.desk.keys.failReads(errSecInteractionNotAllowed)
        let next = bench.relaunched()
        next.launch()
        #expect(
            await pollUntil {
                next.status
                    == .unavailable(.store(.key(errSecInteractionNotAllowed)))
            }
        )
        try Data("{".utf8).write(to: bench.file.url)
        try next.turnOnWithDefaults()
        #expect(onFile?.historyLimit == 5_000)
        #expect(next.settings.historyLimit == 5_000)
    }

    /// Settings may save again unasked only what this run has read.
    @Test("Defaults beside a file that never read are not known")
    func known() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        #expect(recorder.knowsStored)
        try Data("{".utf8).write(to: bench.file.url)
        await recorder.resume()
        #expect(recorder.knowsStored)
        recorder.shutDown()
        let next = bench.relaunched()
        next.adoptStored()
        #expect(next.isOn)
        #expect(!next.knowsStored)
        next.launch()
        #expect(!next.knowsStored)
        try next.turnOnWithDefaults()
        #expect(next.knowsStored)
    }

    /// Settings opens on a paused boot too, where nothing launches.
    @Test("A core knows from the start whether the history is on")
    func coreFromTheStart() throws {
        let directory = testTemporaryDirectory.appendingPathComponent(
            "kiwi-test-\(UUID().uuidString)"
        )
        #expect(!makeTestCore(configDirectory: directory).isClipboardOn)
        var settings = bench.settings
        settings.historyLimit = 250
        try ClipboardSettingsFile(
            vault: ClipboardVault(
                machineDirectory: directory.appendingPathComponent(
                    ".machine"
                )
            ),
            backups: nil
        ).write(settings)
        let core = makeTestCore(configDirectory: directory)
        #expect(core.isClipboardOn)
        #expect(core.clipboardSettings.historyLimit == 250)
    }

    /// Nobody turned it off, so it is neither deleted nor opened
    /// under limits the user may have raised.
    @Test("A history whose settings file is gone is kept")
    func fileGone() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        recorder.shutDown()
        try FileManager.default.removeItem(at: bench.file.url)
        let next = bench.relaunched()
        next.adoptStored()
        #expect(next.isOn)
        #expect(!next.owesDelete)
        next.launch()
        #expect(next.status == .unavailable(.settings))
        #expect(throws: ClipboardSettingsFailure.unreadable) {
            try next.turnOn()
        }
        #expect(bench.desk.vault.hasHistory)
    }

    @Test("Before the launch, what the file says holds already")
    func beforeLaunch() async throws {
        recorder.launch()
        try recorder.turnOn()
        #expect(await opened())
        try recorder.change(.historyLimit(250))
        recorder.shutDown()
        let next = bench.relaunched()
        next.adoptStored()
        #expect(next.isOn)
        #expect(next.settings.historyLimit == 250)
        // KiwiHub's shortcuts listen from after that on.
        var switches = 0
        next.onSwitch = { switches += 1 }
        next.launch()
        #expect(switches == 1)
        next.shutDown()
        #expect(!next.owesDelete)
        try next.turnOn()
        #expect(bench.desk.vault.hasHistory)
        // Off, its own limits are still the user's.
        #expect(try await next.turnOff().value)
        let off = bench.relaunched()
        off.launch()
        #expect(!off.isOn)
        #expect(off.settings.historyLimit == 250)
    }
}
