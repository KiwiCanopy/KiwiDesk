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
        /// `init.lua` failed at the launch, so the limits and the
        /// skipped apps it sets are not known.
        case config
    }

    /// Whether the user has the feature on. `status` cannot say it:
    /// a lost Accessibility grant stops a feature that is on.
    var isOn = false {
        didSet {
            guard isOn != oldValue else { return }
            onSwitch()
            onChange()
        }
    }
    var status = Status.off {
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
    /// The list, the settings, `status` or `refusal` changed. It says
    /// no more, so
    /// nothing copied travels with it; a reader asks again. The GUI's
    /// one slot (`onClipboardChange`): Core takes no part in it.
    var onChange: @MainActor () -> Void = {}
    /// `isOn` changed: Core's own part in it, the side's shortcuts.
    var onSwitch: @MainActor () -> Void = {}
    var search = ClipboardSearch()
    /// KiwiHub's side while it is open (`enter`, `leave`), numbered
    /// so that nothing asked for by an earlier one keeps a text.
    var session: Int?
    var sessions = 0
    /// The last side's cleaning up.
    var closing: Task<Void, Never>?

    /// What the file holds; `settings` is what is in force.
    var stored = ClipboardSettings()
    /// Whether `stored` came from the file in this run, read or
    /// written: false, it is only the defaults, and storing it could
    /// delete what a longer time or a larger limit kept.
    var knowsStored = false
    /// The user turned it off and the full disk took no "off"; ask
    /// `isOffOwed`.
    var owesOff = false
    var loads = ClipboardOverrideLoads()
    /// The Lua code that runs a verb right now, nil where none does:
    /// the command line, an AI app or KiwiDesk itself.
    var luaOrigin: LuaOrigin?
    /// Deletes of the whole history under way.
    var deletes = 0
    var isDeleting: Bool { deletes > 0 }
    /// How the newest clear went, nil before one and once the history
    /// is deleted; `clears` names it.
    var lastClear: ClipboardClearOutcome?
    var clears = 0
    /// Whether KiwiDesk manages windows, between `launch` and
    /// `shutDown`: nothing opens outside it.
    var isLive = false
    var watch = ClipboardWatch()
    var timer: ClipboardMachine.Timer?
    var turn = ClipboardReadTurn()
    /// The read that counts, for a test to await.
    var capture: Task<Void, Never>?
    var ticksToSweep = 0
    private var sweep: Task<Void, Never>?
    var hasFailed = false
    /// Names the run: what an earlier run still awaits is dropped.
    var run = 0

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

    // MARK: Recording

    func sighting() -> ClipboardWatch.Sighting {
        ClipboardWatch.Sighting(
            count: machine.pasteboard.changeCount,
            app: machine.frontApp(),
            isSecure: machine.isSecureInput()
        )
    }

    func tick() {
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
                let isFull = try await store.favoritesFill(
                    settings.historyLimitBytes
                )
                guard let self, run == self.run, isFull,
                    self.settings == settings
                else { return }
                // Said before a copy is lost to it.
                self.refusal = .favoritesFillLimit
            } catch is ClipboardStore.NotOpen {
            } catch {
                let left = error as? ClipboardStore.Incomplete
                if left?.changed == true { self?.onChange() }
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
