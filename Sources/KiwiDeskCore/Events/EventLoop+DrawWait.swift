import ApplicationServices

/// The draw wait's two halves (#3828): `track` asks `awaitsDraw`,
/// and the core's poll runs `pollDrawWaits`. Split from
/// `EventLoop+Tracking.swift` for file size (§2).
extension EventLoop {
    /// Whether `track` holds back `id`: on the normal layer with
    /// bounds — the public list's, else SkyLight's — that draw at
    /// no size (`FloatDetection.drawsVisibly`). A window already
    /// waiting keeps waiting through any other pass; one whose
    /// wait ran out sits in `transientRetried` and is judged now.
    func awaitsDraw(
        _ id: WindowID,
        pid: pid_t,
        app: AppRef,
        layer: Int?,
        _ server: FloatDetection.WindowServerSnapshot
    ) -> Bool {
        guard layer == 0 else { return false }
        if drawWait.pending[id] != nil { return true }
        guard transientRetried[pid]?.contains(id) != true,
            !FloatDetection.drawsVisibly(
                bounds: server.bounds ?? drawWait.readBounds(id)
            )
        else { return false }
        let wasIdle = drawWait.pending.isEmpty
        drawWait.pending[id] = DrawWait.Entry(
            pid: pid,
            app: app,
            deadline: monotonicNow() + drawWait.cap
        )
        if wasIdle { drawWait.onArm() }
        return true
    }

    /// One poll of the waiting windows: SkyLight's level and bounds
    /// only, no AX message. A window settled on two identical reads
    /// — or past its cap, marked spent in `transientRetried` — is
    /// handed to its app's reconcile, whose `track` judges it.
    /// Returns whether any window still waits.
    func pollDrawWaits() -> Bool {
        let now = monotonicNow()
        var owed: [pid_t: AppRef] = [:]
        for (id, entry) in drawWait.pending {
            let reading = DrawWait.Reading(
                level: readLevel(id),
                bounds: drawWait.readBounds(id)
            )
            let expired = now >= entry.deadline
            guard expired || reading.settled && reading == entry.last
            else {
                drawWait.pending[id]?.last = reading
                continue
            }
            if expired {
                transientRetried[entry.pid, default: []].insert(id)
            }
            drawWait.pending[id] = nil
            owed[entry.pid] = entry.app
        }
        for (pid, app) in owed {
            reconcileOffMain(pid: pid, app: app)
        }
        return !drawWait.pending.isEmpty
    }

    /// Forgets `pid`'s waiting windows (`detach`).
    func forgetDrawWaits(pid: pid_t) {
        drawWait.pending = drawWait.pending.filter { $0.value.pid != pid }
    }
}
