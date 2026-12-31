import AppKit
import Testing

@testable import KiwiDeskCore

/// `onScreensRest` closes the Space overview, whose pictures must not
/// outlive a lock (#4528).
@Suite("The screens rest (#4528)")
@MainActor
struct ScreensRestTests {
    @Test("a sleep and a lock both say so, restoring or not")
    func bothSay() {
        for enabled in [true, false] {
            let manager = SleepWakeManager()
            manager.onLog = { _ in }
            manager.isEnabled = enabled
            manager.captureState = { nil }
            var rests = 0
            manager.onScreensRest = { rests += 1 }
            manager.systemWillRest(.direct)
            #expect(rests == 1, "enabled \(enabled)")
        }
    }

    @Test("the displays sleeping alone say so, and capture no state")
    func displaySleep() {
        let manager = SleepWakeManager()
        manager.onLog = { _ in }
        var captures = 0
        manager.captureState = {
            captures += 1
            return nil
        }
        var rests = 0
        manager.onScreensRest = { rests += 1 }
        manager.start()
        defer { manager.stop() }
        NSWorkspace.shared.notificationCenter.post(
            name: NSWorkspace.screensDidSleepNotification,
            object: nil
        )
        #expect(rests == 1)
        #expect(captures == 0)
    }
}
