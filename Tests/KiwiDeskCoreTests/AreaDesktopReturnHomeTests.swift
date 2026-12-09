import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A Desktop return on a split screen keeps each window in its
/// Space (#3839). A window of a Space that is not shown comes back
/// parked in a corner of the physical screen (#3517 ruling 6), and
/// that corner lies inside one area; the arrival's area rule (ruling
/// 5) must not read the park as a landing there. Driven through
/// `KiwiCore.handle`, whose `.windowCreated` arm resolves the area
/// the fold reads, so the wiring is under test and not only the
/// predicate. Needs a host screen to resolve frames against, so a
/// screenless runner skips.
@Suite(
    "Desktop return on a split screen",
    .serialized,
    .enabled(if: NSScreen.main != nil)
)
@MainActor
struct AreaDesktopReturnHomeTests {
    private struct Desk {
        let core: KiwiCore
        let areas: [PlacementID]
        let visible: CGRect
    }

    /// The host's first screen split side by side: Space 1 shown in
    /// the left area, Space 2 in the right one.
    private func desk() throws -> Desk {
        let screen = try #require(ScreenList.all.first)
        let id = try #require(screen.kiwiDisplayID)
        let size = screen.frame.size
        let split = try #require(
            ScreenSplit.whole(
                width: Int(size.width),
                height: Int(size.height)
            ).splitting(0, .sideBySide)
        )
        let visible = GeometryUtils.axVisibleFrame(of: screen)
        let core = makeTestCore()
        core.tiler.allScreenBounds = { [visible] }
        let display = Display(id: id, name: "Host", frame: screen.frame)
        core.state.workspaces.upsertDisplay(display)
        core.tiler.settings.displayAreas.store(
            split,
            on: display.fingerprint,
            order: core.liveScreenOrder
        )
        let areas = core.state.workspaces.placements(of: id).map(\.id)
        try #require(areas.count == 2)
        core.state.workspaces.assign(SpaceID("1"), to: areas[0])
        core.state.workspaces.assign(SpaceID("2"), to: areas[1])
        core.state.workspaces.activate(SpaceID("1"))
        core.state.workspaces.show(SpaceID("2"), on: areas[1])
        return Desk(core: core, areas: areas, visible: visible)
    }

    private func window(_ raw: UInt32, at frame: CGRect) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(raw),
            pid: 900_839,
            appName: "App",
            frame: frame
        )
    }

    /// Files `raw` in `space`, folds it away as a Desktop departure,
    /// and brings it back at `frame` through the handler.
    private func roundTrip(
        _ desk: Desk,
        _ raw: UInt32,
        in space: SpaceID,
        returningAt frame: CGRect
    ) -> SpaceID? {
        let core = desk.core
        let id = WindowID(raw)
        core.handle(.windowCreated(window(raw, at: frame)))
        core.state.workspaces.add(id, to: space)
        core.state.apply(.windowDestroyed(id, wasMinimized: false))
        core.handle(.windowCreated(window(raw, at: frame)))
        return core.state.workspaces.space(of: id)
    }

    private func parked(
        _ desk: Desk,
        _ corner: TilingEngine.HideCorner
    ) throws -> CGRect {
        let frame = CGRect(
            x: desk.visible.minX + 40,
            y: desk.visible.minY + 40,
            width: 500,
            height: 400
        )
        let park = TilingEngine.stashFrame(
            frame,
            in: desk.visible,
            corner: corner
        )
        // A neighbour screen on the parked side would take the frame
        // and leave the park tests inert on that host.
        try #require(
            TilingEngine.screen(containing: park)?.kiwiDisplayID
                == desk.areas[0].display
        )
        return park
    }

    /// The right corner lies in the right area, which shows Space 2.
    @Test func leftAreaWindowParkedRightStays() throws {
        let desk = try desk()
        let home = roundTrip(
            desk,
            1,
            in: SpaceID("1"),
            returningAt: try parked(desk, .bottomRight)
        )
        #expect(home == SpaceID("1"))
    }

    /// The left corner lies in the left area, which shows Space 1.
    @Test func rightAreaWindowParkedLeftStays() throws {
        let desk = try desk()
        let home = roundTrip(
            desk,
            2,
            in: SpaceID("2"),
            returningAt: try parked(desk, .bottomLeft)
        )
        #expect(home == SpaceID("2"))
    }

    /// The door both re-homes read — the arrival and the Desktop
    /// move's `rehomeAcrossScreens` — names no area for a park.
    @Test func parkedFrameNamesNoArea() throws {
        let desk = try desk()
        for corner in [TilingEngine.HideCorner.bottomRight, .bottomLeft] {
            let park = try parked(desk, corner)
            #expect(desk.core.areaPlacement(holding: park) == nil)
        }
        let inLeft = CGRect(
            x: desk.visible.minX + 40,
            y: desk.visible.minY + 40,
            width: 300,
            height: 300
        )
        #expect(desk.core.areaPlacement(holding: inLeft) == desk.areas[0])
    }

    /// Control: a window that truly lands in the other area still
    /// takes that area's Space (#3517 ruling 5).
    @Test func landingInTheOtherAreaRehomes() throws {
        let desk = try desk()
        let inRight = CGRect(
            x: desk.visible.midX + 100,
            y: desk.visible.minY + 40,
            width: 300,
            height: 300
        )
        let home = roundTrip(
            desk,
            3,
            in: SpaceID("1"),
            returningAt: inRight
        )
        #expect(home == SpaceID("2"))
    }
}
