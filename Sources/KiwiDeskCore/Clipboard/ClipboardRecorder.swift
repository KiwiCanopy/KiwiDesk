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

    private(set) var status = Status.off {
        didSet { if status != oldValue { logStatus() } }
    }
    /// Why the newest copy was not kept, for the side to say; nil
    /// once one is kept again.
    private(set) var refusal: ClipboardIndex.Refusal?

    /// `var` for `makeTestCore`, whose key store is in memory.
    var store: ClipboardStore
    let file: ClipboardSettingsFile
    var machine: ClipboardMachine
    var onLog: @MainActor (String) -> Void = CoreLog.write

    private var settings = ClipboardSettings()
    private var watch = ClipboardWatch()
    private var timer: ClipboardMachine.Timer?
    /// One read runs at a time; a newer change waits, and replaces
    /// one already waiting.
    private var capture: Task<Void, Never>?
    /// Names the read in flight; an abandoned one's answer is dropped.
    private var readID = 0
    private var ticksReading = 0
    /// Reads still on a thread, abandoned ones included.
    private var readsOut = 0
    private var waiting: (change: ClipboardWatch.Change, date: Date)?
    private var ticksToSweep = 0
    private var sweep: Task<Void, Never>?
    private var hasFailed = false
    /// Names the run: what an earlier run still awaits is dropped.
    private var run = 0

    static let interval: TimeInterval = 0.5
    /// Ticks between two cleanups: a minute.
    static let sweepTicks = 120
    /// Ticks after which a read gives way to a newer copy: an app
    /// that hangs never answers for the data it promised.
    static let patienceTicks = 10
    /// Reads that may hang at once, each holding a thread.
    static let readsAtOnce = 4
    /// Looks at a copy that shows no types yet.
    static let looks = 5

    /// Whether a copy made on another device (Universal Clipboard)
    /// is recorded: the one switch for it.
    nonisolated static let recordsRemoteCopies = true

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
        case .absent: stop()
        case .corrupt, .newer:
            stop()
            status = .unavailable(.settings)
        case .loaded(let settings) where settings.isEnabled:
            await start(settings)
        case .loaded:
            stop()
            if file.vault.hasHistory { _ = await deleteHistory() }
        }
    }

    /// Opens the history and records from the next copy on. A repeat
    /// starts over, which is also the way back from unavailable: no
    /// timer asks a history that did not open again, since a locked
    /// keychain may put up a prompt each time. So a caller is a
    /// launch or an act of the user.
    func start(_ settings: ClipboardSettings) async {
        stop()
        self.settings = settings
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

    /// Stops recording and keeps the history.
    func stop() {
        run += 1
        readID += 1
        timer?.cancel()
        timer = nil
        capture = nil
        waiting = nil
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
        return await deleteHistory()
    }

    private func deleteHistory() async -> Bool {
        let gone = await store.deleteEverything()
        if !gone { onLog("clipboard: history not fully deleted") }
        return gone
    }

    /// Settings changed while recording; the next copy follows them.
    func apply(_ settings: ClipboardSettings) {
        self.settings = settings
        ticksToSweep = 0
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
            waiting = (change, machine.now())
        }
        abandonHungRead()
        readWaiting()
    }

    private func abandonHungRead() {
        guard capture != nil else { return }
        ticksReading += 1
        guard waiting != nil, ticksReading >= Self.patienceTicks
        else { return }
        readID += 1
        capture = nil
        noteFailure("an app did not hand over its copy")
    }

    private func readWaiting() {
        guard capture == nil, readsOut < Self.readsAtOnce,
            let (change, date) = waiting
        else { return }
        waiting = nil
        ticksReading = 0
        readsOut += 1
        readID += 1
        let id = readID
        let (pasteboard, settle) = (machine.pasteboard, machine.settle)
        let limit = settings.skipLargerThanBytes
        capture = Task { [weak self] in
            var reading = ClipboardPasteboard.Reading.empty
            for _ in 0..<Self.looks {
                // An app clears the pasteboard, then adds its data and
                // its markers, and only the clear moves the count.
                await settle()
                reading = await BlockingCall.run(qos: .utility) {
                    pasteboard.read(
                        at: change.count,
                        limit: limit,
                        takingRemote: Self.recordsRemoteCopies
                    )
                }
                guard case .empty = reading else { break }
            }
            guard let self else { return }
            self.readsOut -= 1
            guard id == self.readID else { return }
            await self.keep(reading, change, date: date)
            guard id == self.readID else { return }
            self.capture = nil
            self.readWaiting()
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
        case .copy(let content):
            let run = run
            let outcome = await store.record(
                ClipboardCopy(content, date: date, sourceApp: change.app),
                settings: settings
            )
            guard run == self.run else { return }
            switch outcome {
            case .recorded: refusal = nil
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
                try await store.cleanUp(now: now, settings: settings)
            } catch is ClipboardStore.NotOpen {
            } catch {
                guard let self, run == self.run else { return }
                self.noteFailure("a cleanup could not be written")
            }
        }
    }

    // MARK: Picking

    /// Puts an item on the pasteboard, which changes nothing in the
    /// history: the write is noted, so the next tick passes over it.
    /// False where its content is gone or the write failed.
    func pick(_ id: UUID) async throws -> Bool {
        guard let content = try await store.content(of: id)
        else { return false }
        let (count, wrote) = machine.pasteboard.write(content)
        watch.noteOwnWrite(count)
        return wrote
    }

    // MARK: Logging

    private func noteFailure(_ what: String) {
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
