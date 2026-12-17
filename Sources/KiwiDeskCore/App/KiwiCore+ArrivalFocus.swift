import Foundation

/// The arrival-focus verdict the fold reads (#3152): a quiet open's
/// window takes no focus (#3122, #3141), and a new window takes it
/// only where its app holds the keys, read through the one #1322
/// gate, whose sibling-process step asks LaunchServices: the one
/// arrival read that may, sibling apps only. KiwiDesk's own windows
/// always take it, since the GUI fronts them (#1281, #1414).
extension KiwiCore {
    func arrivalFocus(of window: ManagedWindow) -> ArrivalFocus {
        let now = wallClock()
        if let app = window.appRef.listKey,
            launchFollow.opensQuietly(app, at: now)
        {
            return .quiet(into: launchFollow.quietSpace(app, at: now))
        }
        return EventLoop.isOwnProcess(window.pid)
            || eventLoop.reportsFromActiveApp(window.pid)
            ? .foreground : .background
    }

    /// Counts a new window that took the focus as used (#3971): a
    /// launched app reports its first window's focus before KiwiDesk
    /// observes it, and no later report comes. An app can open
    /// several at once, so the app names the focused one, and the
    /// place in the order is the arrival's, not the answer's. Never
    /// for the boot scan or a Desktop switch's batch. Recency alone:
    /// the Desktop memory takes honored focus only (#1207).
    func stampArrivalFocus(pid: pid_t, effects: AppliedEffects) {
        guard effects.arrivedFocused, boot.reachedReady,
            !eventLoop.switchReads.applying
        else { return }
        let tick = state.reserveFocusTick()
        eventLoop.requestFocusedWindowID(pid: pid, arriving: true) {
            [weak self] focused in
            guard let self, let focused,
                self.state.windows[focused]?.pid == pid
            else { return }
            self.state.stampFocusRecency(focused, at: tick)
        }
    }

    /// Counts the window a launch follow went to as used (#3971): its
    /// app already had it focused, so the follow's raise may never
    /// be reported.
    func stampFollowedLaunch(_ followed: WindowID) {
        state.stampFocusRecency(followed)
    }
}
