import Foundation
import Testing

@testable import KiwiDeskCore

/// A newer key is stale once KiwiDesk set the focus itself, through
/// whichever door, while folding or undoing a macOS report leaves it
/// alone (#3847).
extension ShownAreaRaiseSequenceTests {
    private func coreWithAKey() throws -> KiwiCore {
        let (core, _) = try makeCore(stacking: [3, 30, 1, 10])
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.handle(.windowFocused(Self.laneTile))
        core.deferred.cancel(.focusFollow)
        try #require(core.newerKey == Self.laneTile)
        return core
    }

    @Test("A focus KiwiDesk writes directly ends the newer key")
    func directWriteEndsTheKey() throws {
        let core = try coreWithAKey()
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        #expect(core.newerKey == nil)
    }

    @Test("A focus handed to a traveler ends the newer key")
    func travelerHandBackEndsTheKey() throws {
        let core = try coreWithAKey()
        core.state.workspaces.handFocusBack(toTraveler: WindowID(10))
        #expect(core.newerKey == nil)
    }

    /// Our own raise of the anchor reports late, behind the pick.
    @Test("The anchor's late echo leaves the newer key")
    func lateAnchorEchoKeepsTheKey() throws {
        let core = try coreWithAKey()
        core.stampSelfRaise(Self.tile, now: core.wallClock())
        core.handle(.windowFocused(Self.tile))
        try #require(core.state.workspaces.lastFocused == Self.tile)
        #expect(core.newerKey == Self.laneTile)
    }

    /// A quick terminal's app re-reports its main window late (#951),
    /// in the active Space or another.
    @Test(
        "A report a dismissed panel caused leaves the newer key",
        arguments: [1, 2]
    )
    func consumedReportKeepsTheKey(space: Int) throws {
        let core = try coreWithAKey()
        let terminal = Self.pid + 5
        add(12, pid: terminal, to: space, in: core)
        add(13, to: 2, in: core)
        core.state.workspaces.stampFocus(WindowID(13), in: SpaceID(2))
        core.ignoredPanel.active = [terminal]
        core.handle(.windowFocused(WindowID(12)))
        try #require(core.ignoredPanel.active.isEmpty)
        #expect(core.activeSpace?.focused == Self.tile)
        #expect(core.state.workspaces.lastFocused == Self.laneTile)
        #expect(core.newerKey == Self.laneTile)
        #expect(
            core.state.workspaces[SpaceID(2)]?.focused == WindowID(13)
        )
    }

    /// Window 10 sits in the active Space, 30 in another shown one, so
    /// each takes its own revert.
    @Test("A reverted raise echo leaves the newer key", arguments: [10, 30])
    func revertedEchoKeepsTheKey(float: UInt32) throws {
        let core = try coreWithAKey()
        core.zOrderRaiseEchoes[WindowID(float)] = core.wallClock()
        core.handle(.windowFocused(WindowID(float)))
        try #require(core.state.workspaces.lastFocused == Self.laneTile)
        #expect(core.newerKey == Self.laneTile)
    }
}
