import Foundation
import Testing

@testable import KiwiDeskCore

/// `focus_space_temporary` (#4530) on `HeldSpaceDesk`: the live order
/// counts, never the number in a name.
@Suite("Going through the temporary Spaces (#4530)", .serialized)
@MainActor
struct TemporarySpaceStepTests {
    private let desk = HeldSpaceDesk()

    private func shown(_ core: KiwiCore) -> String? {
        core.state.workspaces.activeSpace?.raw
    }

    private func press(_ core: KiwiCore) -> CommandResponse {
        core.execute("focus_space_temporary")
    }

    private func go(_ core: KiwiCore, _ space: String) {
        core.execute("focus_space", args: [.string(space)])
    }

    /// `1 T3 2 T1 3 T2 4 T4`, the owner's example, a window in each
    /// temporary one: 1 and 2 on one screen, 3 and 4 on the other.
    private func four() throws -> KiwiCore {
        let core = try desk.docked()
        for (name, neighbor) in [("T1", 2), ("T2", 3), ("T3", 1), ("T4", 4)] {
            let made = core.makeSpace(beside: SpaceID(neighbor))
            try #require(made?.raw == name)
            let window = 30 + neighbor
            core.state.windows.upsert(desk.window(window))
            core.state.workspaces.add(
                WindowID(UInt32(window)),
                to: SpaceID(name)
            )
        }
        try #require(
            core.state.workspaces.allSpaces.map(\.id.raw)
                == ["1", "T3", "2", "T1", "3", "T2", "4", "T4"]
        )
        return core
    }

    @Test("From a temporary Space it takes the next in the list, around")
    func byTheListsOrder() throws {
        let core = try four()
        go(core, "T4")
        for expected in ["T3", "T1", "T2", "T4", "T3"] {
            #expect(press(core).isSuccess)
            #expect(shown(core) == expected)
        }
    }

    @Test("From any other Space it takes the one used last")
    func fromElsewhereTheLastUsed() throws {
        let core = try four()
        for space in ["T4", "T2", "1", "3", "2"] { go(core, space) }
        #expect(press(core).isSuccess)
        #expect(shown(core) == "T2")
    }

    @Test("With none visited it takes the first in the list")
    func neverVisited() throws {
        let core = try four()
        go(core, "2")
        #expect(press(core).isSuccess)
        #expect(shown(core) == "T3")
    }

    @Test("With none there it makes one beside the current Space")
    func makesOne() throws {
        let core = try desk.docked()
        go(core, "3")
        #expect(press(core).isSuccess)
        #expect(shown(core) == "T1")
        #expect(
            core.state.workspaces.allSpaces.map(\.id.raw)
                == ["1", "2", "3", "T1", "4"]
        )
    }

    @Test("On the only one it stays and makes no second")
    func onlyOne() throws {
        let core = try desk.docked()
        #expect(press(core).isSuccess)
        #expect(!press(core).isSuccess)
        #expect(shown(core) == "T1")
        #expect(core.liveTemporarySpaces == ["T1"])
    }

    @Test("A kept T Space is none of them, a temporary number is one")
    func realStateDecides() throws {
        let core = try four()
        #expect(core.addSpaceToProfile("T1"))
        core.execute("create_space", args: [.string("9")])
        #expect(core.steppedTemporarySpaces == ["T3", "T2", "T4", "9"])
    }

    @Test("The Space a heal made for a screen is skipped")
    func healSeedIsSkipped() throws {
        let core = try four()
        core.healedSpaces[desk.dell.fingerprint] = "T4"
        core.spacePins["T4"] = desk.dell.fingerprint
        try #require(core.standingHealSeeds.contains("T4"))
        #expect(core.steppedTemporarySpaces == ["T3", "T1", "T2"])
    }

    @Test("With no arrangement live, and while the config loads, it refuses")
    func refusals() throws {
        let bare = try LineupDesk.make().core
        try #require(bare.liveHome == nil)
        let core = try desk.docked()
        core.configLoading = true
        for refusing in [bare, core] {
            let before = refusing.state.workspaces.allSpaces.count
            #expect(!press(refusing).isSuccess)
            #expect(refusing.state.workspaces.allSpaces.count == before)
        }
    }
}
