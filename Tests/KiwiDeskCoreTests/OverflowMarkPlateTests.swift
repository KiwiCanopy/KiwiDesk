import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// An overflow mark whose run end is plated (#3814): the mark rides
/// the plate in its cell, never the parked window, while an opened
/// plate gives it back to the window. `.enabled(if:)` because the
/// run resolves the Space's screen.
@Suite(
    "Overflow mark on a plate (#3814)",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct OverflowMarkPlateTests {
    /// The cell the fixture plates window 3 in.
    private let cell = CGRect(x: 720, y: 425, width: 720, height: 400)
    /// Where a parked window reports itself: the hide corner.
    private let parked = CGRect(x: -719, y: 824, width: 720, height: 400)

    /// Six windows in one stack Space, focus on window 2: the run
    /// ends on window 3, which hides 4…6. Bounds pinned (#531).
    private func makeCore() -> (KiwiCore, SpaceID) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent(
                    "kiwi-overflow-plate-\(UUID().uuidString)"
                )
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 800)
        }
        for id in 1...6 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(UInt32(id)),
                        pid: pid_t(900_400 + id),
                        appName: "App"
                    )
                )
            )
        }
        let space = core.state.workspaces.space(of: WindowID(1))!
        _ = core.execute(
            "set_mode",
            args: [.string(space.raw), .string("stack")]
        )
        _ = core.execute("set_min_window_size", args: [.number(300)])
        core.state.workspaces.focus(WindowID(2), in: space)
        core.retile(animated: false)
        return (core, space)
    }

    /// Plates window 3 as a pass would, then syncs the marks.
    private func plate(
        _ core: KiwiCore,
        _ space: SpaceID,
        state: TilingEngine.PlateState? = nil
    ) {
        core.tiler.cellPlates[space] = [WindowID(3): cell]
        core.tiler.plateLedger.states[WindowID(3)] = state
        core.updateOverflowMarks()
    }

    private func overlay(_ core: KiwiCore) throws -> OverflowMarkOverlay {
        try #require(
            core.overflowMarks.overlays.values.first {
                $0.mark.anchor == WindowID(3)
            }
        )
    }

    @Test("A plated end's mark takes the plate's cell")
    func platedEndTakesTheCell() throws {
        let (core, space) = makeCore()
        plate(core, space)
        #expect(try overlay(core).lastFrame == cell)
    }

    @Test("An opened plate gives the mark back to its window")
    func openedPlateRidesTheWindow() throws {
        let (core, space) = makeCore()
        plate(core, space, state: .opened)
        // The window's own channels draw it again, exactly as
        // with no plate at all; which of them leads is
        // `FollowSource`'s, held by its own suites.
        #expect(core.overlayStandIn(of: WindowID(3)) == nil)
        let opened = try overlay(core).lastFrame
        core.tiler.cellPlates[space] = nil
        core.updateOverflowMarks()
        #expect(opened == (try overlay(core).lastFrame))
        #expect(opened != cell)
    }

    @Test("The mark stacks above the plate's panel")
    func stacksAboveThePlate() throws {
        let (core, space) = makeCore()
        plate(core, space)
        let standIn = try #require(core.overlayStandIn(of: WindowID(3)))
        #expect(standIn.frame == cell)
        core.overflowMarks.standIn = { _ in
            OverlayStandIn(frame: standIn.frame, panel: 77)
        }
        core.updateOverflowMarks()
        #expect(try overlay(core).stackAbove == 77)
        // The control: no plate, the mark stacks above its window.
        core.overflowMarks.standIn = { _ in nil }
        core.updateOverflowMarks()
        #expect(try overlay(core).stackAbove == nil)
    }

    @Test("The parked window's frames never move a plated mark")
    func parkedFramesStayOff() throws {
        let (core, space) = makeCore()
        plate(core, space)
        core.overflowMarks.reposition(WindowID(3), windowFrame: parked)
        core.overflowMarks.follow(
            WindowID(3),
            windowFrame: parked,
            source: .animationTick,
            pin: nil
        )
        #expect(try overlay(core).lastFrame == cell)
        // The control: unplated, the same report moves the mark.
        core.tiler.cellPlates[space] = nil
        core.updateOverflowMarks()
        core.overflowMarks.reposition(WindowID(3), windowFrame: parked)
        #expect(try overlay(core).lastFrame == parked)
    }
}
