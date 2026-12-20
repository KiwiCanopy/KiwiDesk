import ApplicationServices
import Foundation

@testable import KiwiDeskCore

extension KiwiCore {
    /// `pid` quits through the event loop's own door (#4002): every
    /// window state tracks for it is registered first, so each closes
    /// ahead of `.appTerminated`, as in production. A fold of that
    /// event alone is an order production never sends.
    func quitApp(_ pid: pid_t) {
        for window in state.windows.windows(pid: pid) {
            eventLoop.elements[pid, default: [:]][window.id] =
                AXUIElementCreateApplication(pid)
        }
        eventLoop.appTerminated(pid: pid)
    }
}
