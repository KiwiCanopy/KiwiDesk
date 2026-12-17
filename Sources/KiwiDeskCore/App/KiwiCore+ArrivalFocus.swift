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

    /// Stamps a new window that took the focus as it arrived (#3971):
    /// a launched app reports its first window's focus before KiwiDesk
    /// observes it, and no later report comes. Never for the boot
    /// scan or a Desktop switch's batch, which find windows the user
    /// did not just open.
    func stampArrivalFocus(_ arrived: WindowID, effects: AppliedEffects) {
        guard effects.arrivedFocused, boot.reachedReady,
            !eventLoop.switchReads.applying
        else { return }
        state.stampFocusRecency(arrived)
    }
}
