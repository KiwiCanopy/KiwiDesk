import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `set_display_areas` is an explicit apply (#4322): a divider moved
/// by less than an event pass's ±2 pt tolerance still moves the
/// windows. Needs a host screen to hang the pinned bounds on, so a
/// screenless runner skips.
@Suite(
    "Display area nudge (#4322)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct DisplayAreaNudgeTests {
    /// 1000 points wide, so one stored share, 1/1000 of the screen,
    /// is one point; on a wider one a point can round to no change.
    private static let whole = CGRect(x: 0, y: 0, width: 1000, height: 800)
    private let window = WindowID(1)

    @MainActor
    private final class Applied {
        var frames: [WindowID: CGRect] = [:]
    }

    @Test("a one-point move of the divider moves the window beside it")
    func onePointMoves() throws {
        let screen = try #require(NSScreen.screens.first)
        let id = try #require(screen.kiwiDisplayID)
        let applied = Applied()
        let core = makeTestCore()
        core.tiler.visibleBounds = { _ in Self.whole }
        core.tiler.screenFrameAX = { _ in Self.whole }
        core.tiler.animation.isEnabled = false
        core.tiler.animation.apply = { id, frame, _ in
            applied.frames[id] = frame
        }
        let display = Display(id: id, name: "Wide", frame: Self.whole)
        core.state.workspaces.upsertDisplay(display)
        core.state.workspaces.setMode(SpaceID(1), .monocle)
        core.state.apply(
            .windowCreated(ManagedWindow(id: window, pid: 1, appName: "A"))
        )
        func split(_ left: Double, _ right: Double) -> Bool {
            core.execute(
                "set_display_areas",
                args: [
                    .string(display.fingerprint), .string("side_by_side"),
                    .number(left), .number(right),
                ]
            ).isSuccess
        }
        #expect(split(500, 500))
        let before = try #require(applied.frames[window])
        // The app performs the ask: the window rests at the divider.
        core.state.apply(.windowMoved(window, before))
        core.state.apply(.windowResized(window, before))
        applied.frames = [:]
        #expect(split(501, 499))
        let after = try #require(applied.frames[window])
        #expect(after.width == before.width + 1)
    }
}
