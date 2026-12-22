import AppKit
import KiwiDeskCore

extension AppUpdating {
    /// The user's own check: the quick menu's row and
    /// `check_for_updates` (#4185). The channel is read from
    /// `updates`, its one owner; a Sparkle copy that cannot start a
    /// check brings its open update window forward instead. A test
    /// passes an `activate` that leaves the runner in the back.
    func userCheck(
        activate: () -> Void = { NSApp.activate() }
    ) -> UpdateCheckAnswer {
        switch updates.state {
        case .managed(let manager): return .managed(by: manager)
        case .unavailable: return .unavailable
        default: break
        }
        guard canCheckForUpdates else {
            return frontOpenUpdateWindow() ? .fronted : .busy
        }
        activate()
        checkForUpdates()
        return .started
    }

    func frontOpenUpdateWindow() -> Bool { false }
}
