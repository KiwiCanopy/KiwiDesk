import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The moves that file a window and write its focus ahead of their
/// own focus command (#3850): the key they take off another shown
/// area's tile still owes that area's floats a raise.
extension ShownAreaRaiseSequenceTests {
    /// A bare desktop click activated Space 1 and left the key on
    /// the lane tile, over the lane's float (#2887).
    func keyOnTheLane(_ core: KiwiCore) throws {
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(1))
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
    }

    func addApp(_ id: UInt32, bundle: String, to space: Int, in core: KiwiCore)
    {
        core.state.windows.upsert(
            ManagedWindow(
                id: WindowID(id),
                pid: Self.pid,
                appName: "App",
                appBundleID: bundle,
                frame: CGRect(x: 100, y: 100, width: 400, height: 300)
            )
        )
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
    }

    @Test("Gathering a single window lifts the float the key left")
    func gatherOneWindowLifts() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        try keyOnTheLane(core)
        addApp(5, bundle: "app.gathered", to: 2, in: core)
        core.execute("gather", args: [.string("app.gathered")])
        try #require(core.state.workspaces.space(of: WindowID(5)) == "1")
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    /// The control: with the key on the active Space's own tile, the
    /// lane's float stands above every tile of its own and is left.
    @Test("Gathering with the key at home leaves the lane alone")
    func gatherWithTheKeyHomeLeavesTheLane() async throws {
        let (core, server) = try makeCore(stacking: [1, 30, 3])
        addApp(5, bundle: "app.gathered", to: 2, in: core)
        core.execute("gather", args: [.string("app.gathered")])
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    /// A modifier grab reaches no app, so the key stays on the tile
    /// the drag began beside (#2447); the area left keeps its float
    /// under that tile until a raise runs.
    @Test(
        "A drop into the other area lifts the float the key left",
        arguments: [true, false]
    )
    func dropIntoTheLaneLifts(floating: Bool) async throws {
        let (core, server) = try makeCore(stacking: [1, 11, 12, 3, 30])
        add(11, floating: true, to: 1, in: core)
        add(12, floating: floating, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        let origin = try #require(core.state.workspaces[SpaceID(1)])
        core.commitCrossDisplayDrop(
            WindowID(12),
            onto: nil,
            from: origin,
            into: SpaceID(3)
        )
        try #require(core.state.workspaces.activeSpace == "3")
        try #require(core.state.workspaces.lastFocused == WindowID(12))
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// Tile 12 grabbed by the modifier out of Space 1, the key left
    /// on tile 1 over float 11, and crossed into the lane.
    private func crossIntoTheLane() throws -> (KiwiCore, FakeWindowServer) {
        let (core, server) = try makeCore(stacking: [1, 11, 12, 3, 30])
        add(11, floating: true, to: 1, in: core)
        add(12, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        let lane = try #require(areas(of: core).last)
        core.drag.isMousePressed = { true }
        point(core, at: CGPoint(x: 2500, y: 400), over: lane)
        core.dragCrossing.onCross(WindowID(12), lane)
        try #require(core.state.workspaces.space(of: WindowID(12)) == "3")
        try #require(core.state.workspaces.lastFocused == WindowID(12))
        return (core, server)
    }

    private func areas(of core: KiwiCore) -> [PlacementID] {
        core.state.workspaces.placements(of: DisplayID(7)).map(\.id)
    }

    private func point(
        _ core: KiwiCore,
        at cursor: CGPoint,
        over area: PlacementID
    ) {
        core.drag.cursorLocation = { cursor }
        core.dragCrossing.placementAt = { _ in area }
    }

    private func drop(_ core: KiwiCore) {
        core.handleDragEnd(
            WindowID(12),
            start: CGRect(x: 100, y: 100, width: 400, height: 300),
            frame: CGRect(x: 2300, y: 250, width: 400, height: 300)
        )
    }

    /// The crossing writes the focus mid-drag, a turn ahead of the
    /// drop's focus command, which is told the key it left.
    @Test("A live crossing's drop lifts the float the key left")
    func liveCrossingDropLifts() async throws {
        let (core, server) = try crossIntoTheLane()
        drop(core)
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// Released over another area before its dwell fires, so the
    /// drop-commit ends a gesture that already crossed.
    @Test("A crossed drop landing elsewhere lifts the float the key left")
    func crossedDropElsewhereLifts() async throws {
        let (core, server) = try crossIntoTheLane()
        let home = try #require(areas(of: core).first)
        point(core, at: CGPoint(x: 400, y: 400), over: home)
        drop(core)
        try #require(core.state.workspaces.space(of: WindowID(12)) == "1")
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// The refused swap snaps the window back and focuses it.
    @Test("A crossed drop on a sticky tile lifts the float the key left")
    func crossedDropOnATravelerLifts() async throws {
        let (core, server) = try crossIntoTheLane()
        add(40, sticky: .global, to: 1, in: core)
        core.state.workspaces.focus(WindowID(12), in: SpaceID(3))
        let slot = try #require(core.shownSlots()[WindowID(40)])
        let lane = try #require(areas(of: core).last)
        let center = CGPoint(x: slot.midX, y: slot.midY)
        try #require(
            DragTarget.swapTarget(
                of: WindowID(12),
                at: center,
                slots: core.shownSlots()
            ) == WindowID(40)
        )
        point(core, at: GeometryUtils.axPoint(center), over: lane)
        drop(core)
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// Made sticky mid-drag, so the drop refuses the move home.
    @Test("A crossed drop refused as sticky lifts the float the key left")
    func crossedDropRefusedAsStickyLifts() async throws {
        let (core, server) = try crossIntoTheLane()
        core.state.setSticky(WindowID(12), .global)
        let home = try #require(areas(of: core).first)
        point(core, at: CGPoint(x: 400, y: 400), over: home)
        drop(core)
        try #require(core.state.workspaces.space(of: WindowID(12)) == "3")
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    @Test("A key that moved on since the crossing is not the key left")
    func newerKeyEndsTheCarriedOne() throws {
        let (core, _) = try crossIntoTheLane()
        #expect(core.keyLeftByCrossing(WindowID(12)) == Self.tile)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        #expect(core.keyLeftByCrossing(WindowID(12)) == nil)
    }

    /// The arrival comes after the press: one the fold grants the
    /// focus itself, and one it files where it was remembered, which
    /// the payment files on (#1875).
    @Test(
        "A late Move here arrival lifts the float the key left",
        arguments: [false, true]
    )
    func lateMoveHereLifts(remembered: Bool) async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        try keyOnTheLane(core)
        if remembered {
            // Its Space holds a focus, so the fold grants it none.
            add(6, to: 2, in: core)
            core.state.workspaces.stampFocus(WindowID(6), in: SpaceID(2))
            core.state.rememberedSpaces[WindowID(5)] = .departed("2")
        }
        core.jump.owe(
            WindowID(5),
            in: SpaceID(1),
            at: core.wallClock(),
            relocates: true
        )
        core.handle(
            .windowCreated(
                ManagedWindow(id: WindowID(5), pid: Self.pid, appName: "App")
            )
        )
        try #require(core.state.workspaces.space(of: WindowID(5)) == "1")
        try #require(core.state.workspaces.lastFocused == WindowID(5))
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }
}
