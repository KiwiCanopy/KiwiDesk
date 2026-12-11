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

    /// Space 2 moves to the built-in and shows there, over 1.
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
