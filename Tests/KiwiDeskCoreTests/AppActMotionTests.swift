import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The user's own act in an app is not ambient motion (#2187): a
/// close that took the active Space's focus, or a window the
/// frontmost app opened, within a press's grace lays out at once
/// under a moving mouse. A background app's window and a close with
/// no press behind it still wait for the hand (#804).
@Suite("App act motion (#2187)", .serialized)
@MainActor
struct AppActMotionTests {
    @MainActor
    private final class Desk {
        typealias F = BootRestoreFixture
        let core: KiwiCore
        var pressAge: TimeInterval? = 0.1
        var frontmost: pid_t? = nil
        var issued: [WindowID] = []

        init() throws {
            let windows = (1...3).map {
                F.Window(
                    id: WindowID(UInt32($0)),
                    space: F.shown,
                    frame: CGRect(x: 0, y: 0, width: 10, height: 10)
                )
            }
            core = try #require(F.processA(windows))
            core.state.workspaces.focus(WindowID(1), in: F.shown)
            let gate = core.tiler.motionGate
            gate.schedule = { _, _ in }
            gate.onLog = { _ in }
            // The mouse is moving: an ambient pass is held.
            gate.quiescence.sinceMouseMoved = { 0 }
            core.launchFollow.pressAge = { [unowned self] in
                self.pressAge
            }
            core.frontmostPIDProvider = { [unowned self] in
                self.frontmost
            }
            core.tiler.applier.issued = { [unowned self] id, _ in
                self.issued.append(id)
            }
        }

        var owed: Bool { core.tiler.motionGate.owed != nil }

        func arrival(_ id: UInt32) -> ManagedWindow {
            F.managed(
                F.Window(
                    id: WindowID(id),
                    space: F.shown,
                    frame: CGRect(x: 0, y: 0, width: 10, height: 10)
                )
            )
        }
    }

    @Test("Closing the focused window right after a press lays out now")
    func focusedCloseRuns() throws {
        let desk = try Desk()
        desk.core.handle(.windowDestroyed(WindowID(1), wasMinimized: false))
        #expect(!desk.issued.isEmpty)
        #expect(!desk.owed)
    }

    @Test("A focused close with no press behind it waits for the hand")
    func unpressedCloseWaits() throws {
        let desk = try Desk()
        desk.pressAge = LaunchFollowIntent.pressGrace + 1
        desk.core.handle(.windowDestroyed(WindowID(1), wasMinimized: false))
        #expect(desk.issued.isEmpty)
        #expect(desk.owed)
    }

    @Test("Closing an unfocused window waits for the hand")
    func unfocusedCloseWaits() throws {
        let desk = try Desk()
        desk.core.handle(.windowDestroyed(WindowID(2), wasMinimized: false))
        #expect(desk.issued.isEmpty)
        #expect(desk.owed)
    }

    /// A Desktop switch is a press too, and its focused window's
    /// destroy can beat the switch notification: that removal is
    /// the switch's, not the app's.
    @Test("A focus lost to a Desktop departure waits for the hand")
    func eagerDepartureWaits() throws {
        let desk = try Desk()
        desk.core.eventLoop.eagerDepartureInFlight = (WindowID(1), 0)
        defer { desk.core.eventLoop.eagerDepartureInFlight = nil }
        desk.core.handle(.windowDestroyed(WindowID(1), wasMinimized: false))
        #expect(desk.issued.isEmpty)
        #expect(desk.owed)
    }

    @Test("A focused window that vanished with its Desktop is no act")
    func vanishedIsNoAct() throws {
        let desk = try Desk()
        var effects = AppliedEffects()
        effects.removedWindow = .init(
            app: nil,
            bundleID: nil,
            title: nil,
            pid: nil,
            isTransientOverlay: false,
            space: nil,
            focusLost: true,
            tiledSlot: nil
        )
        let gone = KiwiEvent.windowDestroyed(
            WindowID(1),
            wasMinimized: false
        )
        let act = { (reason: WindowGoneReason) in
            desk.core.appActPress(gone, effects: effects, reason: reason)
        }
        #expect(act(.closed) != nil)
        #expect(act(.vanished) == nil)
    }

    @Test("A window the frontmost app opens after a press lays out now")
    func frontmostOpenRuns() throws {
        let desk = try Desk()
        let window = desk.arrival(9)
        desk.frontmost = window.pid
        desk.core.handle(.windowCreated(window))
        #expect(desk.issued.contains(window.id))
        #expect(!desk.owed)
    }

    @Test("A background app's new window waits for the hand")
    func backgroundOpenWaits() throws {
        let desk = try Desk()
        let window = desk.arrival(9)
        desk.frontmost = window.pid + 1
        desk.core.handle(.windowCreated(window))
        #expect(desk.issued.isEmpty)
        #expect(desk.owed)
    }

    // One app's reconcile folds its windows into one pass (#4017,
    // V1-13); that pass still moves as the act it answers.

    @Test("A hide's folded pass after a press runs once, now")
    func foldedHideRunsOnceNow() throws {
        let desk = try Desk()
        let meter = WorkMeter(now: { 0 })
        desk.core.tiler.meter = meter
        desk.core.foldingResync(.reconcile) {
            desk.core.handle(.windowHidden(WindowID(1)))
            desk.core.handle(.windowHidden(WindowID(2)))
        }
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(desk.issued.contains(WindowID(3)))
        #expect(!desk.owed)
    }

    @Test("A hide's folded pass with no press waits for the hand")
    func foldedUnpressedHideWaits() throws {
        let desk = try Desk()
        desk.pressAge = LaunchFollowIntent.pressGrace + 1
        desk.core.foldingResync(.reconcile) {
            desk.core.handle(.windowHidden(WindowID(1)))
            desk.core.handle(.windowHidden(WindowID(2)))
        }
        #expect(desk.issued.isEmpty)
        #expect(desk.owed)
    }

    /// The focused window's close carries the press, whichever of the
    /// app's windows closes last (#4433).
    @Test("A quit after a press lays out once, now")
    func quitRunsOnceNow() throws {
        let desk = try Desk()
        for id in 1...2 {
            var window = try #require(
                desk.core.state.windows[WindowID(UInt32(id))]
            )
            window = ManagedWindow(
                id: window.id,
                pid: 900_501,
                appName: "Quits",
                frame: window.frame
            )
            desk.core.state.windows.upsert(window)
        }
        let meter = WorkMeter(now: { 0 })
        desk.core.tiler.meter = meter
        desk.core.quitApp(900_501)
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(desk.issued.contains(WindowID(3)))
        #expect(!desk.owed)
    }

    /// Held for the hand, the folded pass still names the window
    /// it opens with, as the per-event retile did.
    @Test("A folded background arrival's held pass names it")
    func foldedArrivalIsNamed() throws {
        let desk = try Desk()
        let window = desk.arrival(9)
        desk.frontmost = window.pid + 1
        desk.core.foldingResync(.reconcile) {
            desk.core.handle(.windowHidden(WindowID(2)))
            desk.core.handle(.windowCreated(window))
        }
        let owed = desk.core.tiler.motionGate.owed
        #expect(owed?.newlyCreatedWindow == window.id)
        #expect(desk.issued.isEmpty)
    }

    @Test("A folded launch after a press lays out once, now")
    func foldedFrontmostLaunchRunsNow() throws {
        let desk = try Desk()
        let meter = WorkMeter(now: { 0 })
        desk.core.tiler.meter = meter
        let first = desk.arrival(8)
        let newest = desk.arrival(9)
        desk.frontmost = first.pid
        desk.core.foldingResync(.reconcile) {
            desk.core.handle(.windowCreated(first))
            desk.core.handle(.windowCreated(newest))
        }
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(desk.issued.contains(newest.id))
        #expect(!desk.owed)
    }

    /// A reconcile applied inside a Desktop switch's re-sync is the
    /// switch's: its pass snaps past the hand (#804).
    @Test("A reconcile folded into a switch takes the switch's pass")
    func reconcileInsideSwitchSnaps() throws {
        let desk = try Desk()
        desk.pressAge = LaunchFollowIntent.pressGrace + 1
        desk.core.foldingResync(.desktopResync) {
            desk.core.foldingResync(.reconcile) {
                desk.core.handle(.windowHidden(WindowID(1)))
                desk.core.handle(.windowHidden(WindowID(2)))
            }
        }
        #expect(desk.issued.contains(WindowID(3)))
        #expect(!desk.owed)
    }
}
