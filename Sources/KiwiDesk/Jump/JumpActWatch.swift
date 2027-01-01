import AppKit
import KiwiDeskCore
import os

/// The machine half of ⌘Q, ⌘H, ⌘W and ⌘M for one panel (#3951,
/// #4528): the look again as an app goes, and the keyboard, which
/// macOS hands the next app when the front one quits or hides.
@MainActor
final class JumpActWatch {
    private var task: Task<Void, Never>?

    /// Looks every tenth of a second while an app has yet to answer,
    /// then every second while one is still there.
    func start(_ host: some JumpActHost) {
        end()
        task = Task { [weak host] in
            while !Task.isCancelled {
                guard let host, !host.leaving, !host.acts.isIdle
                else { return }
                let waiting = !host.acts.pending.isEmpty
                try? await Task.sleep(for: .milliseconds(waiting ? 100 : 1000))
                guard !Task.isCancelled else { return }
                host.settleActs()
            }
        }
    }

    func end() {
        task?.cancel()
        task = nil
    }

    /// Whether a lost keyboard is the act's doing, to be taken back:
    /// the next app coming forward as the front one goes (measured
    /// within 30 ms, macOS 27.3). A click elsewhere still closes, a
    /// trackpad tap too, whose button is up again by now.
    static func takesKeysBack(_ host: some JumpActHost) -> Bool {
        guard !host.leaving, NSEvent.pressedMouseButtons == 0,
            !clickedJustNow
        else { return false }
        let doors = host.actDoors
        let takes = host.acts.takesKeys(
            at: JumpActs.uptime(),
            ended: { doors.refusal(.quit, $0.target) == .notOpen }
        )
        if takes { jumpLog.log("KiwiDesk: an act takes the keys back") }
        return takes
    }

    private static var clickedJustNow: Bool {
        [CGEventType.leftMouseDown, .rightMouseDown].contains {
            CGEventSource.secondsSinceLastEventType(
                .combinedSessionState,
                eventType: $0
            ) < 0.3
        }
    }
}
