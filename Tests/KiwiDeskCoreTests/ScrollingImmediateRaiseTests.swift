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
            "kiwidesk-tests-\(UUID().uuidString)"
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

/// Walls the leading (left) edge (#878), so a backward focus
/// move reveals a stationary wall-pinned target and defers its
/// raise — the suite's deferring regime. Callers settle frames
/// after this: the reveal predicate reads state frames.
@MainActor
private func wallLeftEdge(_ core: KiwiCore) {
    let bounds = CGRect(x: 0, y: 0, width: 1920, height: 1080)
    core.tiler.visibleBounds = { _ in bounds }
    core.tiler.allScreenBounds = {
        [
            bounds,
            CGRect(x: -1920, y: 0, width: 1920, height: 1080),
        ]
    }
}

/// Settles every window at its layout target and mirrors the
/// frames into state, as the AX echoes of a finished pan would.
/// The reveal predicate compares state frames against the next
/// layout's, so fixtures settle before stepping.
@MainActor
private func settleFrames(_ core: KiwiCore) {
    core.retile(animated: false)
    for (id, frame) in core.tiler.calculatedFrames(
        state: core.state
    ) {
        core.state.apply(.windowMoved(id, frame))
    }
}

/// The deferred-raise paths that need no pan and so no screen:
/// they run headless, apart from `ScrollingDeferredRaiseTests`.
@Suite("Scrolling immediate raise")
@MainActor
struct ScrollingImmediateRaiseTests {
    @Test("A non-animated focus move raises immediately")
    func nonAnimatedRaisesImmediately() {
        let core = makeCore()
        core.tiler.settings.animations.onScrolling = false
        makeScrollingSpace(core, windows: 5, focus: WindowID(5))
        wallLeftEdge(core)
        settleFrames(core)
        #expect(
            core.execute("focus", args: [.string("left")])
                .isSuccess
        )
        // No pan to wait on: nothing stays pending after the
        // command returns.
        #expect(core.pendingFocusRaise == nil)
        #expect(core.activeSpace?.focused == WindowID(4))
    }

    @Test("Fire-time re-validation drops a stale target")
    func staleTargetDropsSilently() {
        let core = makeCore()
        makeScrollingSpace(core, windows: 5, focus: WindowID(3))
        // A pending raise whose target no longer matches the
        // focused window (state moved on) is dropped, not
        // raised.
        core.pendingFocusRaise = WindowID(2)
        core.tiler.animation.onAllAnimationsEnded()
        #expect(core.pendingFocusRaise == nil)
        #expect(core.activeSpace?.focused == WindowID(3))
    }
}
