import Foundation
import Testing

@testable import KiwiDeskCore

/// Where a New Space stands (#4530), on `HeldSpaceDesk`: right behind
/// the Space it was made from, through every reorder after.
@Suite("New Space place (#4530)", .serialized)
@MainActor
struct NewSpacePlaceTests {
    private let desk = HeldSpaceDesk()

    private func order(_ core: KiwiCore) -> [String] {
        core.state.workspaces.allSpaces.map(\.id.raw)
    }

    @Test("The newest stands nearest, under the lowest free name")
    func newestNearest() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let first = try #require(core.makeSpace(beside: SpaceID(2)))
        let second = try #require(core.makeSpace(beside: SpaceID(2)))
        #expect([first.raw, second.raw] == ["T1", "T2"])
        #expect(order(core) == ["1", "2", "T2", "T1", "3", "4"])
        core.execute("delete_space", args: [.string("T1")])
        #expect(core.makeSpace(beside: SpaceID(2)) == first)
    }

    @Test("A profile's own T1 is taken")
    func declaredNameIsTaken() throws {
        let core = try desk.docked()
        core.execute(
            "create_space",
            args: [.string("T1"), .string("profile")]
        )
        try #require(!core.isTemporary(SpaceID("T1")))
        #expect(core.makeSpace(beside: SpaceID(2)) == SpaceID("T2"))
    }

    @Test("Behind a held Space it goes ahead of the held ones")
    func behindAHeldOne() throws {
        let core = try desk.docked()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(order(core) == ["1", "2", "3", "5", "6"])
        let space = try #require(core.makeSpace(beside: SpaceID(5)))
        #expect(order(core) == ["1", "2", "3", space.raw, "5", "6"])
    }

    @Test("The Space overview makes it behind the one given, unshown")
    func fromTheOverview() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let made = core.newSpaceInPlace(beside: SpaceID(1))
        #expect(made == SpaceID("T1"))
        #expect(order(core) == ["1", "T1", "2", "3", "4"])
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
        #expect(core.newSpaceInPlace(beside: "gone") == nil)
        core.configLoading = true
        #expect(core.newSpaceInPlace(beside: SpaceID(1)) == nil)
        core.configLoading = false
        #expect(order(core) == ["1", "T1", "2", "3", "4"])
    }

    @Test("It is marked temporary only under a live arrangement")
    func marked() throws {
        #expect(try desk.docked().temporarySymbol == "hourglass")
        let fresh = makeTestCore()
        try #require(fresh.liveHome == nil)
        #expect(fresh.temporarySymbol == nil)
    }

    @Test("The bar menu makes it behind the clicked Space, unshown")
    func fromTheBar() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let row = try #require(core.spaceLifecycleRows(SpaceID(1)).first)
        guard case .action(let act) = row.kind else {
            Issue.record("New Space is no action row")
            return
        }
        act()
        #expect(order(core) == ["1", "T1", "2", "3", "4"])
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
    }

    @Test("It keeps its place through a load, a Save and a restart")
    func keepsItsPlace() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let space = try #require(core.makeSpace(beside: SpaceID(2)))
        let expected = ["1", "2", space.raw, "3", "4"]
        core.execute("load_profile", args: [.string("desk")])
        #expect(order(core) == expected)
        try core.commitDraft(
            core.guiConfigSeed(),
            toProfile: "desk",
            applyingModesFor: [],
            liveRenames: [:]
        )
        #expect(order(core) == expected)
        core.loadConfig()
        #expect(order(core) == expected)
        let restart = HeldSpaceRestartTests()
        let next = restart.boot(
            from: core,
            screens: [desk.builtIn, desk.dell],
            profile: "desk",
            session: try restart.crossed(core.sessionSnapshot())
        )
        #expect(order(next) == expected)
    }

    @Test("It moves along with the Space it stands behind")
    func movesAlong() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let space = try #require(core.makeSpace(beside: SpaceID(2)))
        var config = core.guiConfigSeed()
        config.spaces = [2, 1, 3, 4].map { SpaceID($0) }
        try core.commitDraft(
            config,
            toProfile: "desk",
            applyingModesFor: [],
            liveRenames: [:]
        )
        #expect(order(core) == ["2", space.raw, "1", "3", "4"])
    }

    @Test("Its neighbour deleted, it stays behind the one before")
    func neighbourDeleted() throws {
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("2")])
        let space = try #require(core.makeSpace(beside: SpaceID(2)))
        core.execute("delete_space", args: [.string("2")])
        #expect(order(core) == ["1", space.raw, "3", "4"])
    }
}
