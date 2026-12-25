import Foundation
import Testing

@testable import KiwiDeskCore

/// What `init.lua` or the command line sets for a session (#4167): it
/// holds over the stored value, and never reaches the file.
@Suite("Clipboard overrides (#4167)")
@MainActor
struct ClipboardOverridesTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    private func overriding() -> ClipboardOverrides {
        ClipboardOverrides(
            removeAfter: .month,
            historyLimit: 5_000,
            skipLargerThan: 7,
            mergeWithin: 3,
            skipApps: ["com.example.vault"],
            recordsRemoteCopies: false
        )
    }

    @Test("Every setting has an override but on and off")
    func parity() {
        let fields = { (value: Any) in
            Set(Mirror(reflecting: value).children.compactMap(\.label))
        }
        #expect(
            fields(ClipboardSettings()).subtracting([
                "isEnabled"
            ])
                == fields(ClipboardOverrides())
        )
        let held = overriding().over(bench.settings)
        #expect(held.isEnabled)
        #expect(held.removeAfter == .month)
        #expect(held.historyLimit == 5_000)
        #expect(held.skipLargerThan == 7)
        #expect(held.mergeWithin == 3)
        #expect(held.skipApps == ["com.example.vault"])
        #expect(!held.recordsRemoteCopies)
        #expect(ClipboardOverrides().over(bench.settings) == bench.settings)
        var dropped = overriding()
        for change: ClipboardSettingChange in [
            .removeAfter(.day), .historyLimit(1), .skipLargerThan(1),
            .mergeWithin(1), .skipApps([]), .recordsRemoteCopies(true),
        ] {
            let before = dropped
            dropped.drop(change)
            #expect(dropped != before)
        }
        #expect(dropped == ClipboardOverrides())
    }

    @Test("An override never reaches the file")
    func neverStored() async throws {
        recorder.launch()
        recorder.override { $0 = overriding() }
        // Off, it is kept in memory alone.
        #expect(bench.desk.files().isEmpty)
        try recorder.turnOn()
        #expect(await pollUntil { recorder.status == .recording })
        #expect(bench.file.read() == .loaded(bench.settings))
        #expect(recorder.settings == overriding().over(bench.settings))
        var want = bench.settings
        want.historyLimit = 250
        try recorder.change(.historyLimit(250))
        #expect(bench.file.read() == .loaded(want))
        // The chosen value holds now, the other overrides still do.
        #expect(recorder.settings.historyLimit == 250)
        #expect(recorder.settings.skipLargerThan == 7)
        _ = try await recorder.turnOff().value
        want.isEnabled = false
        #expect(bench.file.read() == .loaded(want))
    }

    @Test("A clean load replaces them whole, a failed one changes none")
    func loads() {
        recorder.beginConfigLoad()
        recorder.override { $0 = overriding() }
        // Nothing holds before the whole of init.lua has run.
        #expect(recorder.settings.historyLimit == 1_000)
        recorder.finishConfigLoad()
        #expect(recorder.settings.historyLimit == 5_000)
        recorder.beginConfigLoad()
        recorder.override { $0.historyLimit = 1 }
        recorder.abandonConfigLoad()
        recorder.finishConfigLoad()
        #expect(recorder.settings.historyLimit == 5_000)
        recorder.beginConfigLoad()
        recorder.finishConfigLoad()
        #expect(recorder.settings == recorder.stored)
    }

    @Test("A failed load at the launch opens nothing until a clean one")
    func failedLaunch() async throws {
        try bench.file.write(bench.settings)
        recorder.beginConfigLoad()
        recorder.abandonConfigLoad()
        recorder.launch()
        #expect(recorder.isOn)
        #expect(recorder.status == .unavailable(.config))
        await recorder.retry()
        #expect(recorder.status == .unavailable(.config))
        #expect(bench.desk.keys.reads == 0)
        recorder.beginConfigLoad()
        recorder.finishConfigLoad()
        #expect(await pollUntil { recorder.status == .recording })
        #expect(bench.desk.keys.reads == 1)
    }

    @Test("Reloads never ask a locked keychain again")
    func reloads() async throws {
        try bench.file.write(bench.settings)
        bench.desk.keys.failReads(errSecInteractionNotAllowed)
        recorder.beginConfigLoad()
        recorder.finishConfigLoad()
        recorder.launch()
        #expect(await pollUntil { recorder.status != .opening })
        for _ in 0..<3 {
            recorder.beginConfigLoad()
            recorder.finishConfigLoad()
        }
        #expect(recorder.status != .opening)
        #expect(bench.desk.keys.reads == 1)
    }

    @Test("The config load brackets them, a failed init.lua too")
    func wiring() throws {
        let core = makeTestCore()
        core.clipboard.override { $0.historyLimit = 5_000 }
        try Data("error(\"kiwi\")".utf8).write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboardSettings.historyLimit == 5_000)
        #expect(core.clipboard.loads.isUnknown)
        try Data("-- nothing".utf8).write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboardSettings.historyLimit == 1_000)
        #expect(!core.clipboard.loads.isUnknown)
    }
}
