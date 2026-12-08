import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// #3809's production wires, which the pure `FollowSource` suite
/// cannot see: the layout loop records an own ask, a resize door
/// records the user's, and the bootstrap hands the window's size
/// to the ring and both marks through one closure. A layout pass driven
/// on a test core; no window is real.
@Suite(
    "Overlay follows the window: wiring (#3809)",
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct FollowWindowWiringTests {
    private let w = WindowID(1)
    private let refused = CGSize(width: 715, height: 800)

    /// Two windows in a Scrolling Space, the first focused and
    /// reporting `refused` as its size.
    private func scrollingCore() -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        for id: UInt32 in 1...2 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(id),
                        pid: pid_t(900_000 + id),
                        appName: "App\(id)"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: w)!
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("scrolling")]
        )
        core.state.workspaces.focus(w, in: space)
        core.state.apply(
            .windowResized(w, CGRect(origin: .zero, size: refused))
        )
        return core
    }

    /// A ring on `w`, so a tick has an overlay to move.
    private func ring(_ core: KiwiCore) {
        core.borders.sync([
            BorderManager.Spec(
                window: w,
                frame: CGRect(origin: .zero, size: refused),
                colorHex: "#FF0000",
                width: 4,
                cornerStyle: .rounded
            )
        ])
    }

    @Test("An explicit apply's ask draws the window's size")
    func ownAskFollowsWindow() throws {
        let core = scrollingCore()
        core.execute("scroll.set_slot_size", args: [.number(1000)])
        let commanded = try #require(core.tiler.commandedFrame(of: w))
        #expect(commanded.width > refused.width)
        #expect(core.tiler.followsWindow(w))
        // One closure reaches all three managers.
        #expect(core.borders.followedSize(w) == refused)
        #expect(core.stickyMarks.followedSize(w) == refused)
        #expect(core.overflowMarks.followedSize(w) == refused)
        ring(core)
        let tick = CGRect(
            x: 30,
            y: 0,
            width: commanded.width,
            height: 800
        )
        core.tiler.onFrameApplied(w, tick)
        #expect(
            core.borders.lastFrame(w)
                == CGRect(origin: tick.origin, size: refused)
        )
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test("A resize press keeps the ring leading its ask")
    func userResizeLeads() throws {
        let core = scrollingCore()
        core.execute("resize", args: [.string("x"), .number(200)])
        let commanded = try #require(core.tiler.commandedFrame(of: w))
        #expect(commanded.width > refused.width)
        #expect(!core.tiler.followsWindow(w))
        #expect(core.borders.followedSize(w) == nil)
        ring(core)
        let tick = CGRect(
            x: 30,
            y: 0,
            width: commanded.width,
            height: 800
        )
        core.tiler.onFrameApplied(w, tick)
        #expect(core.borders.lastFrame(w) == tick)
        // A later pass re-sending the same target keeps it the
        // user's (code review, #3809).
        // A recorded ask resets the flag: the pass did re-send.
        core.tiler.boundLearner.lastAsks[w]?.echoCompliedWidth = true
        core.retile(pass: .reissue)
        let ask = try #require(core.tiler.boundLearner.lastAsks[w])
        #expect(!ask.echoCompliedWidth)
        #expect(ask.byUser)
        #expect(!core.tiler.followsWindow(w))
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test("A resize the gate holds stays the user's at release")
    func heldResizeStaysUser() throws {
        let core = scrollingCore()
        core.tiler.motionGate.quiescence.buttonsDown = { true }
        core.execute("resize", args: [.string("x"), .number(200)])
        let owed = try #require(core.tiler.motionGate.owed)
        #expect(owed.userResized.contains(w))
        core.tiler.motionGate.quiescence.buttonsDown = { false }
        core.tiler.motionGate.release(owed)
        #expect(core.tiler.boundLearner.lastAsks[w]?.byUser == true)
        #expect(!core.tiler.followsWindow(w))
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test("An explicit apply after a resize is KiwiDesk's own ask")
    func applyAfterResizeFollows() throws {
        let core = scrollingCore()
        core.execute("resize", args: [.string("x"), .number(200)])
        #expect(core.tiler.boundLearner.lastAsks[w]?.byUser == true)
        core.tiler.boundLearner.lastAsks[w]?.echoCompliedWidth = true
        core.retile(pass: .apply)
        let ask = try #require(core.tiler.boundLearner.lastAsks[w])
        #expect(!ask.echoCompliedWidth)
        #expect(!ask.byUser)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }
}
