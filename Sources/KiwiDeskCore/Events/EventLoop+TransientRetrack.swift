import ApplicationServices

/// The one-shot re-track ledger (#675): a window a transient
/// filter in `track` dropped is asked once more. Split from
/// `EventLoop+Tracking.swift` for file size (§2).
extension EventLoop {
    /// Ids beyond this stop scheduling re-tracks for their app
    /// until it detaches — an overlay-minting app then degrades
    /// to the sweep and incidental reconciles instead of growing
    /// the ledger for the session (#675 review).
    static let transientRetryCap = 64

    /// Queues one delayed re-track for a window a transient
    /// filter dropped (#675). Mid-launch (a Dock-stack zoom, a
    /// fade-in) a window can read unbacked or alpha-0 once, and
    /// both filters return with no retry — the only healing pass
    /// was whatever reconcile happened to come, which for a
    /// fresh launch may be none. One retry per window id until it
    /// is adopted, so a permanent invisible helper (#309) re-drops
    /// once on the retry and then stays quiet, while a reused
    /// overlay's next order-in is asked again (#3443); the ledger
    /// clears with its app (`detach`) and is capped per app. The
    /// wire fires only when the queue was empty: later drops ride
    /// the already armed one-shot instead of pushing its deadline
    /// back with every reschedule.
    /// Returns whether it queued the re-track.
    @discardableResult
    func markTransientDrop(pid: pid_t, id: WindowID) -> Bool {
        guard
            transientRetried[pid, default: []].count
                < Self.transientRetryCap,
            transientRetried[pid, default: []]
                .insert(id).inserted
        else { return false }
        queueRetrack(pid: pid)
        return true
    }

    /// Whether `track` holds back a window listed on the normal
    /// layer at no drawable size (#3828): Telegram's menu lists at
    /// 0x0 on layer 0 before it rises to the screen-saver level. It
    /// waits for its one re-track, and every pass before that drops
    /// it again; the re-track's own pass adopts what still draws at
    /// no size, as BetterDisplay's helper does (#2840). A full
    /// ledger queues nothing, so the window is adopted at once.
    func awaitsDraw(
        _ id: WindowID,
        pid: pid_t,
        layer: Int?,
        _ server: FloatDetection.WindowServerSnapshot
    ) -> Bool {
        guard layer == 0,
            !FloatDetection.drawsVisibly(bounds: server.bounds)
        else { return false }
        if transientRetried[pid]?.contains(id) == true {
            return pendingRetrack.contains(pid)
        }
        return markTransientDrop(pid: pid, id: id)
    }

    /// Forgets a spent re-track once the app no longer lists its
    /// window, so an app minting an id per menu never fills the
    /// cap (#3828). `listed` is a whole list read, minimized
    /// windows included.
    func pruneTransientRetried(pid: pid_t, listed: Set<WindowID>) {
        transientRetried[pid]?.formIntersection(listed)
    }

    /// Queues `pid` for the scheduled re-track — the transient
    /// ledger's one arm, and a shadow candidate's, which re-asks
    /// until its host lists outside that ledger (#1785).
    func queueRetrack(pid: pid_t) {
        let wasIdle = pendingRetrack.isEmpty
        pendingRetrack.insert(pid)
        if wasIdle {
            onTransientDrop()
        }
    }

    /// Hands the pids owed a re-track to the scheduled task and
    /// clears the queue (#675).
    func drainPendingRetrack() -> Set<pid_t> {
        let pids = pendingRetrack
        pendingRetrack = []
        return pids
    }
}
