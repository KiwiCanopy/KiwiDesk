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
        let (core, server) = try makeCore(stacking: [30, 3, 1])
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

    /// The crossing writes the focus mid-drag, a turn ahead of the
    /// drop's focus command, which is told the key it left.
    @Test("A live crossing's drop lifts the float the key left")
    func liveCrossingDropLifts() async throws {
        let (core, server) = try makeCore(stacking: [1, 11, 12, 3, 30])
        add(11, floating: true, to: 1, in: core)
        add(12, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        let lane = try #require(
            core.state.workspaces.placements(of: DisplayID(7)).last?.id
        )
        let cursor = CGPoint(x: 2500, y: 400)
        core.drag.isMousePressed = { true }
        core.drag.cursorLocation = { cursor }
        core.dragCrossing.placementAt = { _ in lane }
        core.dragCrossing.onCross(WindowID(12), lane)
        try #require(core.state.workspaces.space(of: WindowID(12)) == "3")
        try #require(core.state.workspaces.lastFocused == WindowID(12))
        core.handleDragEnd(
            WindowID(12),
            start: CGRect(x: 100, y: 100, width: 400, height: 300),
            frame: CGRect(x: 2300, y: 250, width: 400, height: 300)
        )
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// The arrival comes after the press, filed through the one
    /// `fileMembership` that also writes its focus (#1875).
    @Test("A late Move here arrival lifts the float the key left")
    func lateMoveHereLifts() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        try keyOnTheLane(core)
        add(5, to: 2, in: core)
        core.jump.owe(
            WindowID(5),
            in: SpaceID(1),
            at: core.wallClock(),
            relocates: true
        )
        core.payMoveHereFocus(arrived: WindowID(5))
        try #require(core.state.workspaces.space(of: WindowID(5)) == "1")
        try #require(core.state.workspaces.lastFocused == WindowID(5))
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }
}
