import Foundation
import Testing

@testable import KiwiDeskCore

/// What `focus_space_or_lineup_last` reverts around a macOS Desktop
/// switch and a temporary Space's end (#3821, owner rulings
/// 2026-12-10).
@Suite("Last switch, Desktops and temporary Spaces (#3821)", .serialized)
@MainActor
struct LastSwitchDesktopTests {
    private let left = DisplayID(1)
    private let right = DisplayID(2)

    /// Spaces 1 and 2 on the main screen, 3 and 4 on the other, each
    /// on its first Desktop; each second Desktop remembers the other
    /// Space of its screen.
    private func makeCore() -> KiwiCore {
        let core = makeAuthorityCore()
        connectAuthority(
            core,
            [authorityDisplay(1, "A"), authorityDisplay(2, "B", x: 100)]
        )
        pinTwoDisplays(core)
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: 10,
            secondaryCurrent: 20
        )
        for (space, screen) in [(1, left), (2, left), (3, right), (4, right)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: screen)
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(3), on: right)
        core.lastDesktop = .number(1)
        core.desktopMemory.lastDisplaySpaces = ["UUID-A": 10, "UUID-B": 20]
        core.desktopMemory.virtualSpaces[.number(2)] = SpaceID(2)
        core.desktopMemory.virtualSpaces[.number(4)] = SpaceID(4)
        core.noteSpaceVisits()
        return core
    }

    private func shown(_ core: KiwiCore) -> [SpaceID?] {
        [left, right].map { core.state.workspaces.activeSpace(on: $0) }
    }

    private func swipe(_ core: KiwiCore, main: UInt64, other: UInt64) {
        core.desktopMemory.topology.pinnedSpaces = authorityTopology(
            mainCurrent: main,
            secondaryCurrent: other
        )
        core.handleDesktopChange()
    }

    @Test("a swipe on another screen leaves the last switch")
    func secondarySwipe() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        core.execute("focus_space", args: [.string("2")])
        swipe(core, main: 10, other: 21)
        #expect(shown(core) == [SpaceID(2), SpaceID(4)])
        core.execute(LineupDesk.verb)
        #expect(shown(core) == [SpaceID(1), SpaceID(4)])
    }

    @Test("a swipe on the main screen leaves the last switch")
    func mainSwipe() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        core.execute("focus_space", args: [.string("4")])
        core.execute("focus_space", args: [.string("1")])
        swipe(core, main: 11, other: 20)
        #expect(shown(core) == [SpaceID(2), SpaceID(4)])
        core.execute(LineupDesk.verb)
        #expect(shown(core) == [SpaceID(2), SpaceID(3)])
    }

    @Test("a switch after the swipe counts again")
    func countsAfterwards() {
        defer { resetAuthorityOverrides() }
        let core = makeCore()
        swipe(core, main: 10, other: 21)
        core.execute("focus_space", args: [.string("2")])
        core.execute(LineupDesk.verb)
        #expect(shown(core) == [SpaceID(1), SpaceID(4)])
    }

    /// The Space the last switch left no longer exists, so the press
    /// refuses rather than reaching further back.
    @Test("a press after an empty temporary Space refuses")
    func temporarySpaceGone() throws {
        let core = try HeldSpaceDesk().docked()
        core.execute("focus_space", args: [.string("1")])
        core.execute("focus_space", args: [.string("12")])
        try #require(core.isTemporary(SpaceID(12)))
        core.execute("focus_space", args: [.string("1")])
        try #require(core.state.workspaces[SpaceID(12)] == nil)
        #expect(!core.execute(LineupDesk.verb).isSuccess)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }
}
