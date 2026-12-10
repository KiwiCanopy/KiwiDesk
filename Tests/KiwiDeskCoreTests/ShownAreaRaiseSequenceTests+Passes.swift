import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Which pass a float rides, and what leaving a tile owes (#3826).
extension ShownAreaRaiseSequenceTests {
    /// Set order is the hash's, so four Spaces tell a sort from luck.
    @Test("Shown Spaces are raised by id, whatever screen shows them")
    func shownPassesSortByID() throws {
        let (core, _) = try makeCore(stacking: [])
        for number in [6, 4, 5] {
            let display = Display(
                id: DisplayID(UInt32(10 + number)),
                name: "Side \(number)",
                frame: CGRect(
                    x: 3440 * number,
                    y: 0,
                    width: 1920,
                    height: 1080
                )
            )
            core.state.workspaces.upsertDisplay(display)
            core.state.workspaces.ensureSpace(SpaceID(number))
            let area = try #require(
                core.state.workspaces.placements(of: display.id).first
            )
            core.state.workspaces.assign(SpaceID(number), to: area.id)
            core.state.workspaces.show(SpaceID(number), on: area.id)
            add(UInt32(number), to: number, in: core)
            add(UInt32(number * 10), floating: true, to: number, in: core)
        }
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        #expect(
            core.floatRaisePasses(excluding: Self.tile).map(\.ids)
                == [30, 40, 50, 60].map { [WindowID($0)] }
        )
    }

    /// Its home is hidden behind the Space its area shows.
    @Test("A sticky float rides the Space it is drawn on")
    func stickyRidesItsRenderSpace() throws {
        let (core, _) = try makeCore(stacking: [])
        let right = try #require(
            core.state.workspaces.placements(of: DisplayID(7)).last
        )
        core.state.workspaces.ensureSpace(SpaceID(4))
        core.state.workspaces.assign(SpaceID(4), to: right.id)
        core.state.workspaces.show(SpaceID(3), on: right.id)
        add(60, floating: true, sticky: .display, to: 4, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        #expect(
            core.floatRaisePasses(excluding: Self.tile).map(\.ids)
                == [[Self.laneFloat, WindowID(60)]]
        )
    }

    /// The press follows the display first, so the report finds its
    /// Space active already and no follow raises for it.
    @Test("A click onto a float pays the area whose tile lost the key")
    func floatClickPaysTheAreaLeft() async throws {
        let (core, server) = try makeCore(
            stacking: [10, 3, 30, 1],
            active: 3
        )
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(1))
        core.handle(.windowFocused(WindowID(10)))
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    @Test("A commanded float focus pays the area whose tile lost the key")
    func commandedFloatPaysTheAreaLeft() async throws {
        let (core, server) = try makeCore(
            stacking: [10, 3, 30, 1],
            active: 3
        )
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(1))
        core.focusWindow(WindowID(10), refocusRetile: false, warp: false)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    /// The destination remembers the window already, so the focus
    /// command sees no change of its own.
    @Test(
        "A hover into another area pays the one whose tile lost the key",
        arguments: [false, true]
    )
    func hoverPaysTheAreaLeft(ontoFloat: Bool) async throws {
        let (core, server) = try makeCore(
            stacking: [10, 3, 30, 1],
            active: 3
        )
        let target = ontoFloat ? WindowID(10) : Self.tile
        if ontoFloat { add(10, floating: true, to: 1, in: core) }
        core.state.workspaces.focus(target, in: SpaceID(1))
        core.state.workspaces.activate(SpaceID(3))
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.handFollowFocus(to: target, in: SpaceID(1), warp: false)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused == target)
    }

    @Test("A hand-off that keeps the key owes no raise")
    func keptKeyOwesNothing() throws {
        let (core, _) = try makeCore(stacking: [1, 3, 30])
        core.handFollowFocus(to: Self.tile, in: SpaceID(1), warp: false)
        #expect(core.deferred.task(for: .floatRaise) == nil)
    }

    /// Plain float clicks re-sort no siblings.
    @Test("A click between one area's floats raises nothing")
    func floatClickWithinAnAreaIsFree() async throws {
        let (core, server) = try makeCore(stacking: [10, 11, 3, 30, 1])
        add(10, floating: true, to: 1, in: core)
        add(11, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.handle(.windowFocused(WindowID(11)))
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    /// Float 30 is drawn at no size, so nothing waits in the area left;
    /// 10, under its tile, shows a raise that ran anyway.
    @Test("Leaving an area that draws no float owes no raise")
    func leavingAnAreaWithoutADrawnFloatIsFree() async throws {
        let (core, server) = try makeCore(
            stacking: [11, 3, 1, 10, 30],
            active: 3
        )
        add(10, floating: true, to: 1, in: core)
        add(11, floating: true, to: 1, in: core)
        core.windowServer.readWindowBounds = { id in
            id == Self.laneFloat
                ? .zero : CGRect(x: 100, y: 100, width: 400, height: 300)
        }
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(1))
        core.handle(.windowFocused(WindowID(11)))
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    /// The active Space holds a float too, so the other area's rides a
    /// pass that is not the last one.
    /// Float 10 stays put, under the key tile (#2284).
    @Test("Another area's float is an echo while both areas raise")
    func everyPassIsStamped() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1, 10])
        add(10, floating: true, to: 1, in: core)
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try #require(core.zOrderRestoresInFlight > 0)
        core.handle(.windowFocused(Self.laneFloat))
        #expect(core.deferred.task(for: .focusFollow) == nil)
        let workspaces = core.state.workspaces
        #expect(workspaces.activeSpace == SpaceID(1))
        #expect(workspaces.lastFocused == Self.tile)
        #expect(workspaces[SpaceID(3)]?.focused == Self.laneTile)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.focusedWindowID == Self.tile)
    }
}
