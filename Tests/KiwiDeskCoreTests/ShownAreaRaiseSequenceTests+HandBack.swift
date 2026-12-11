import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The focus a float raise hands back, and the Desktop settle's raise
/// (#3826).
extension ShownAreaRaiseSequenceTests {
    /// The window the key cannot leave for keeps the raise owed, so
    /// scheduling on a refusal repeats for good.
    @Test(
        "A refused hand-back schedules no further raise",
        arguments: [false, true]
    )
    func refusedHandBackEnds(drains: Bool) async throws {
        let (core, server) = try makeCore(
            stacking: [3, 33, 30, 1],
            active: 3
        )
        if drains {
            add(33, to: 3, in: core)
            core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        }
        core.windowIsOnScreen = { $0 == Self.tile ? false : nil }
        core.state.workspaces.activate(SpaceID(1))
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        for _ in 0..<400 where core.zOrderRestoresInFlight > 0 {
            try await Task.sleep(for: .milliseconds(5))
        }
        #expect(core.zOrderRestoresInFlight == 0)
        #expect(core.deferred.task(for: .floatRaise) == nil)
        #expect(server.raised == (drains ? [Self.laneFloat] : []))
        core.deferred.cancel(.floatRaise)
    }

    /// The focus raise lands late, and until it does the old key tile
    /// beats every quiet raise on its own area (#2985).
    @Test("A follow lifts the float over the tile the key leaves")
    func followWaitsForTheKey() async throws {
        let (core, server) = try makeCore(
            stacking: [3, 30, 1],
            active: 3
        )
        server.pinned = Self.laneTile
        server.key(Self.tile, after: 0.05)
        core.followSwitch(to: SpaceID(1), focusing: Self.tile)
        try await settle(core)
        server.clock += 1
        #expect(
            server.stacking() == [Self.tile, Self.laneFloat, Self.laneTile]
        )
    }

    @Test("A landing with nothing to lift leaves an owed raise standing")
    func emptyLandingKeepsTheDebt() throws {
        let (core, _) = try makeCore(stacking: [30, 1])
        core.state.workspaces.remove(Self.laneTile)
        core.floatRaiseDebt.owed = Self.tile
        core.raiseLandingFloats(thenFocus: Self.tile)
        #expect(core.floatRaiseDebt.owed == Self.tile)
    }

    /// The active Space has no plane, but the other area does.
    @Test("A focused float on a Space with no tile pays the other area")
    func floatWithNoPlanePays() async throws {
        let (core, server) = try makeCore(stacking: [10, 3, 30])
        core.state.workspaces.remove(Self.tile)
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        #expect(core.raiseFloatsForFocusedFloat())
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    /// No press moved the active Space first, so the raise the report
    /// scheduled still reads the float left as its anchor.
    @Test("A raise scheduled off a lone float takes no focus back")
    func reportOffALoneFloatKeepsTheFocus() async throws {
        let (core, _) = try makeCore(stacking: [3, 10, 30])
        core.state.workspaces.remove(Self.tile)
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        core.handle(.windowFocused(Self.laneTile))
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        try #require(core.focusedWindowID == WindowID(10))
        try await settle(core)
        core.deferred.cancel(.focusFollow)
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
    }

    @Test("A settle under a sticky visitor hands it no focus")
    func settleUnderAVisitorRaisesNothing() async throws {
        let (core, server) = try makeCore(stacking: [50, 3, 30, 1])
        add(50, floating: true, sticky: .global, to: 3, in: core)
        core.state.workspaces.focus(WindowID(50), in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(2))
        try #require(core.activeSpace?.focused == nil)
        try #require(core.focusedWindowID == WindowID(50))
        core.desktopSettle(ifStill: nil)
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    @Test("A settle that re-asserts the focus lifts the other area")
    func settleLifts() async throws {
        let (core, server) = try makeCore(stacking: [1, 3, 30])
        core.desktopSettle(ifStill: nil)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    enum StandDown: CaseIterable {
        case owed, departed, fullScreen, refused
    }

    /// Each arm keeps the focus where macOS put it, which the raise's
    /// hand-back would undo (#1207, #1364, #670, #1345).
    @Test(
        "A settle that re-asserts no focus raises nothing",
        arguments: StandDown.allCases
    )
    func settleStandsDown(arm: StandDown) async throws {
        let (core, server) = try makeCore(stacking: [1, 3, 30])
        switch arm {
        case .owed:
            core.desktopMemory.returnFocus.record(WindowID(99))
        case .departed:
            core.fileSwitchDeparture(Self.tile)
        case .fullScreen:
            core.state.windows.setFullscreen(Self.tile, true)
        case .refused:
            core.windowIsOnScreen = { $0 == Self.tile ? false : nil }
        }
        core.desktopSettle(ifStill: nil)
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    @Test("A return focus paid after the settle lifts the other area")
    func latePaymentLifts() async throws {
        let (core, server) = try makeCore(stacking: [1, 3, 30])
        core.desktopMemory.returnFocus.record(Self.tile)
        var effects = AppliedEffects()
        effects.paidReturningFocus = true
        core.payReturningFocus(arrived: Self.tile, effects: effects)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    @Test("A settle under a focused float lifts the other area")
    func settleUnderAFloatLifts() async throws {
        let (core, server) = try makeCore(stacking: [10, 3, 30, 1])
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        core.desktopSettle(ifStill: nil)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.focusedWindowID == WindowID(10))
    }

    @Test("A settle on an empty Space lifts the other area, yielding none")
    func settleOnAnEmptySpaceLifts() async throws {
        let (core, server) = try makeCore(stacking: [1, 3, 30])
        core.state.workspaces.activate(SpaceID(2))
        var yields = 0
        core.desktopYield.focus = {
            yields += 1
            return nil
        }
        core.desktopSettle(ifStill: nil)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(yields == 0)
    }

    /// Nothing focused is a value too, so a revert puts it back.
    @Test("A reverted echo leaves trackers that held nothing empty")
    func revertRestoresNothing() throws {
        var spaces = WorkspaceManager()
        spaces.ensureSpace(SpaceID(3))
        spaces.add(Self.laneTile, to: SpaceID(3))
        spaces.add(Self.laneFloat, to: SpaceID(3))
        let before = spaces.trackers(of: SpaceID(3))
        try #require(before.focused == nil && before.lastFocused == nil)
        spaces.focus(Self.laneTile, in: SpaceID(3))
        spaces.focus(Self.laneFloat, in: SpaceID(3))
        try #require(spaces.focusReturnCandidate == Self.laneTile)
        spaces.restore(before)
        #expect(spaces[SpaceID(3)]?.focused == nil)
        #expect(spaces.lastFocused == nil)
        #expect(spaces.focusReturnCandidate == nil)
    }
}
