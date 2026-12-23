import Foundation
import KiwiDeskCore

/// KiwiHub stands on every macOS Desktop, so one can switch under
/// it: the Desktops side then reads the desk again as the arriving
/// Desktop's windows come in (#4233).
extension JumpPanelController {
    /// `isUp`, not `isOpen`: a switch's reads can land before the
    /// panel's turn to come up, and it draws what was read first.
    func watchDesktops(_ model: JumpModel) {
        endDesktopWatch()
        var switched = false
        core.onDesktopsRead = { [weak self, weak model] in
            switched = true
            guard let self, let model, self.isUp else { return }
            model.refreshDesktops()
        }
        desktopSink = core.bus.addSink { [weak self, weak model] event, _ in
            guard let self, let model else { return }
            guard switched, Self.movesWindows(event), self.isUp
            else { return }
            model.refreshDesktops()
        }
    }

    func endDesktopWatch() {
        core.onDesktopsRead = {}
        guard let token = desktopSink else { return }
        core.bus.removeSink(token)
        desktopSink = nil
    }

    /// Whether `event` can move a window between lines.
    static func movesWindows(_ event: KiwiNotification) -> Bool {
        switch event {
        case .windowCreated, .windowDestroyed, .windowMovedToSpace,
            .spaceChange:
            true
        default:
            false
        }
    }
}
