import Foundation
import Testing

@testable import KiwiDeskCore

/// What `init.lua` sets for a session (#4167): it
/// holds over the stored value, and never reaches the file.
@Suite("Clipboard overrides (#4167)")
@MainActor
struct ClipboardOverridesTests {
    private let bench = ClipboardBench()
    private var recorder: ClipboardRecorder { bench.recorder }

    /// One of each, none a default.
    private static let changes: [ClipboardSettingChange] = [
        .removeAfter(.month), .historyLimit(5_000), .skipLargerThan(7),
        .mergeWithin(3), .skipApps(["com.example.vault"]),
        .recordsRemoteCopies(false),
    ]

    private func overriding() -> ClipboardOverrides {
        var out = ClipboardOverrides()
        for change in Self.changes { out.set(change) }
        return out
    }

    /// A field's name and value, a nil one as "nil".
    private func fields(_ value: Any) -> [String: String] {
        Dictionary(
            uniqueKeysWithValues: Mirror(reflecting: value).children.map {
                ($0.label ?? "", String(describing: $0.value))
            }
        )
    }

    @Test("Every setting has an override but on and off")
    func parity() {
        let stored = fields(bench.settings)
        let names = Set(stored.keys).subtracting(["isEnabled"])
        let overrides = fields(overriding())
        #expect(Set(overrides.keys) == names)
        #expect(!overrides.values.contains("nil"))
        #expect(Self.changes.count == names.count)
        // Each one reaches what is in force, and leaves again.
        let held = fields(overriding().over(bench.settings))
        for name in names { #expect(held[name] != stored[name], "\(name)") }
        #expect(held["isEnabled"] == stored["isEnabled"])
        #expect(ClipboardOverrides().over(bench.settings) == bench.settings)
        var dropped = overriding()
        for change in Self.changes { dropped.drop(change) }
        #expect(dropped == ClipboardOverrides())
        // The same bounds as on a stored value.
        var low = ClipboardOverrides()
        low.set(.historyLimit(-1))
        #expect(low.historyLimit == 0)
    }

    @Test("An override never reaches the file")
    func neverStored() async throws {
        recorder.launch()
        recorder.beginConfigLoad()
        for change in Self.changes { recorder.override(change) }
        recorder.finishConfigLoad()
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
        // Picked as it already holds: still a change of whose it is.
        let changes = bench.changes
        want.skipLargerThan = 7
        try recorder.change(.skipLargerThan(7))
        #expect(bench.changes > changes)
        // The chosen value holds now, the other overrides still do.
        #expect(recorder.settings.historyLimit == 250)
        #expect(recorder.settings.mergeWithin == 3)
        _ = try await recorder.turnOff().value
        want.isEnabled = false
        #expect(bench.file.read() == .loaded(want))
    }

    @Test("A clean load replaces them whole, a failed one changes none")
    func loads() {
        recorder.beginConfigLoad()
        for change in Self.changes { recorder.override(change) }
        // Nothing holds before the whole of init.lua has run.
        #expect(recorder.settings.historyLimit == 1_000)
        recorder.finishConfigLoad()
        #expect(recorder.settings.historyLimit == 5_000)
        recorder.beginConfigLoad()
        recorder.override(.historyLimit(1))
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
        await recorder.retry().value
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
        let failing = Data(
            "clipboard.set_history_limit(9)\nerror(\"kiwi\")".utf8
        )
        try failing.write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboard.loads.isUnknown)
        try Data("clipboard.set_history_limit(5000)".utf8)
            .write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboardSettings.historyLimit == 5_000)
        #expect(!core.clipboard.loads.isUnknown)
        try failing.write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboardSettings.historyLimit == 5_000)
        try Data("-- nothing".utf8).write(to: core.configURL)
        core.loadConfig()
        #expect(core.clipboardSettings.historyLimit == 1_000)
        #expect(!core.clipboard.loads.isUnknown)
    }
}
