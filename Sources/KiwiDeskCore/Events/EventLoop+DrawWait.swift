import ApplicationServices

/// The draw wait's two halves (#3828): `track` asks `awaitsDraw`,
/// and the core's poll runs `pollDrawWaits`; both judge a window
/// through `drawnBounds`. Split from `EventLoop+Tracking.swift`
/// for file size (§2).
extension EventLoop {
    /// The bounds the wait judges by: the public list's, else
    /// SkyLight's. Nil when neither holds the window.
    func drawnBounds(
        _ id: WindowID,
        _ server: FloatDetection.WindowServerSnapshot
    ) -> CGRect? {
        server.bounds ?? drawWait.readBounds(id)
    }

    /// Whether `track` holds back `id`: on the normal layer at
    /// bounds that draw at no size (`FloatDetection.drawsVisibly`)
    /// and inside its cap. A risen or drawn window leaves the
    /// wait; one past its cap is judged now and keeps its entry.
    func awaitsDraw(
        _ id: WindowID,
        pid: pid_t,
        app: AppRef,
        layer: Int?,
        _ server: FloatDetection.WindowServerSnapshot
    ) -> Bool {
        let drawn = FloatDetection.drawsVisibly(
            bounds: drawnBounds(id, server)
        )
        guard layer == 0, !drawn else {
            drawWait.pending[id] = nil
            return false
        }
        if let entry = drawWait.pending[id] {
            guard monotonicNow() < entry.deadline else { return false }
            if entry.polling { return true }
        }
        let wasIdle = !drawWait.isPolling
        drawWait.pending[id] = DrawWait.Entry(
            pid: pid,
            app: app,
            deadline: drawWait.pending[id]?.deadline
                ?? monotonicNow() + drawWait.cap
        )
        if wasIdle { drawWait.onArm() }
        return true
    }

    /// One poll of the waiting windows: WindowServer reads only, no
    /// AX message. A window risen or drawn leaves the wait, one past
    /// its cap keeps its spent entry, and either is handed to its
    /// app's reconcile, whose `track` judges it; one neither list
    /// holds any more is forgotten.
    /// Returns whether any window is still polled.
    func pollDrawWaits() -> Bool {
        let now = monotonicNow()
        var owed: [pid_t: AppRef] = [:]
        for (id, entry) in drawWait.pending where entry.polling {
            let server = readServer(id)
            guard let bounds = drawnBounds(id, server) else {
                drawWait.pending[id] = nil
                continue
            }
            let layer = readLevel(id) ?? server.layer ?? 0
            if layer != 0 || FloatDetection.drawsVisibly(bounds: bounds) {
                drawWait.pending[id] = nil
            } else if now >= entry.deadline {
                drawWait.pending[id]?.polling = false
            } else {
                continue
            }
            owed[entry.pid] = entry.app
        }
        for (pid, app) in owed {
            reconcileOffMain(pid: pid, app: app)
        }
        return drawWait.isPolling
    }

    /// Forgets `pid`'s waiting windows (`detach`).
    func forgetDrawWaits(pid: pid_t) {
        drawWait.pending = drawWait.pending.filter { $0.value.pid != pid }
    }
}
