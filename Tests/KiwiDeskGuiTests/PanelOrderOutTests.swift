import AppKit
import Testing

@testable import KiwiDesk

/// What waits for a key panel to be gone, a clipboard paste above
/// all, runs once and only after the order-out (#4167).
@Suite("A panel's order-out")
@MainActor
struct PanelOrderOutTests {
    private final class Panel: NSPanel {
        var log: [String] = []
        override func orderOut(_ sender: Any?) { log.append("out") }
    }

    private func panel() -> Panel {
        let panel = Panel(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        panel.isReleasedWhenClosed = false
        return panel
    }

    @Test("it tells once, after the panel is out", arguments: [0, 0.02])
    func tellsAfter(hold: TimeInterval) async {
        let panel = panel()
        let presence = PanelPresence(reduceMotion: true)
        // A second call would resume twice, which traps.
        await withCheckedContinuation { gone in
            presence.onOrderOut = {
                panel.log.append("told")
                gone.resume()
            }
            presence.fadeOut(panel, holdUnseen: hold) { _ in true }
            #expect(panel.log.isEmpty)
        }
        #expect(panel.log == ["out", "told"])
    }

    @Test("a later opening that took the panel hears nothing")
    func takenOver() async throws {
        // Taken over ahead of the order-out, then during the hold.
        for asks in [1, 2] {
            let panel = panel()
            let presence = PanelPresence(reduceMotion: true)
            presence.onOrderOut = { panel.log.append("told") }
            var asked = 0
            presence.fadeOut(panel, holdUnseen: 0.02) { _ in
                asked += 1
                return asked != asks
            }
            // Bounded, so a fade that never asks reds, not hangs.
            for _ in 0..<200 where asked < asks && panel.log.isEmpty {
                try await Task.sleep(for: .milliseconds(10))
            }
            #expect(asked == asks)
            #expect(panel.log.isEmpty)
        }
    }
}
