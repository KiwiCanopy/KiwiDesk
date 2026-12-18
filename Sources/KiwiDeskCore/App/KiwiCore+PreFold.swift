import CoreGraphics
import Foundation

/// The reads `KiwiCore.handle` must take BEFORE `state.apply`
/// folds an event in — split from `KiwiCore+Events.swift`
/// (350-line ceiling). Each is a snapshot of state the fold is
/// about to overwrite or remove, threaded into the arm that
/// consumes it.
extension KiwiCore {
    /// The frame before a move/resize folds in — the drag
    /// coordinator anchors a gesture's start on it (#933).
    func preEventFrame(of event: KiwiEvent) -> CGRect? {
        switch event {
        case .windowMoved(let id, _),
            .windowResized(let id, _):
            return state.windows[id]?.frame
        default:
            return nil
        }
    }

    /// The gone window's owner before a destroy/hide folds in:
    /// the gone-path forget parks the size-bound ledger under
    /// it (#1049), and after `state.apply` the window is no
    /// longer readable.
    func goneWindowPID(of event: KiwiEvent) -> pid_t? {
        switch event {
        case .windowDestroyed(let id, _),
            .windowHidden(let id):
            return state.windows[id]?.pid
        default:
            return nil
        }
    }

    /// An exiting app, read before the fold drops its windows:
    /// its away and hidden windows are gone for good (#1146,
    /// #3988), and each window
    /// it took is a close on the logout rollback's ledger (#1385)
    /// — an exit is no hide and no Desktop departure.
    func prepareAppExit(_ pid: pid_t) {
        flushHeldArrivals(ofExitedApp: pid)  // #2630
        retireAwayDebts(ofExitedApp: pid)
        BarIconCache.forget(pid: pid)
        desktopYield.exitingFocus = focusedWindowID.flatMap {
            state.windows[$0]?.pid == pid ? pid : nil
        }
        for window in state.windows.windows(pid: pid) {
            crash.noteDeparture(closed: true)
            forgetBspSplits(of: window.id)  // an exit is a close (#3672)
        }
    }
}
