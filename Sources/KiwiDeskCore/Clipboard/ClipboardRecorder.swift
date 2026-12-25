import Foundation

/// Records what is copied into the clipboard history (#4167): the
/// tick, the skip rules and the way to the store. Off until
/// `start`, and off it runs no timer and reads no pasteboard.
///
/// It logs a change of state and the first failure of a run, never
/// a line per copy: the log stamps each line with the time.
@MainActor
final class ClipboardRecorder {
    enum Status: Equatable {
        case off
        case opening
        case recording
        /// Nothing is recorded and every file is kept.
        case unavailable(Reason)
    }

    enum Reason: Equatable {
        case store(ClipboardStore.Unavailable)
        /// macOS refuses KiwiDesk every pasteboard read.
        case readsDenied
        /// The settings file does not read, or is a newer build's.
        case settings
    }

    /// Whether the user has the feature on. `status` cannot say it:
    /// a lost Accessibility grant stops a feature that is on.
    private(set) var isOn = false {
        didSet { if isOn != oldValue { onChange() } }
    }
    private(set) var status = Status.off {
        didSet {
            guard status != oldValue else { return }
            logStatus()
            onChange()
        }
    }
    /// Why the newest copy was not kept, for the side to say; nil
    /// once one is kept again.
    var refusal: ClipboardIndex.Refusal? {
        didSet { if refusal != oldValue { onChange() } }
    }

    /// `var` for `makeTestCore`, whose key store is in memory.
    var store: ClipboardStore
    let file: ClipboardSettingsFile
    var machine: ClipboardMachine
    var onLog: @MainActor (String) -> Void = CoreLog.write
    /// The list, `status` or `refusal` changed. It says no more, so
    /// nothing copied travels with it; a reader asks again. The GUI's
    /// one slot (`onClipboardChange`): Core takes no part in it.
    var onChange: @MainActor () -> Void = {}
    let search = ClipboardSearch()
    /// KiwiHub's side while it is open (`enter`, `leave`), numbered
    /// so that nothing asked for by an earlier one keeps a text.
    var session: Int?
    var sessions = 0
    /// The last side's cleaning up.
    var closing: Task<Void, Never>?

    private(set) var settings = ClipboardSettings()
    var watch = ClipboardWatch()
    private var timer: ClipboardMachine.Timer?
    private var turn = ClipboardReadTurn()
    /// The read that counts, for a test to await.
    private var capture: Task<Void, Never>?
    private var ticksToSweep = 0
    private var sweep: Task<Void, Never>?
    private var hasFailed = false
    /// Names the run: what an earlier run still awaits is dropped.
    private var run = 0

    static let interval: TimeInterval = 0.5
    /// Ticks between two cleanups: a minute.
    static let sweepTicks = 120
    /// Looks at a copy that shows no types yet.
    static let looks = 5

    init(
        store: ClipboardStore,
        file: ClipboardSettingsFile,
        machine: ClipboardMachine
    ) {
        self.machine = machine
        self.store = store
        self.file = file
    }

    // MARK: On and off

    /// Follows the stored settings, once per launch, after `init.lua`
    /// has run; a config reload calls `apply`, or this would start
    /// over. Only a file that reads as off finishes a delete cut short.
    func resume() async {
        switch file.read() {
        case .absent:
            stop()
            isOn = false
        case .corrupt, .newer:
            // An open side stays, to try again from.
            halt()
            // Turned off, the file stays and the history does not.
            isOn = file.vault.hasHistory
            status = .unavailable(.settings)
        case .loaded(let settings) where settings.isEnabled:
            await start(settings)
        case .loaded:
            stop()
            isOn = false
            if file.vault.hasHistory { _ = await deleteHistory() }
        }
    }

    /// Opens the history and records from the next copy on. A repeat
    /// starts over, which is also the way back from unavailable: no
    /// timer asks a history that did not open again, since a locked
    /// keychain may put up a prompt each time. So a caller is a
    /// launch or an act of the user.
    func start(_ settings: ClipboardSettings) async {
        halt()
        self.settings = settings
        isOn = true
        status = .opening
        let run = run
        do {
            let fresh = try await store.open()
            guard run == self.run else { return }
            if let fresh {
                onLog("clipboard: history started fresh, \(fresh)")
            }
            status = .recording
            watch = ClipboardWatch()
            ticksToSweep = 0
            timer = machine.every(Self.interval) { [weak self] in
                self?.tick()
            }
            tick()
        } catch {
            guard run == self.run else { return }
            status = .unavailable(.store(error))
        }
    }

    /// Stops recording and keeps the history. KiwiHub's side, if
    /// open, is over: nothing else might say so.
    func stop() {
        leave()
        halt()
    }

    private func halt() {
        run += 1
        timer?.cancel()
        timer = nil
        capture = nil
        turn.cancel()
        hasFailed = false
        refusal = nil
        status = .off
    }

    /// Turns the feature off for good: the settings say so first, so
    /// a delete cut short is finished at the next `resume`. False
    /// where something is still left to delete.
    func turnOff() async throws -> Bool {
        // Never the live settings: they may hold a session's values.
        var off = ClipboardSettings()
        if case .loaded(let stored) = file.read() { off = stored }
        off.isEnabled = false
        try file.write(off)
        stop()
        isOn = false
        return await deleteHistory()
    }

    private func deleteHistory() async -> Bool {
        // Asked first, so a `start` meanwhile opens after it.
        let gone = await store.deleteEverything()
        await closing?.value
        onChange()
        if !gone { onLog("clipboard: history not fully deleted") }
        return gone
    }

    /// Settings changed while recording; the next copy follows them.
    func apply(_ settings: ClipboardSettings) {
        self.settings = settings
        ticksToSweep = 0
        // The next copy is judged by the new limits.
        refusal = nil
    }

    // MARK: Recording

    private func sighting() -> ClipboardWatch.Sighting {
        ClipboardWatch.Sighting(
            count: machine.pasteboard.changeCount,
            app: machine.frontApp(),
            isSecure: machine.isSecureInput()
        )
    }

    private func tick() {
        guard timer != nil else { return }
        sweepIfDue()
        if machine.deniesReads(machine.pasteboard) {
            status = .unavailable(.readsDenied)
            // What is copied meanwhile is not recorded later.
            watch = ClipboardWatch()
            return
        }
        status = .recording
        if let change = watch.change(
            at: sighting(),
            skipping: settings.skipApps
        ) {
            turn.offer(change, date: machine.now())
        }
        if turn.tick() {
            capture = nil
            noteFailure("an app did not hand over its copy")
        }
        readNext()
    }

    private func readNext() {
        guard let read = turn.next() else { return }
        let (pasteboard, settle) = (machine.pasteboard, machine.settle)
        let limit = settings.skipLargerThanBytes
        capture = Task { [weak self] in
            var reading = ClipboardPasteboard.Reading.empty
            for _ in 0..<Self.looks {
                // An app clears the pasteboard, then adds its data and
                // its markers, and only the clear moves the count.
                await settle()
                // Off reads no pasteboard, so a stop ends the looks.
                guard let self, self.turn.counts(read.id) else { break }
                // As set now: the user may have said no meanwhile.
                let takingRemote = self.settings.recordsRemoteCopies
                reading = await BlockingCall.run(qos: .utility) {
                    pasteboard.read(
                        at: read.change.count,
                        limit: limit,
                        takingRemote: takingRemote
                    )
                }
                guard case .empty = reading else { break }
            }
            guard let self, self.turn.returned(read.id) else { return }
            await self.keep(reading, read.change, date: read.date)
            guard self.turn.finish(read.id) else { return }
            self.capture = nil
            self.readNext()
        }
    }

    private func keep(
        _ reading: ClipboardPasteboard.Reading,
        _ change: ClipboardWatch.Change,
        date: Date
    ) async {
        // A password field may have taken the focus since the tick.
        guard !ClipboardWatch.skips(sighting(), settings.skipApps)
        else { return }
        switch reading {
        case .skipped, .changed, .empty: return
        case .unreadable: noteFailure("a copy could not be read")
        case .copy(let content, let isRemote):
            // Switched off while it was read.
            guard !isRemote || settings.recordsRemoteCopies else { return }
            let run = run
            let outcome = await store.record(
                ClipboardCopy(
                    content,
                    date: date,
                    // The app in front did not make a remote copy.
                    sourceApp: isRemote ? nil : change.app
                ),
                settings: settings
            )
            guard run == self.run else { return }
            switch outcome {
            case .recorded:
                refusal = nil
                onChange()
            case .refused(let why): refusal = why
            case .failed: noteFailure("a copy could not be written")
            case .closed: break
            }
        }
    }

    private func sweepIfDue() {
        ticksToSweep -= 1
        guard ticksToSweep < 0 else { return }
        ticksToSweep = Self.sweepTicks
        let (now, settings, store) = (machine.now(), settings, store)
        let run = run
        sweep = Task { [weak self] in
            do {
                let dropped = try await store.cleanUp(
                    now: now,
                    settings: settings
                )
                if dropped { self?.onChange() }
            } catch is ClipboardStore.NotOpen {
            } catch {
                guard let self, run == self.run else { return }
                self.noteFailure("a cleanup could not be written")
            }
        }
    }

    // MARK: Logging

    func noteFailure(_ what: String) {
        guard !hasFailed else { return }
        hasFailed = true
        onLog("clipboard: \(what)")
    }

    private func logStatus() {
        onLog("clipboard: \(status)")
    }

    #if DEBUG
        /// The read in flight, nil once it is kept; awaiting it says
        /// nothing about a change still waiting.
        var captureInFlight: Task<Void, Never>? { capture }
        /// The newest cleanup, finished or not; never cleared.
        var lastSweep: Task<Void, Never>? { sweep }
    #endif
}
