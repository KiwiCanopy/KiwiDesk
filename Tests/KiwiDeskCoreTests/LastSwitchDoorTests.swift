import Foundation
import Testing

@testable import KiwiDeskCore

/// Every act that shows a Space is a switch
/// `focus_space_or_lineup_last` reverts, and a show nobody asked for
/// is none (#3821 ruling 24). `SpaceShowDoorCensusTests` holds which
/// doors there are.
@Suite("Last switch, door by door (#3821)", .serialized)
@MainActor
struct LastSwitchDoorTests {
    /// Window 21 in Space 6, hidden behind 2 in the right area.
    private func makeDesk() throws -> LineupDesk {
        let desk = try LineupDesk.make()
        let window = WindowID(21)
        desk.core.state.windows.upsert(
            ManagedWindow(id: window, pid: 1, appName: "A")
        )
        desk.core.state.workspaces.add(window, to: SpaceID(6))
        desk.core.state.workspaces.focus(window, in: SpaceID(6))
        return desk
    }

    private func comesBack(_ desk: LineupDesk) throws {
        try #require(desk.shown == ["1", "6"])
        #expect(desk.press() == ["1", "2"])
        #expect(desk.focused == "1")
        #expect(desk.press() == ["1", "6"])
    }

    @Test("a focus that follows a window into its Space")
    func focusFollow() throws {
        let desk = try makeDesk()
        desk.core.landFocusFollow(WindowID(21), on: SpaceID(6))
        try comesBack(desk)
    }

    @Test("a command that follows a window into its Space")
    func followSwitch() throws {
        let desk = try makeDesk()
        desk.core.followSwitch(to: SpaceID(6), focusing: WindowID(21))
        try comesBack(desk)
    }

    @Test("a drag held over a Space in the Space Bar")
    func spaceBarSpring() throws {
        let desk = try makeDesk()
        let dragged = WindowID(22)
        desk.core.state.windows.upsert(
            ManagedWindow(id: dragged, pid: 2, appName: "B")
        )
        desk.core.state.workspaces.add(dragged, to: SpaceID(1))
        #expect(desk.core.spaceBarDrop.spring(SpaceID(6), dragged))
        try comesBack(desk)
    }

    /// Space 4 moves to the built-in and shows there, over 1.
    @Test("a Space moved to another screen")
    func moveToDisplay() throws {
        let screens = HeldSpaceDesk()
        let core = try screens.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        let response = core.execute(
            "move_space_to_display",
            args: [.string("4"), .string(screens.builtIn.name)]
        )
        try #require(response.isSuccess)
        try #require(core.state.workspaces.activeSpace == SpaceID(4))
        core.execute(LineupDesk.verb)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }

    /// Space 3 was on screen on the DELL, where it cannot come back.
    @Test("a shown Space moved to another screen")
    func moveShownToDisplay() throws {
        let screens = HeldSpaceDesk()
        let core = try screens.docked()
        core.execute("focus_space", args: [.string("1")])
        core.execute("focus_space", args: [.string("3")])
        let response = core.execute(
            "move_space_to_display",
            args: [.string("3"), .string(screens.builtIn.name)]
        )
        try #require(response.isSuccess)
        let before = core.spaceHistory.lastSwitch.before
        #expect(Array(before.values) == [SpaceID(1)])
        #expect(before.keys.map(\.display) == [screens.builtIn.id])
    }

    /// The #2002 desk on one screen, the user gone from 3 to 1, the
    /// close refused and our follow on 2, with the switch before it.
    private func followed(
        _ fixture: DelayedCloseFixture
    ) throws -> (KiwiCore, LastSwitch) {
        let (core, _) = fixture.makeCore()
        // The fixture has no screen, and a switch is an area's.
        let screen = HeldSpaceDesk().builtIn
        core.state.workspaces.upsertDisplay(screen)
        for space in core.state.workspaces.allSpaces {
            core.state.workspaces.assign(space.id, to: screen.id)
        }
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        core.handle(.windowFocused(fixture.closing))
        let switched = core.spaceHistory.lastSwitch
        try #require(Array(switched.before.values) == [SpaceID(3)])
        fixture.refuse(core)
        fixture.keySuccessor(core)
        let follow = core.spaceHistory.lastSwitch.before
        try #require(Array(follow.values) == [SpaceID(1)])
        return (core, switched)
    }

    /// Our follow of the same app's window, and the return the close
    /// owes, are both no act of the user's (#2002).
    @Test("a close confirmed late keeps the switch before it")
    func delayedClose() throws {
        let fixture = DelayedCloseFixture()
        let (core, switched) = try followed(fixture)
        defer { fixture.tearDown() }
        fixture.confirmClose(core)
        try #require(core.state.workspaces.activeSpace == "1")
        #expect(core.spaceHistory.lastSwitch == switched)
    }

    /// The user stays on 2, so a press goes back to 1.
    @Test("a return that stands down keeps the follow's switch")
    func delayedCloseStandsDown() throws {
        let fixture = DelayedCloseFixture()
        let (core, _) = try followed(fixture)
        defer { fixture.tearDown() }
        core.eventLoop.ownKeyWindow = {
            OwnKeyWindowReading(number: 7, isDialog: true)
        }
        fixture.confirmClose(core)
        try #require(core.state.workspaces.activeSpace == "2")
        let before = core.spaceHistory.lastSwitch.before
        #expect(Array(before.values) == [SpaceID(1)])
    }

    /// A renumbered Space stands in for any change since: a switch
    /// that commands no focus leaves the return owed.
    @Test("a record changed after the follow outlives the return")
    func changedAfterTheFollow() throws {
        let fixture = DelayedCloseFixture()
        let (core, _) = try followed(fixture)
        defer { fixture.tearDown() }
        var later = core.spaceHistory.lastSwitch
        later.rekey("1", to: "2")
        core.spaceHistory.lastSwitch = later
        fixture.confirmClose(core)
        try #require(core.state.workspaces.activeSpace == "1")
        #expect(core.spaceHistory.lastSwitch == later)
    }

    /// The resolve and the retile may place Spaces anew on their own.
    @Test("a Space a pass shows by itself is no switch")
    func passShows() throws {
        let desk = try makeDesk()
        desk.go("3")
        desk.core.state.workspaces.show(SpaceID(6), on: desk.areas[1])
        desk.core.resolveSpaceDisplays()
        desk.core.retile()
        desk.core.noteSpaceVisits()
        #expect(
            Array(desk.core.spaceHistory.lastSwitch.before.values)
                == [SpaceID(2)]
        )
    }
}
