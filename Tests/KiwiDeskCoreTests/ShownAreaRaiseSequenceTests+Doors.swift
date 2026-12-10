import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The doors that move the key ahead of their own focus command, and
/// a key that moves while a raise runs (#3826).
extension ShownAreaRaiseSequenceTests {
    /// The filing made the successor the Space's focus already, so
    /// the focus command sees no change of its own.
    @Test(
        "A move or a trade into a shown area lifts its float",
        arguments: [false, true]
    )
    func moveIntoAShownAreaLifts(trade: Bool) async throws {
        let (core, server) = try makeCore(stacking: [1, 2, 30, 3])
        add(2, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.moveWindow(
            Self.tile,
            to: SpaceID(3),
            follow: false,
            trading: trade ? Self.laneTile : nil,
            origin: .act(in: nil)
        )
        try #require(core.state.workspaces.space(of: Self.tile) == SpaceID(3))
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused != Self.tile)
    }

    /// The report's follow is still due, so the active Space's anchor
    /// is the old focus and the drain lands under it.
    @Test("A raise still running takes no focus back from a newer key")
    func runningRaiseLeavesANewerKey() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        try #require(core.focusedWindowID == Self.tile)
        try await settle(core)
        try #require(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
    }

    /// A bare desktop click activates an area and leaves the key where
    /// it was, for as long as the user stays there (#2887).
    /// A trade animates, so its raise is usually owed to the rest.
    @Test(
        "A float traded under a focus without the key is lifted",
        arguments: [false, true]
    )
    func tradedFloatWithoutTheKeyIsLifted(moving: Bool) async throws {
        let (core, server) = try makeCore(
            stacking: [3, 1, 11, 10],
            active: 3
        )
        core.state.workspaces.remove(Self.laneFloat)
        core.state.windows.remove(Self.laneFloat)
        add(10, floating: true, to: 1, in: core)
        add(11, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.activate(SpaceID(1))
        try #require(core.focusedWindowID == WindowID(10))
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        core.floatRaiseDebt.restoresInFlight = moving ? 1 : 0
        core.raiseTradedFloat(
            FloatTrade(float: Self.tile, tiled: WindowID(11), filed: nil)
        )
        if moving {
            try #require(core.floatRaiseDebt.owed == WindowID(10))
            core.floatRaiseDebt.restoresInFlight = 0
            core.tiledPlaneCameToRest(restore: false, focusRaise: false)
        }
        try await settle(core)
        #expect(server.raised.contains(WindowID(11)))
    }

    /// A sticky float is no member the plain state gate counts.
    @Test("A float on a Space with no tile pays a sticky one elsewhere")
    func floatWithNoPlanePaysASticky() async throws {
        let (core, server) = try makeCore(stacking: [10, 3, 50])
        core.state.workspaces.remove(Self.tile)
        core.state.workspaces.remove(Self.laneFloat)
        core.state.windows.remove(Self.laneFloat)
        add(50, floating: true, sticky: .display, to: 3, in: core)
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        #expect(core.raiseFloatsForFocusedFloat())
        try await settle(core)
        #expect(server.raised == [WindowID(50)])
    }

    /// The settle just started a tiled restore, which a bump ends.
    @Test("A settle with nothing to lift supersedes no restore")
    func settleSupersedesNothing() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.state.workspaces.remove(Self.laneFloat)
        core.state.workspaces.activate(SpaceID(2))
        try #require(core.focusedWindowID == nil)
        let running = core.zOrderRaiseGeneration.value
        core.raiseFloatsAtSettle()
        #expect(core.zOrderRaiseGeneration.value == running)
    }

    /// A newer switch stashed it, so its keystrokes would go unseen
    /// (#463).
    @Test(
        "A hand-off gives no key to a window stashed since",
        arguments: [false, true]
    )
    func handOffSkipsAStashedWindow(stashed: Bool) throws {
        let (core, _) = try makeCore(stacking: [3, 30, 1], active: 3)
        core.state.workspaces.activate(SpaceID(2))
        let handOff = core.emptySwitchHandOff()
        try #require(handOff.window == Self.laneTile)
        if stashed {
            let right = try #require(
                core.state.workspaces.placements(of: DisplayID(7)).last
            )
            core.state.workspaces.ensureSpace(SpaceID(5))
            core.state.workspaces.assign(SpaceID(5), to: right.id)
            core.state.workspaces.show(SpaceID(5), on: right.id)
        }
        core.payEmptySwitch(handOff, raised: [Self.laneFloat])
        #expect(
            (core.zOrderRaiseEchoes[Self.laneTile] == nil) == stashed
        )
    }
}
