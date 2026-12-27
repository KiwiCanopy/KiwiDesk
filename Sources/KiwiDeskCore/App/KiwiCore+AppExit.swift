import Foundation

/// What an app's exit owes the windows that already left
/// (`StateCoordinator.goneAtExit`). Its live ones the event loop
/// closed ahead of it (`EventLoop.retireExited`, #4002).
extension KiwiCore {
    /// The app's exit ends its departed windows (the state fold) and
    /// what named them (#1146, #3988).
    func retireAwayDebts(ofExitedApp pid: pid_t) {
        for departed in state.goneAtExit(of: pid) {
            retireAwayDebts(of: departed.id)
        }
    }

    /// Names the app of a `vanished` window the away ledger holds no
    /// entry for — a transient overlay, or any window where SkyLight
    /// cannot answer — so its app's exit reaches it too (#4046).
    func recordUnledgeredOwner(
        _ id: WindowID,
        removed: AppliedEffects.RemovedWindow?
    ) {
        guard state.awayWindows[id] == nil, let removed,
            let pid = removed.pid
        else { return }
        state.departedOwners[id] = .init(
            pid: pid,
            app: removed.app ?? "",
            bundleID: removed.bundleID,
            kind: .vanished
        )
    }

    /// Reports each window the exit fold ended as `closed`: it left
    /// as `hidden`, `vanished` or `minimized`, and cannot come back
    /// (#4046).
    func reportClosedAtExit(_ effects: AppliedEffects) {
        for departed in effects.closedAtExit {
            paySizesLeft(by: departed.id, seenOn: nil)
            if let left = departed.pocketedFrom { endEmptySizes(of: left) }
            if let space = departed.space {
                // The rows its going leaves (#4236).
                if let desktop = departed.desktop {
                    endEmptySizes(SizeCheck(space: space, desktop: desktop))
                } else {
                    endEmptySizes(of: space)
                }
            }
            emitWindowDestroyed(
                departed.id,
                app: departed.app,
                bundleID: departed.bundleID,
                space: departed.space,
                reason: .closed
            )
        }
    }
}
