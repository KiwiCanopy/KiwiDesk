import AppKit
import ApplicationServices
import Foundation

/// A window list read off the main actor for an event-driven
/// reconcile (#1930), and the tracked set taken as the read
/// STARTED. The list is up to one read old when the reconcile
/// applies it, so it speaks only for windows tracked across the
/// whole read.
struct PrefetchedWindows {
    let elements: [AXUIElement]
    /// The app's tracked ids when the read started.
    let trackedAtRead: Set<WindowID>
    /// Parallel to `elements`; empty where no window was read.
    var windows: [ListedWindow] = []
    var layers: [WindowID: Int] = [:]
    /// `OffMainReconcile.writes` when the read was asked.
    var writesAtRead = 0
    /// The app's policy and hidden state, read with the list
    /// (#1936); a nil `hidden` asks the main-actor seam.
    var policy: NSApplication.ActivationPolicy?
    var hidden: Bool?
    /// False where the read skipped a hidden app's list (#2027).
    var listRead = true
    /// When the read began, for `SwitchReconcile.appliedRead`.
    var readStarted: ContinuousClock.Instant?

    /// What was read of the `index`th listed window, if anything.
    func window(at index: Int) -> ListedWindow? {
        windows.indices.contains(index) ? windows[index] : nil
    }

    /// Whether the read found a standard window; nil where it read
    /// none, so the caller asks the elements.
    var listsStandardWindow: Bool? {
        windows.isEmpty
            ? nil : windows.contains(where: \.isStandardWindow)
    }

    /// The shadow traits read of each tracked window, and of each
    /// arrival the reconcile adopts.
    var traits: [WindowID: WindowTraits] {
        windows.reduce(into: [:]) { traits, window in
            if let id = window.id,
                let read = window.tracked?.traits
                    ?? window.arrival?.traits
            {
                traits[id] = read
            }
        }
    }

    /// Keeps the flight out of the sweep: a window tracked during
    /// the read stays live (the list predates it), and one that
    /// left during the read is not re-adopted from the list.
    func excuseFlight(
        tracked: Set<WindowID>,
        live: inout Set<WindowID>,
        appeared: inout [(element: AXUIElement, id: WindowID)]
    ) {
        live.formUnion(tracked.subtracting(trackedAtRead))
        let left = trackedAtRead.subtracting(tracked)
        guard !left.isEmpty else { return }
        live.subtract(left)
        appeared.removeAll { left.contains($0.id) }
    }
}

/// The off-main reconciles owed per app (#1930). One list read is
/// outstanding per app; what waits on it is owed by THAT read's
/// one reconcile, and a request landing mid-read is owed by the
/// read after it, since a read that began first cannot answer it.
struct OffMainReconcile {
    struct Read {
        /// Names the read, so a delivery from a read the loop no
        /// longer waits on — one from before a stop — pays nothing.
        let ticket: Int
        var then: [@MainActor () -> Void]
    }

    struct Debt {
        var app: AppRef
        var then: [@MainActor () -> Void]
        /// False once any request asked the bulk shape (#308): a
        /// tab switch parked behind a bulk read sweeps as a close
        /// and a create, the safe side of the false merge.
        var coalesceTabs = true
    }

    var reading: [pid_t: Read] = [:]
    var next: [pid_t: Debt] = [:]
    /// A Desktop switch's batch read (#2347).
    var switchBatch = SwitchReconcile()
    var departures = FlightDepartures()
    /// The list read's WindowServer layer per window; a test pins
    /// them.
    var readLayers: @Sendable (pid_t) -> (WindowID) -> Int? =
        FloatDetection.layerReader
    /// The list reader's `WindowFacts` door (#1883) — `track` and
    /// the recheck read theirs directly; a test hands a fabricated
    /// element a role through it.
    var readFacts: @Sendable (AXUIElement, Int?) -> WindowFacts = {
        WindowFacts.read($0, layer: $1)
    }
    /// When each app's last list read began.
    private(set) var readStarted: [pid_t: ContinuousClock.Instant] =
        [:]
    /// Outlives `dropDebts`, or a read from before a stop could
    /// carry the ticket of one asked after it.
    private var issued = 0
    /// What a main-actor read wrote of a window: its frame, or
    /// its detection (fullscreen state and float verdict).
    enum FreshValue: CaseIterable {
        case frame
        case detection
    }

    /// Per window and value, when a main-actor read last wrote it
    /// — fresher than any off-main reading begun before (#1933).
    private(set) var writes = 0
    private var lastWrite: [FreshValue: [WindowID: Int]] = [:]

    mutating func noteFreshWrite(
        _ id: WindowID,
        _ values: [FreshValue] = FreshValue.allCases
    ) {
        writes += 1
        for value in values { lastWrite[value, default: [:]][id] = writes }
    }

    /// Whether a main-actor read wrote `value` of `id` after `mark`.
    func wroteFresh(
        _ value: FreshValue,
        of id: WindowID,
        since mark: Int
    ) -> Bool {
        (lastWrite[value]?[id] ?? 0) > mark
    }

    mutating func startRead(
        pid: pid_t,
        then: [@MainActor () -> Void]
    ) -> Int {
        issued += 1
        reading[pid] = Read(ticket: issued, then: then)
        readStarted[pid] = .now
        return issued
    }

    /// Forgets what waits, at a stop; the counter stays.
    mutating func dropDebts() {
        reading = [:]
        next = [:]
        readStarted = [:]
        switchBatch.drop()
        departures.forgetAll()
    }
}

extension EventLoop {
    /// Reconciles `pid` with its window list read OFF the main
    /// actor, on the app's `AXReadCoalescer` lane (#1930): a slow
    /// app's list read held the main actor on every activation
    /// and focus change. `then` runs after a reconcile whose read
    /// began after this request, on the main actor. An app
    /// KiwiDesk does not observe is reconciled at once, which
    /// reads nothing of it. A `then` always runs, or is dropped
    /// with every debt by a stop — never alone: the boot drain's
    /// one chain rests on it (#1795).
    func reconcileOffMain(
        pid: pid_t,
        app: AppRef,
        coalesceTabs: Bool = true,
        then: (@MainActor () -> Void)? = nil
    ) {
        guard observers[pid] != nil else {
            reconcile(pid: pid, app: app, coalesceTabs: coalesceTabs)
            then?()
            return
        }
        let owed = then.map { [$0] } ?? []
        guard offMain.reading[pid] == nil else {
            offMain.next[pid, default: .init(app: app, then: [])]
                .then += owed
            offMain.next[pid]?.app = app
            if !coalesceTabs { offMain.next[pid]?.coalesceTabs = false }
            return
        }
        readWindowList(
            pid: pid,
            app: app,
            coalesceTabs: coalesceTabs,
            then: owed
        )
    }

    /// Runs `then` once tracking is settled by a read begun after
    /// `event`: the one parked behind a read in flight, else that
    /// read; at once when the app's last read began after `event`
    /// and has landed; else after a fresh one.
    func afterPendingReconcile(
        pid: pid_t,
        app: AppRef,
        since event: ContinuousClock.Instant,
        then: @escaping @MainActor () -> Void
    ) {
        if offMain.next[pid] != nil {
            offMain.next[pid]?.then.append(then)
        } else if offMain.reading[pid] != nil {
            offMain.reading[pid]?.then.append(then)
        } else if let started = offMain.readStarted[pid],
            started >= event
        {
            then()
        } else {
            reconcileOffMain(pid: pid, app: app, then: then)
        }
    }

    /// A hidden app's list is skipped, since only the hide drop
    /// can apply it, unless `listsWhenHidden` (#2027).
    private func readWindowList(
        pid: pid_t,
        app: AppRef,
        coalesceTabs: Bool,
        listsWhenHidden: Bool = false,
        then: [@MainActor () -> Void]
    ) {
        let ticket = offMain.startRead(pid: pid, then: then)
        let tracked = Set(elements[pid]?.keys ?? [:].keys)
        let writesAtRead = offMain.writes
        let read = windowListRead(
            pid: pid,
            app: app,
            tracked: tracked,
            listsWhenHidden: listsWhenHidden
        )
        let started = ContinuousClock.now
        axReads.requestWindows(pid: pid, read: read) {
            [weak self] reading in
            self?.applyWindowList(
                reading,
                pid: pid,
                app: app,
                coalesceTabs: coalesceTabs,
                tracked: tracked,
                writesAtRead: writesAtRead,
                started: started,
                ticket: ticket
            )
        }
    }

    private func applyWindowList(
        _ reading: WindowListReading,
        pid: pid_t,
        app: AppRef,
        coalesceTabs: Bool,
        tracked: Set<WindowID>,
        writesAtRead: Int,
        started: ContinuousClock.Instant,
        ticket: Int
    ) {
        // An app the switch's batch awaits applies in its fold
        // (#2347), in read order with the batch's own reading.
        if switchReads.holdsApply(pid) {
            switchReads.held.append(
                .init(start: reading.readStarted ?? started) {
                    [weak self] in
                    self?.applyWindowList(
                        reading,
                        pid: pid,
                        app: app,
                        coalesceTabs: coalesceTabs,
                        tracked: tracked,
                        writesAtRead: writesAtRead,
                        started: started,
                        ticket: ticket
                    )
                }
            )
            return
        }
        guard offMain.reading[pid]?.ticket == ticket else { return }
        var owed = offMain.reading.removeValue(forKey: pid)?.then ?? []
        var debt = offMain.next.removeValue(forKey: pid)
        // Held for a switch's fold behind a newer reading of the
        // app, it settles what waits on it and sweeps nothing.
        let stale =
            switchReads.applying
            && switchReads.answeredSince(pid, reading.readStarted ?? started)
        // One app's windows land as one pass, not one each
        // (#4017, V1-13); a switch's fold already holds it.
        var answered = stale
        if !stale {
            foldsResync(.reconcile) {
                answered = reconcile(
                    pid: pid,
                    app: app,
                    coalesceTabs: coalesceTabs,
                    prefetched: PrefetchedWindows(
                        elements: reading.elements,
                        trackedAtRead: tracked,
                        windows: reading.windows,
                        layers: reading.layers,
                        writesAtRead: writesAtRead,
                        policy: reading.policy,
                        hidden: reading.hidden,
                        listRead: reading.listRead,
                        readStarted: reading.readStarted ?? started
                    )
                )
            }
        }
        // A skipped list met an unhide: what waited is owed by a
        // read that lists, the parked one or a fresh one (#2027).
        if !answered {
            if let parked = debt {
                debt?.then = owed + parked.then
            } else {
                readWindowList(
                    pid: pid,
                    app: app,
                    coalesceTabs: coalesceTabs,
                    listsWhenHidden: true,
                    then: owed
                )
            }
            owed = []
        }
        // The next read starts before the owed run, so a `then`
        // asking again joins the read after it.
        if let debt {
            reconcileOffMain(
                pid: pid,
                app: debt.app,
                coalesceTabs: debt.coalesceTabs
            )
            if offMain.reading[pid] != nil {
                offMain.reading[pid]?.then += debt.then
            } else {
                for then in debt.then { then() }
            }
        }
        for then in owed { then() }
    }
}
