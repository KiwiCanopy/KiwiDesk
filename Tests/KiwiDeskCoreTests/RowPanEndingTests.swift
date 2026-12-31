import AppKit
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Every way a swipe on a Scrolling row ends without its lift
/// (#4515). It needs a display to pace it, so a headless host skips.
@Suite(
    "Scrolling row let go early (#4515)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct RowPanEndingTests {
    @Test("Each interruption ends the pan and keeps the focus")
    func interruptions() {
        let ends: [(String, @MainActor (RowPanDesk) -> Void)] = [
            ("cancelled", { $0.send(.ended, at: 1) }),
            ("asleep", { $0.core.sleepWake.onRest() }),
            ("quitting", { $0.core.stop() }),
            (
                "tiling off",
                { $0.core.execute("toggle_tiling") }
            ),
            (
                "other screen",
                {
                    $0.core.tiler.visibleBounds = { _ in
                        CGRect(x: 0, y: 0, width: 900, height: 700)
                    }
                    $0.core.retile()
                }
            ),
            (
                "maximized",
                { $0.core.execute("toggle_maximized") }
            ),
            (
                "other Space",
                { $0.core.execute("focus_space", args: [.string("9")]) }
            ),
            (
                "tab switched",
                { $0.core.handle(.windowRekeyed(WindowID(5), WindowID(15))) }
            ),
            (
                "closed",
                {
                    $0.core.state.apply(
                        .windowDestroyed(WindowID(5), wasMinimized: false)
                    )
                    $0.core.retile()
                }
            ),
            (
                "other layout",
                {
                    $0.core.execute(
                        "set_mode",
                        args: [.string($0.space.raw), .string("bsp")]
                    )
                }
            ),
            (
                "slot size",
                {
                    $0.core.execute(
                        "scroll.set_slot_size",
                        args: [.string("40%")]
                    )
                }
            ),
        ]
        for (name, end) in ends {
            let desk = rowPanDesk()
            desk.drag(-0.8 * desk.pitch)
            #expect(desk.core.tiler.rowPan != nil, "\(name)")
            end(desk)
            #expect(desk.core.tiler.rowPan == nil, "\(name)")
            #expect(
                !desk.core.tiler.animation.isHeld(window: WindowID(3)),
                "\(name)"
            )
            #expect(desk.focused == WindowID(3), "\(name)")
            // The rest of the touch does nothing.
            desk.send(.changed, -500, at: 2)
            desk.send(.lifted, at: 3)
            #expect(desk.core.tiler.rowPan == nil, "\(name)")
            #expect(desk.focused == WindowID(3), "\(name)")
        }
    }

    @Test("A focus from elsewhere ends the pan and stands")
    func focusElsewhere() {
        let desk = rowPanDesk()
        desk.drag(-200)
        desk.core.focusWindow(WindowID(1), warp: false)
        #expect(desk.core.tiler.rowPan == nil)
        #expect(desk.focused == WindowID(1))
        // It travels to its place, so its raise never waits.
        #expect(desk.core.pendingFocusRaise == nil)
    }

    @Test("A maximized window's row steps, it never slides")
    func maximizedSteps() {
        let desk = rowPanDesk()
        desk.core.execute("toggle_maximized")
        #expect(
            desk.core.state.maximizedWindow(of: desk.core.activeSpace!)
                == WindowID(3)
        )
        desk.drag(-80)
        #expect(desk.core.tiler.rowPan == nil)
        #expect(desk.focused == WindowID(4))
    }

    @Test("The start window comes back to the front, once raised over")
    func startComesBack() throws {
        for raises in [true, false] {
            let desk = rowPanDesk()
            desk.core.raiseFlight = RaiseFlight(
                target: WindowID(3),
                leftPID: 1,
                issuedAt: .distantPast
            )
            desk.drag(-0.2 * desk.pitch)
            desk.core.tiler.rowPan?.raised = raises ? [WindowID(4)] : []
            desk.send(.lifted, at: 1)
            let flight = try #require(desk.core.raiseFlight)
            #expect((flight.raisedAt > .distantPast) == raises)
        }
    }

    @Test("A pan that raised a window owes the edge pile its order")
    func restackIsOwed() {
        for raises in [true, false] {
            let desk = rowPanDesk(share: "60%")
            if raises { desk.wall() }
            desk.core.pendingZOrderRestore = false
            desk.drag(-0.6 * desk.pitch)
            desk.core.tiler.rowPan?.raised = raises ? [WindowID(4)] : []
            desk.send(.ended, at: 1)
            #expect(desk.core.pendingZOrderRestore == raises)
        }
    }

    /// A restore between the pass's own writes races them (#153).
    @Test("The restore waits for the whole pass, animated or not")
    func restackFollowsThePass() {
        let desk = rowPanDesk(share: "60%")
        desk.wall()
        desk.core.execute("animations.set_on_scrolling", args: [.bool(false)])
        desk.core.pendingZOrderRestore = false
        desk.drag(-0.6 * desk.pitch)
        desk.core.tiler.rowPan?.raised = [WindowID(4)]
        let ended = desk.core.tiler.animation.onAllAnimationsEnded
        var owedMidPass: [Bool] = []
        desk.core.tiler.animation.onAllAnimationsEnded = {
            owedMidPass.append(desk.core.pendingZOrderRestore)
            ended()
        }
        desk.send(.ended, at: 1)
        #expect(owedMidPass == [false])
        #expect(!desk.core.pendingZOrderRestore)
    }

    /// A focus whose caller retiles nothing leaves the row to the
    /// touch, whose next event puts it back.
    @Test("A focus with no pass of its own still ends the pan")
    func focusWithoutAPass() {
        let desk = rowPanDesk()
        desk.drag(-0.6 * desk.pitch)
        desk.core.focusWindow(
            WindowID(1),
            refocusRetile: false,
            warp: false
        )
        desk.send(.lifted, at: 1)
        #expect(desk.core.tiler.rowPan == nil)
        #expect(desk.focused == WindowID(1))
        #expect(
            desk.core.tiler.animation.targetFrame(window: WindowID(1))
                == desk.core.tiler.placedFrames(state: desk.core.state)[
                    WindowID(1)
                ]
        )
    }

    /// Nothing of the row lies past the edge it joins at, so the
    /// layout draws the same frames: only where the row may go differs.
    @Test("A screen joining beside the row ends the pan")
    func neighbourJoins() {
        let desk = rowPanDesk(focus: 1)
        desk.drag(-20)
        #expect(desk.core.tiler.rowPan != nil)
        desk.wall(trailing: false)
        #expect(desk.core.tiler.rowPan == nil)
    }
}
