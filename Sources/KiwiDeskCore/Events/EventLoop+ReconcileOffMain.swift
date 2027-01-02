import ApplicationServices
import Foundation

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
        // Float rules changed during the read, and the parked read
        // judges by the new ones: adopting from this one would read
        // every new window live on the main actor.
        let outdated = debt != nil && writesAtRead < offMain.rulesWrite
        // One app's windows land as one pass, not one each
        // (#4017, V1-13); a switch's fold already holds it.
        var answered = stale
        if !stale, !outdated {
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
        // A skipped list met an unhide, or was outdated: what waited
        // is owed by a read that lists, the parked one or a fresh
        // one (#2027).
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
