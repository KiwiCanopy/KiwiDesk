import AppKit
import os

@testable import KiwiDeskCore

/// A recorder on a scratch folder and a pasteboard of its own, its
/// ticks fired by hand (#4167).
@MainActor
final class ClipboardBench {
    let desk = ClipboardDesk()
    let board = NSPasteboard(
        name: NSPasteboard.Name("kiwi-test-\(UUID().uuidString)")
    )
    let recorder: ClipboardRecorder
    var file: ClipboardSettingsFile { recorder.file }
    var app: String? = "com.example.editor"
    /// What an app does between the change and the read.
    var whileSettling: (@Sendable () async -> Void)?
    var isSecure = false
    var isDenied = false
    var now = clipboardNoon
    private(set) var log: [String] = []
    /// How often the recorder said something changed.
    private(set) var changes = 0
    var frontPID: pid_t? = 501
    var ownWindowHasKeys = false
    var isTrusted = true
    /// Each wait and ⌘V of a paste, in order.
    private(set) var pasteSteps: [String] = []
    /// What happens while a paste waits.
    var whileHandingOver: () -> Void = {}
    var pressWorks = true
    /// Live timers, and the newest one's tick.
    private(set) var timers = 0
    private var onTick: () -> Void = {}

    var settings: ClipboardSettings {
        var out = ClipboardSettings()
        out.isEnabled = true
        return out
    }

    init() {
        let board = ClipboardPasteboard(name: board.name)
        recorder = ClipboardRecorder(
            store: desk.store(),
            file: ClipboardSettingsFile(vault: desk.vault, backups: nil),
            machine: ClipboardMachine(
                pasteboard: board,
                frontApp: { nil },
                now: { clipboardNoon },
                frontPID: { nil },
                ownWindowHasKeys: { false },
                pressPaste: { false }
            )
        )
        recorder.onLog = { [unowned self] in log.append($0) }
        recorder.onChange = { [unowned self] in changes += 1 }
        recorder.machine = ClipboardMachine(
            pasteboard: board,
            deniesReads: { [unowned self] _ in isDenied },
            frontApp: { [unowned self] in
                app.map { AppRef(bundleID: $0, name: "") }
            },
            isSecureInput: { [unowned self] in isSecure },
            now: { [unowned self] in now },
            settle: { [unowned self] in
                let act = await MainActor.run { whileSettling }
                await act?()
            },
            frontPID: { [unowned self] in frontPID },
            ownWindowHasKeys: { [unowned self] in ownWindowHasKeys },
            canPressKeys: { [unowned self] in isTrusted },
            handOver: { [unowned self] in
                await MainActor.run {
                    pasteSteps.append("wait")
                    whileHandingOver()
                }
            },
            pressPaste: { [unowned self] in
                pasteSteps.append("press")
                return pressWorks
            },
            every: { [unowned self] _, fire in
                timers += 1
                onTick = fire
                return .init { [unowned self] in timers -= 1 }
            }
        )
    }

    /// A recorder over the same folder, as the next launch makes.
    func relaunched() -> ClipboardRecorder {
        ClipboardRecorder(
            store: desk.store(),
            file: file,
            machine: recorder.machine
        )
    }

    /// Other stored settings, as a change of the user's leaves them.
    func apply(_ settings: ClipboardSettings) {
        recorder.changeInForce { recorder.stored = settings }
    }

    func copy(_ text: String) {
        board.clearContents()
        board.setString(text, forType: .string)
    }

    func fire() { onTick() }

    /// Waits until no read is in flight.
    func settle() async {
        while let reading = recorder.captureInFlight { await reading.value }
    }

    func tick() async {
        fire()
        await settle()
    }

    func items() async throws -> [ClipboardItem] {
        try await recorder.store.items
    }
}

/// Promises text and answers only once `gate` opens, as an app that
/// hangs does.
final class HungOwner: NSObject, @unchecked Sendable {
    private let gate: DispatchSemaphore
    private let asked = OSAllocatedUnfairLock(initialState: false)
    var isAsked: Bool { asked.withLock { $0 } }

    init(_ gate: DispatchSemaphore) { self.gate = gate }

    @objc func pasteboard(
        _ sender: NSPasteboard,
        provideDataForType type: NSPasteboard.PasteboardType
    ) {
        asked.withLock { $0 = true }
        // Bounded, so a red never hangs the run.
        _ = gate.wait(timeout: .now() + 30)
        sender.setString("hung", forType: type)
    }
}
