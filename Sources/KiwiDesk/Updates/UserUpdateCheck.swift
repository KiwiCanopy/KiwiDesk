import AppKit
import KiwiDeskCore

extension AppUpdating {
    /// The user's own check: the quick menu's row and
    /// `check_for_updates` (#4185). The channel is read from
    /// `updates`, its one owner. A test passes an `activate` that
    /// leaves the runner in the back.
    func userCheck(
        activate: () -> Void = { NSApp.activate() }
    ) -> UpdateCheckAnswer {
        switch updates.state {
        case .managed(let manager): return .managed(by: manager)
        case .unavailable: return .unavailable
        default: return startUserCheck(activate: activate)
        }
    }
}

/// The order a check's steps take, and which one acted (#4185):
/// what the reply names is what the channel did.
enum UpdateCheckSteps {
    static func run(
        canStart: Bool,
        activate: () -> Void,
        dropParked: () -> Bool,
        front: () -> Bool,
        start: () -> Void
    ) -> UpdateCheckAnswer {
        // A busy channel shows nothing new, so it takes no focus.
        guard canStart else { return front() ? .fronted : .busy }
        activate()
        if dropParked() { return .started }
        if front() { return .fronted }
        start()
        return .started
    }
}
