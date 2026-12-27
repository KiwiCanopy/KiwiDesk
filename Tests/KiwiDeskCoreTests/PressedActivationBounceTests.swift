import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Two windows of two apps in an active Scrolling Space, `other`
/// focused, and `target` placed by the pan a moment ago — the
/// state a Dock click lands in right after a switch (#3905).
@MainActor
private func makeFixture() -> (
    core: KiwiCore, target: WindowID, other: WindowID
) {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-pressed-activation-\(UUID().uuidString)"
        )
    let core = makeTestCore(configDirectory: directory)
    core.tiler.visibleBounds = { _ in
        CGRect(x: 0, y: 25, width: 1440, height: 875)
    }
    for id in 1...2 {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(id)),
                    pid: pid_t(900_000 + id),
                    appName: "App\(id)",
                    frame: CGRect(
                        x: 500 * CGFloat(id - 1),
                        y: 0,
                        width: 400,
                        height: 300
                    )
                )
            )
        )
    }
    let target = WindowID(1)
    let other = WindowID(2)
    let space = core.state.workspaces.space(of: target)!
    _ = core.execute(
        "set_mode",
        args: [.string(space.raw), .string("scrolling")]
    )
    core.tiler.placements.forgetAll()
    core.tiler.placements.stamp(
        target,
        target: CGRect(x: 800, y: 100, width: 400, height: 300)
    )
    core.state.workspaces.focus(other, in: space)
    core.wallClock = { Date(timeIntervalSince1970: 1_000) }
    return (core, target, other)
}

@MainActor
private func activate(_ core: KiwiCore, _ pid: pid_t) {
    core.noteAppActivation(
        AppActivation(pid: pid, bundleID: nil, launchedAt: nil)
    )
}

@MainActor
private func advance(_ core: KiwiCore, by seconds: TimeInterval) {
    let now = core.wallClock().addingTimeInterval(seconds)
    core.wallClock = { now }
}

/// The fixture's apps: pids no process holds (tests-machine.md).
private let targetPid: pid_t = 900_001
private let otherPid: pid_t = 900_002

/// A press on no managed window: the Dock, below every tile.
private let dockPoint = CGPoint(x: 700, y: 890)

/// A Dock click is a press that reaches no window, so the #1161
/// click escape never saw it, and its report inside the echo
/// window of a pan was bounced (#3905). The press's activation is
/// the user's pick; an app grabbing the focus with no press, or
/// after another app took the press, is still the bounce.
@Suite("A press-caused activation is no placement bounce (#3905)")
@MainActor
struct PressedActivationBounceTests {
    @Test("A Dock click's report inside the echo window is honored")
    func dockClickIsHonored() {
        let (core, target, _) = makeFixture()
        core.stampLeftClick(at: dockPoint)
        advance(core, by: 0.3)
        activate(core, targetPid)
        advance(core, by: 0.1)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == target)
    }

    @Test("A clickless grab inside the echo window is still distrusted")
    func clicklessGrabIsDistrusted() {
        let (core, target, other) = makeFixture()
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    /// The emulator answering a pan the user started with a Dock
    /// click on another app: that app's activation took the press.
    @Test("A grab after another app took the press is distrusted")
    func pressTakenByAnotherApp() {
        let (core, target, other) = makeFixture()
        core.stampLeftClick(at: dockPoint)
        advance(core, by: 0.2)
        activate(core, otherPid)
        advance(core, by: 0.6)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    @Test("An activation past the press grace is no pick")
    func stalePressIsNoPick() {
        let (core, target, other) = makeFixture()
        core.stampLeftClick(at: dockPoint)
        advance(core, by: LaunchFollowIntent.pressGrace + 0.1)
        activate(core, targetPid)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    @Test("The pick ends with the placement echo window")
    func pickExpires() {
        let (core, target, other) = makeFixture()
        core.stampLeftClick(at: dockPoint)
        activate(core, targetPid)
        advance(core, by: PlacementLedger.echoWindow + 0.1)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == other)
    }

    /// LaunchServices may announce an app's activation under a
    /// sibling process's pid (#1785): the press still names the
    /// app whose window reports.
    @Test("An activation announced under a sibling process counts")
    func siblingAnnouncementCounts() {
        let (core, target, _) = makeFixture()
        let parent: pid_t = 900_010
        let bundle = "test.pressed-activation.sibling"
        core.eventLoop.processIdentity.note(
            RunningApp(
                pid: parent,
                activationPolicy: .regular,
                ref: AppRef(bundleID: bundle, name: "App1")
            )
        )
        core.eventLoop.processIdentity.record(
            RunningApp(
                pid: targetPid,
                activationPolicy: .regular,
                ref: AppRef(bundleID: bundle, name: "App1")
            )
        )
        core.stampLeftClick(at: dockPoint)
        activate(core, parent)
        core.handle(.windowFocused(target))
        #expect(core.activeSpace?.focused == target)
    }
}

/// The record alone: one press, bound once, never by a bar.
@Suite("PressedActivation (#3905)")
@MainActor
struct PressedActivationTests {
    private let start = Date(timeIntervalSince1970: 0)

    @Test("A press binds the first activation only")
    func bindsTheFirst() {
        var record = PressedActivation()
        record.notePress(at: start, absorbed: false)
        record.noteActivation(of: 7, now: start + 0.3)
        record.noteActivation(of: 8, now: start + 0.4)
        #expect(record.pick(now: start + 0.5)?.pid == 7)
    }

    @Test("A press a bar absorbed binds nothing")
    func barPressBindsNothing() {
        var record = PressedActivation()
        record.notePress(at: start, absorbed: true)
        record.noteActivation(of: 7, now: start + 0.3)
        #expect(record.pick(now: start + 0.5) == nil)
    }

    @Test("No press, no pick")
    func noPress() {
        var record = PressedActivation()
        record.noteActivation(of: 7, now: start)
        #expect(record.pick(now: start + 0.1) == nil)
    }
}
