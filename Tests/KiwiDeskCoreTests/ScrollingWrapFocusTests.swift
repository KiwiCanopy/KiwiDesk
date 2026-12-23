import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

@MainActor
private func makeCore() -> KiwiCore {
    let directory =
        testTemporaryDirectory
        .appendingPathComponent(
            "kiwidesk-wrap-tests-\(UUID().uuidString)"
        )
    return makeTestCore(configDirectory: directory)
}

/// Boots `count` windows into the active space, switches it to
/// scrolling, and focuses `focus`. Returns the space id.
@MainActor
@discardableResult
private func makeScrollingSpace(
    _ core: KiwiCore,
    windows count: Int,
    focus: WindowID
) -> SpaceID {
    for id in 1...count {
        core.state.apply(
            .windowCreated(
                ManagedWindow(
                    id: WindowID(UInt32(id)),
                    pid: pid_t(id),
                    appName: "App\(id)"
                )
            )
        )
    }
    let space = core.state.workspaces.space(of: WindowID(1))!
    core.execute(
        "set_mode",
        args: [.string(space.raw), .string("scrolling")]
    )
    core.state.workspaces.focus(focus, in: space)
    return space
}

/// Puts the animation engine mid-flight deterministically: a
/// dummy animation on an unmanaged window. Returns false when no
/// display is available — callers skip, per the screen-guard
/// convention shared with `ScrollingDeferredRaiseTests`.
@MainActor
private func startDummyPan(_ core: KiwiCore) -> Bool {
    guard let screen = NSScreen.screens.first else { return false }
    core.tiler.animation.animate(
        window: WindowID(999),
        on: screen,
        from: CGRect(x: 0, y: 0, width: 100, height: 100),
        to: CGRect(x: 800, y: 0, width: 100, height: 100)
    )
    return core.tiler.animation.activeCount > 0
}

/// Focus wrap under This screen (#168, #2493): with it set,
/// stepping `focus` past a row end lands on the far end, and
/// `swap` pushes the window there, the rest closing up (#3755).
@Suite("Scrolling wrap focus (#168)", .serialized)
@MainActor
struct ScrollingWrapFocusTests {
    @Test("Focus wraps forward past the last window")
    func wrapsForward() {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 3, focus: WindowID(3))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("focus", args: [.string("right")])
                .isSuccess
        )
        // Past the last (3) lands on the first (1).
        #expect(core.activeSpace?.focused == WindowID(1))
    }

    @Test("Focus wraps backward past the first window")
    func wrapsBackward() {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 3, focus: WindowID(1))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("focus", args: [.string("left")])
                .isSuccess
        )
        // Past the first (1) lands on the last (3).
        #expect(core.activeSpace?.focused == WindowID(3))
    }

    @Test("Swap wraps by pushing to the far end")
    func swapPushesToFarEnd() {
        let core = makeCore()
        let space = makeScrollingSpace(
            core,
            windows: 3,
            focus: WindowID(3)
        )
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(
            core.execute("swap", args: [.string("right")])
                .isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [3, 1, 2].map { WindowID($0) }
        )
        // And back the other way: the opposite key undoes it.
        #expect(
            core.execute("swap", args: [.string("left")])
                .isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [1, 2, 3].map { WindowID($0) }
        )
    }

    @Test("Swap stops at the ends under Off")
    func swapStopsUnderOff() {
        let core = makeCore()
        let space = makeScrollingSpace(
            core,
            windows: 3,
            focus: WindowID(3)
        )
        core.execute("set_focus_wrap", args: [.string("off")])
        #expect(
            !core.execute("swap", args: [.string("right")])
                .isSuccess
        )
        #expect(
            core.state.workspaces[space]?.windows
                == [1, 2, 3].map { WindowID($0) }
        )
    }

    @Test("A single-window row does not wrap onto itself")
    func singleWindowNoSelfWrap() {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 1, focus: WindowID(1))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        // Only one window: wrapping would land on itself, so the
        // step falls through and reports no neighbor instead.
        let right = core.execute(
            "focus",
            args: [.string("right")]
        )
        #expect(!right.isSuccess)
        #expect(core.activeSpace?.focused == WindowID(1))
    }

    @Test(
        "Wrapping forward defers the raise (backward pan)",
        .enabled(if: NSScreen.main != nil)
    )
    func wrapForwardDefersRaise() throws {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 3, focus: WindowID(3))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        // Wall the leading edge: since #878 the wall, not the
        // direction, is what defers — toward an OPEN leading
        // edge the wrapped-to window slides in from the void
        // and raises at once.
        let bounds = CGRect(
            x: 0,
            y: 0,
            width: 1920,
            height: 1080
        )
        core.tiler.visibleBounds = { _ in bounds }
        core.tiler.allScreenBounds = {
            [
                bounds,
                CGRect(
                    x: -1920,
                    y: 0,
                    width: 1920,
                    height: 1080
                ),
            ]
        }
        // Settle so the wrapped-to window's wall-pinned frame
        // is in state: the reveal predicate reads it.
        core.retile(animated: false)
        for (id, frame) in core.tiler.calculatedFrames(
            state: core.state
        ) {
            core.state.apply(.windowMoved(id, frame))
        }
        try #require(startDummyPan(core))
        // Wrap-forward to index 0 is a lower-index move — the
        // wrapped-to window sits pinned stationary at the
        // walled leading edge (#143/#878), so the raise stays
        // pending behind the pan even though the key pressed
        // was "right".
        #expect(
            core.execute("focus", args: [.string("right")])
                .isSuccess
        )
        #expect(core.activeSpace?.focused == WindowID(1))
        #expect(core.pendingFocusRaise == WindowID(1))
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test(
        "Wrapping backward raises immediately (forward pan)",
        .enabled(if: NSScreen.main != nil)
    )
    func wrapBackwardRaisesImmediately() throws {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 3, focus: WindowID(1))
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        try #require(startDummyPan(core))
        // Wrap-backward to the last index is a higher-index move —
        // a forward pan (#158), so the raise fires at once and
        // nothing stays pending, despite the "left" key.
        #expect(
            core.execute("focus", args: [.string("left")])
                .isSuccess
        )
        #expect(core.activeSpace?.focused == WindowID(3))
        #expect(core.pendingFocusRaise == nil)
        core.tiler.animation.cancelAll(snapToTargets: false)
    }

    @Test("With the toggle off, ends still stop")
    func offKeepsStopAtEnds() {
        let core = makeCore()
        _ = makeScrollingSpace(core, windows: 3, focus: WindowID(3))
        core.execute("set_focus_wrap", args: [.string("off")])
        let right = core.execute(
            "focus",
            args: [.string("right")]
        )
        #expect(!right.isSuccess)
        #expect(core.activeSpace?.focused == WindowID(3))
    }
}
