import Foundation
import KiwiDeskCore

/// KiwiHub stands on every macOS Desktop, so one can switch under
/// it: the Desktops side then reads the desk again as the arriving
/// Desktop's windows come in (#4233).
extension JumpPanelController {
    func watchDesktops(_ model: JumpModel) {
        endDesktopWatch()
        var switched = false
        desktopSink = core.bus.addSink { [weak self, weak model] event, _ in
            guard let self, let model else { return }
            if event == .desktopChange { switched = true }
            guard switched, Self.movesWindows(event), self.isOpen
            else { return }
            model.refreshDesktops()
        }
    }

    func endDesktopWatch() {
        guard let token = desktopSink else { return }
        core.bus.removeSink(token)
        desktopSink = nil
    }

    /// Whether `event` can move a window between lines.
    static func movesWindows(_ event: KiwiNotification) -> Bool {
        switch event {
        case .windowCreated, .windowDestroyed, .windowMovedToSpace,
            .spaceChange, .desktopChange:
            true
        default:
            false
        }
    }
}
