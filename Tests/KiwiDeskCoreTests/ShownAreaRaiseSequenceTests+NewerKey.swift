import ApplicationServices
import Foundation
import Testing

@testable import KiwiDeskCore

/// A focus another shown area's window took while a raise ran keeps
/// it: neither closing re-assert nor the echo revert writes the
/// active Space's focus back over it (#3847).
extension ShownAreaRaiseSequenceTests {
    @Test("A raise still running takes no focus back from a newer key")
    func runningRaiseLeavesANewerKey() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        try #require(core.focusedWindowID == Self.tile)
        try await settle(core)
        core.deferred.cancel(.focusFollow)
        try #require(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
    }

    /// With a float focused mid-drain, the restore owes it a raise
    /// whose hand-back would take the key as well.
    @Test(
        "A tiled restore takes no focus back from a newer key",
        arguments: [false, true]
    )
    func restoreLeavesANewerKey(underAFloat: Bool) async throws {
        let (core, server) = try makeCore(stacking: [3, 33, 30, 1, 11])
        add(33, to: 3, in: core)
        add(11, to: 1, in: core)
        add(10, floating: true, to: 1, in: core)
        core.eventLoop.elements[Self.pid]?[WindowID(11)] =
            AXUIElementCreateApplication(Self.pid)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.raiseSequentially(
            [WindowID(11)],
            thenFocus: Self.tile,
            above: [Self.tile]
        )
        if underAFloat {
            core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        }
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        try await settle(core)
        core.deferred.cancel(.focusFollow)
        try #require(server.raised.first == WindowID(11))
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
    }

    @Test("A reverted echo leaves the key where a newer focus put it")
    func revertLeavesANewerKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1, 10])
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.zOrderRaiseEchoes[WindowID(10)] = core.wallClock()
        core.handle(.windowFocused(WindowID(10)))
        #expect(core.activeSpace?.focused == Self.tile)
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
        #expect(core.state.workspaces.focusReturnCandidate == Self.tile)
    }

    /// The key sits on the echoed window only where the trackers had
    /// already parted, so the active Space's focus answers.
    @Test("A reverted echo never leaves the key on its own window")
    func revertOffTheEchoedWindow() throws {
        let (core, _) = try makeCore(stacking: [3, 1, 10])
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        core.state.workspaces.withSpace(SpaceID(1)) {
            $0.focused = Self.tile
        }
        core.zOrderRaiseEchoes[WindowID(10)] = core.wallClock()
        core.handle(.windowFocused(WindowID(10)))
        #expect(core.activeSpace?.focused == Self.tile)
        #expect(core.state.workspaces.lastFocused == Self.tile)
    }

    @Test("A dropped scrolling self-echo leaves a newer key alone")
    func selfEchoDropLeavesANewerKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1, 11])
        add(11, to: 1, in: core)
        core.state.workspaces.withSpace(SpaceID(1)) {
            $0.mode = .scrolling
        }
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.stampSelfRaise(WindowID(11), now: core.wallClock())
        core.handle(.windowFocused(WindowID(11)))
        #expect(core.activeSpace?.focused == Self.tile)
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
    }

    @Test("The newer key ends where the focus moves on")
    func newerKeyEnds() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        func take() throws {
            core.state.workspaces.activate(SpaceID(1))
            core.handle(.windowFocused(Self.laneTile))
            core.deferred.cancel(.focusFollow)
            try #require(core.newerKey == Self.laneTile)
        }
        try take()
        core.handle(.windowFocused(Self.tile))
        #expect(core.newerKey == nil)
        try take()
        core.focusWindow(Self.tile, refocusRetile: false, warp: false)
        #expect(core.newerKey == nil)
        try take()
        core.state.workspaces.activate(SpaceID(2))
        #expect(core.newerKey == nil)
        try take()
        core.handle(.windowRekeyed(Self.laneTile, WindowID(4)))
        #expect(core.newerKey == WindowID(4))
        core.handle(.windowDestroyed(WindowID(4), wasMinimized: false))
        add(4, to: 3, in: core)
        #expect(core.newerKey == nil)
    }

    /// A command back to the Space is newer than the key taken there.
    @Test("A Space activation ends the newer key", arguments: [1, 2])
    func activationEndsTheKey(space: Int) throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.newerKey == Self.laneTile)
        core.state.workspaces.activate(SpaceID(space))
        core.state.workspaces.activate(SpaceID(1))
        #expect(core.newerKey == nil)
    }

    /// Our own raise of the anchor is fresh, so its report is a
    /// self-echo, and the click says the user came back.
    @Test("A click back on the anchor ends the newer key")
    func clickBackEndsTheKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.newerKey == Self.laneTile)
        core.stampSelfRaise(Self.tile, now: core.wallClock())
        core.lastLeftClick = (
            core.wallClock(), CGPoint(x: 200, y: 200), Self.tile
        )
        core.handle(.windowFocused(Self.tile))
        #expect(core.newerKey == nil)
    }

    /// The click's own raise reports twice, the second time behind a
    /// `focus_space` made since.
    @Test("A clicked window's late echo is no newer key")
    func clickedEchoIsNoNewerKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.stampSelfRaise(Self.laneTile, now: core.wallClock())
        core.lastLeftClick = (
            core.wallClock(), CGPoint(x: 200, y: 200), Self.laneTile
        )
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        #expect(core.newerKey == nil)
    }

    @Test("A just moved window still ends the newer key as the anchor")
    func latchedAnchorEndsTheKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.moveLatch.stamp(Self.tile)
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.newerKey == Self.laneTile)
        core.handle(.windowFocused(Self.tile))
        #expect(core.raiseHandBack.newerKey == nil)
    }

    /// Its app re-reports it where macOS dropped the origin's refocus,
    /// which the move's settle heals (#482).
    @Test("A window just sent away is no newer key")
    func latchedReportIsNoNewerKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.moveLatch.stamp(Self.laneTile)
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        #expect(core.newerKey == nil)
    }

    /// Raising a window activates its app, which re-reports its old
    /// one, here in another area of the same screen (#465).
    @Test(
        "The app's old window is no newer key without a click",
        arguments: [false, true]
    )
    func siblingReReportIsNoNewerKey(clicked: Bool) throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.stampSelfRaise(Self.tile, now: core.wallClock())
        if clicked {
            core.lastLeftClick = (
                core.wallClock(), CGPoint(x: 200, y: 200), Self.laneTile
            )
        }
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        #expect(core.newerKey == (clicked ? Self.laneTile : nil))
    }

    /// A follow that declines activates no Space, so nothing else ends
    /// a key the user took and left again.
    @Test(
        "A newer key ends as its follow finds the app left",
        arguments: [(false, nil), (true, nil), (false, 0), (false, 60)]
    )
    func leftKeyEnds(raising: Bool, lentAge: Double?) async throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.handle(.windowFocused(Self.laneTile))
        try #require(core.newerKey == Self.laneTile)
        core.frontmostPIDProvider = { Self.pid + 1 }
        core.zOrderRestoresInFlight = raising ? 1 : 0
        core.raiseHandBack.lent[Self.pid + 1] = lentAge.map {
            core.wallClock().addingTimeInterval(-$0)
        }
        await core.deferred.task(for: .focusFollow)?.value
        #expect(
            core.newerKey == (raising || lentAge == 0 ? Self.laneTile : nil)
        )
    }

    /// Raises wait out the plane's animation, so no clock ends a key
    /// whose app is still in front.
    @Test("A newer key outlasts a long animation")
    func newerKeyOutlastsAnAnimation() async throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.handle(.windowFocused(Self.laneTile))
        let follow = try #require(core.deferred.task(for: .focusFollow))
        await follow.value
        let later = Date().addingTimeInterval(60)
        core.wallClock = { later }
        #expect(core.newerKey == Self.laneTile)
    }

    /// Our own raise's late report is no focus the user took.
    @Test("A self-echo outside the active Space is no newer key")
    func selfEchoIsNoNewerKey() throws {
        let (core, _) = try makeCore(stacking: [3, 1])
        core.stampSelfRaise(Self.laneTile, now: core.wallClock())
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        #expect(core.newerKey == nil)
    }
}
