import AppKit
import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// A swipe moving a Scrolling row, at the gesture's own door (#4515).
/// It needs a display to pace it, so a headless host skips it.
@Suite(
    "Scrolling row under the fingers (#4515)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct RowPanTests {
    @Test("The row follows the fingers, and focus waits for the lift")
    func followsThenLands() throws {
        let desk = rowPanDesk()
        let way = desk.pitch
        desk.drag(-0.6 * way)
        let pan = try #require(desk.core.tiler.rowPan)
        #expect(
            abs(pan.row.offset - pan.row.startOffset + 0.6 * way) < 0.01
        )
        #expect(desk.core.tiler.animation.isHeld(window: WindowID(3)))
        #expect(desk.focused == WindowID(3))
        desk.send(.lifted, at: 1)
        #expect(desk.focused == WindowID(4))
        #expect(desk.core.tiler.rowPan == nil)
        #expect(!desk.core.tiler.animation.isHeld(window: WindowID(3)))
        // The glide after the lift moves nothing on.
        desk.send(.changed, -900, at: 1.01, momentum: true)
        desk.send(.ended, at: 1.5)
        #expect(desk.focused == WindowID(4))
    }

    /// State still holds each window's old frame, as it does for a
    /// slow app: the windows must be sent back all the same.
    @Test("A lift near the start brings the row back")
    func shortSwipeReturns() throws {
        let desk = rowPanDesk()
        let id = WindowID(3)
        let target = try #require(
            desk.core.tiler.placedFrames(state: desk.core.state)[id]
        )
        desk.core.state.apply(.windowMoved(id, target))
        desk.drag(-0.2 * desk.pitch)
        desk.send(.lifted, at: 1)
        #expect(desk.focused == id)
        let animation = desk.core.tiler.animation
        #expect(animation.isAnimating(window: id))
        let end = try #require(animation.targetFrame(window: id))
        #expect(TilingEngine.close(end, to: target))
    }

    /// A lift leaves no trace of the fingers: the row rests where the
    /// focus keys, or no swipe at all, would have it.
    @Test(
        "The row lands where a focus key would take it",
        arguments: ["center", "follow"],
        [-0.3, -1.2, 0.3, 1.2]
    )
    func landsWhereAKeyWould(anchor: String, slots: Double) {
        let desk = rowPanDesk()
        let anchorArgs = [JSONValue.string(anchor)]
        desk.core.execute("scroll.set_anchor", args: anchorArgs)
        let twin = rowPanDesk()
        twin.core.execute("scroll.set_anchor", args: anchorArgs)
        desk.drag(slots * desk.pitch)
        desk.send(.lifted, at: 1)
        if let landed = desk.focused, landed != WindowID(3) {
            twin.core.focusWindow(landed, warp: false)
        }
        #expect(
            desk.core.activeSpace?.scrollRest?.offset
                == twin.core.activeSpace?.scrollRest?.offset
        )
    }

    @Test(
        "With a float focused the row goes back to its place",
        arguments: ["center", "follow"]
    )
    func floatFocusLandsBack(anchor: String) throws {
        let desk = rowPanDesk()
        desk.core.execute("scroll.set_anchor", args: [.string(anchor)])
        desk.core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(9),
                    pid: 9,
                    appName: "Float",
                    isFloating: true
                )
            )
        )
        desk.core.state.workspaces.focus(WindowID(9), in: desk.space)
        desk.core.retile(animated: false)
        let rest = try #require(desk.core.activeSpace?.scrollRest)
        desk.drag(-0.2 * desk.pitch)
        #expect(desk.core.tiler.rowPan != nil)
        desk.send(.lifted, at: 1)
        #expect(desk.focused == WindowID(9))
        #expect(desk.core.activeSpace?.scrollRest == rest)
    }

    @Test("Passes during the pan leave the row to the fingers")
    func passLeavesTheRow() throws {
        let desk = rowPanDesk()
        desk.drag(-200)
        let held = desk.core.tiler.animation.drawnFrame(
            window: WindowID(3)
        )
        let rest = desk.core.activeSpace?.scrollRest
        desk.core.retile(animated: false)
        desk.core.retile(pass: .reissue)
        #expect(desk.core.tiler.rowPan != nil)
        #expect(
            desk.core.tiler.animation.drawnFrame(window: WindowID(3))
                == held
        )
        #expect(desk.core.activeSpace?.scrollRest == rest)
    }

    @Test("The layout reads the held offset, and drops it at the lift")
    func contextReadsTheHold() throws {
        let desk = rowPanDesk()
        desk.drag(-200)
        let tiler = desk.core.tiler
        let held = try #require(tiler.layoutInput(state: desk.core.state))
        #expect(held.context.heldScrollOffset == desk.offset)
        desk.send(.lifted, at: 1)
        let free = try #require(tiler.layoutInput(state: desk.core.state))
        #expect(free.context.heldScrollOffset == nil)
    }

    @Test("A wheel, and a row with nowhere to go, keep the steps")
    func stepsRemain() {
        let wheel = rowPanDesk()
        wheel.send(.began, input: .wheel)
        wheel.send(.changed, -10, at: 1, input: .wheel)
        #expect(wheel.core.tiler.rowPan == nil)
        #expect(wheel.focused == WindowID(4))
        let full = rowPanDesk(share: "100%")
        full.wall()
        full.send(.began)
        full.send(.changed, -80, at: 1)
        #expect(full.core.tiler.rowPan == nil)
        #expect(full.focused == WindowID(4))
    }

    @Test("Wrap answers a flick off the last window, never slow travel")
    func wraps() {
        let desk = rowPanDesk(focus: 5, wrap: "all_screens")
        desk.drag(-900)
        desk.send(.lifted, at: 1)
        desk.send(.ended, at: 1)
        #expect(desk.focused == WindowID(5))
        desk.send(.began)
        for step in 1...6 {
            desk.send(.changed, -20, at: Double(step) * 0.01)
        }
        desk.send(.lifted, at: 0.065)
        #expect(desk.focused == WindowID(1))
    }

    @Test("A push past the end bumps the ring once, at the lift")
    func bumps() {
        let desk = rowPanDesk(focus: 5)
        var bumps: [Direction] = []
        desk.core.borders.deadEndProbe = { bumps.append($1) }
        desk.drag(-900)
        #expect(bumps.isEmpty)
        desk.send(.lifted, at: 1)
        desk.send(.ended, at: 1)
        #expect(bumps == [.right])
        #expect(desk.focused == WindowID(5))
    }

    @Test("At a walled edge the arriving window is raised, focus stays")
    func edgeRaise() throws {
        let desk = rowPanDesk(share: "60%")
        desk.wall()
        desk.send(.began)
        var time = 0.0
        while desk.core.tiler.rowPan?.raised.isEmpty ?? true, time < 5 {
            time += 0.01
            desk.send(.changed, -8, at: time)
        }
        let pan = try #require(desk.core.tiler.rowPan)
        #expect(pan.raised == [WindowID(4)])
        #expect(desk.focused == WindowID(3))
        // Its app reports the focus long after every echo stamp aged.
        desk.core.wallClock = { Date(timeIntervalSinceNow: 60) }
        let clock = desk.core.tiler.placements.clock
        desk.core.tiler.placements.clock = { clock() + 60 }
        desk.core.handle(.windowFocused(WindowID(4)))
        #expect(desk.focused == WindowID(3))
        #expect(desk.core.tiler.rowPan != nil)
        desk.send(.ended, at: time + 1)
        #expect(desk.focused == WindowID(3))
    }
}
