import Foundation

/// How a window reaches another Desktop: over the bridge, else as the
/// one window of its app (#3943).
extension KiwiCore {
    /// Whether KiwiDesk can move a window to another Desktop by either
    /// route. A carry, a hop and a stamp ask `canDriveDesktops`.
    public var canMoveToDesktops: Bool {
        canDriveDesktops || desktopMemory.appMove.isAvailable()
    }

    /// Why no window of a busy app moves without the bridge, the CLI
    /// half of `WindowActionRefusal.onlySingleWindowApps`.
    nonisolated static let singleWindowAppsOnly =
        "Only apps with one window can move to another Desktop"

    /// Sends `window` to the Desktop `space`, once the caller asked
    /// `moveTakesOtherWindows`; true where macOS took the call.
    /// Performed is not applied: the arrival or the caller's reap
    /// verifies it.
    func sendToDesktop(
        _ window: WindowID,
        pid: pid_t?,
        to space: SkyLight.SpaceID
    ) -> Bool {
        // Asked first: on 27.3 the refused move still reports that it
        // performed (#3931).
        if canDriveDesktops {
            return WMBridge.moveWindows([window], to: space)
        }
        guard let pid else { return false }
        return desktopMemory.appMove.move(pid, to: space)
    }

    /// Whether the route `window` would take moves other windows too.
    func moveTakesOtherWindows(_ window: WindowID, pid: pid_t) -> Bool {
        !canDriveDesktops && appHasOtherWindows(pid, than: window)
    }

    /// Whether `pid` has a window besides `window`, on any Desktop,
    /// minimized ones included. KiwiDesk itself always does: its bars
    /// are windows. A window minimized on a hidden Desktop before
    /// KiwiDesk started is missed, since the compositor lists it like
    /// an app's background tabs.
    func appHasOtherWindows(_ pid: pid_t, than window: WindowID) -> Bool {
        if pid == ProcessInfo.processInfo.processIdentifier { return true }
        let tracked = state.windows.all.contains {
            $0.pid == pid && $0.id != window && !$0.isTransientOverlay
        }
        if tracked { return true }
        // A ledger entry outlives its window until a census prunes it.
        let away = state.awayWindows.values.contains {
            $0.pid == pid && $0.id != window
                && desktopMemory.readWindowSpace($0.id) != .gone
        }
        if away { return true }
        let known = jump.knownWindows()
        let minimized = state.minimizeOrder.contains {
            $0.pid == pid && $0.id != window
                && known?.contains($0.id) != false
        }
        if minimized { return true }
        let spaces = desktopMemory.readDesktops().spaces
        if let census = desktopMemory.readCensus(spaces),
            census.hosts.contains(where: { id, host in
                host.pid == pid && id != window && host.isUp
                    && census.isAway(id)
            })
        {
            return true
        }
        // Minimized here before KiwiDesk started.
        return openOrFocus.census(pid).minimized.contains { $0 != window }
    }
}
