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

    /// How long a moved window may still be listed where it was.
    var moveReapDelay: Duration {
        canDriveDesktops ? .milliseconds(400) : AppDesktopMove.settle
    }

    /// The same past a follow, whose pressed shortcut lands later
    /// (#3931).
    var followReapDelay: Duration {
        canDriveDesktops ? .milliseconds(700) : DesktopKeyPress.settle
    }

    /// Whether the route `window` would take moves other windows too.
    func moveTakesOtherWindows(_ window: WindowID, pid: pid_t) -> Bool {
        !canDriveDesktops && appHasOtherWindows(pid, than: window)
    }

    /// Whether `pid` has a window besides `window`, on any Desktop,
    /// minimized and hidden ones included. KiwiDesk itself always
    /// does: its bars are windows. A window minimized on a hidden
    /// Desktop before KiwiDesk started is missed, since the compositor
    /// lists it like an app's background tabs; so is one no record
    /// names while the app answers no AX read.
    func appHasOtherWindows(_ pid: pid_t, than window: WindowID) -> Bool {
        if pid == ProcessInfo.processInfo.processIdentifier { return true }
        let shadows = eventLoop.shadows
        func counts(_ id: WindowID) -> Bool {
            id != window && state.windows[id]?.isPopup != true
                && !shadows.judged(id, pid: pid)
        }
        if state.windows.all.contains(where: {
            $0.pid == pid && counts($0.id)
        }) {
            return true
        }
        // The ledger and the minimize record outlive their windows.
        let recorded =
            state.awayWindows.values.filter { $0.pid == pid }.map(\.id)
            + state.minimizeOrder.filter { $0.pid == pid }.map(\.id)
        if recorded.contains(where: {
            counts($0) && desktopMemory.readWindowSpace($0) != .gone
        }) {
            return true
        }
        let spaces = desktopMemory.readDesktops().spaces
        if let census = desktopMemory.readCensus(spaces),
            census.hosts.contains(where: { id, host in
                host.pid == pid && counts(id) && host.isUp
                    && census.isAway(id)
            })
        {
            return true
        }
        // Hidden with its app, or minimized here before KiwiDesk
        // started: AX still lists it, and no record names it.
        return desktopMemory.appMove.listed(pid).contains(where: counts)
    }
}
