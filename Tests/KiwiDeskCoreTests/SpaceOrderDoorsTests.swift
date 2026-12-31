import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The Space order each door leaves, with held Spaces standing
/// behind the declared ones (#4530). Driven through the doors alone,
/// so the order is pinned whatever function writes it.
/// `LuaSpaceOrderTests` holds the `init.lua` door and
/// `HeldSpaceOrderTests` the numbers a hold hands out.
@Suite("The Space order through every door (#4530)", .serialized)
@MainActor
struct SpaceOrderDoorsTests {
    private let desk = HeldSpaceDesk()

    private func order(_ core: KiwiCore) -> [String] {
        core.state.workspaces.allSpaces.map(\.id.raw)
    }

    /// On `solo` alone, the DELL's 3 and 4 held as 5 and 6.
    private func undocked() throws -> KiwiCore {
        let core = try desk.docked()
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.profiles.currentName == "solo")
        try #require(order(core) == ["1", "2", "3", "5", "6"])
        return core
    }

    /// `undocked`, its settings in `gui.json`, which the verbs ask for.
    private func managed() throws -> KiwiCore {
        let core = try undocked()
        try core.guiConfigStore.save(GuiConfig())
        core.execute("load_profile", args: [.string("solo")])
        try #require(core.isGuiManaged)
        try #require(order(core) == ["1", "2", "3", "5", "6"])
        return core
    }

    private func save(_ spaces: [SpaceID], on core: KiwiCore) throws {
        var config = core.guiConfigSeed()
        config.spaces = spaces
        try core.commitDraft(
            config,
            toProfile: "solo",
            applyingModesFor: [],
            liveRenames: [:]
        )
    }

    // MARK: - Profile load

    @Test("A switch takes the profile's own order")
    func switchTakesTheProfilesOrder() throws {
        let core = try desk.docked()
        // Pinned as `desk` is, or the heal seeds a Space on the DELL.
        let dell = desk.dell.fingerprint
        try core.profiles.write(
            desk.profile(
                "flip",
                screens: [desk.builtIn.fingerprint, dell],
                spaces: [4, 2, 1, 3].map { SpaceID($0) },
                pins: [SpaceID(3): dell, SpaceID(4): dell]
            )
        )
        core.execute("load_profile", args: [.string("flip")])
        #expect(order(core) == ["4", "2", "1", "3"])
    }

    @Test("Loading the live profile again changes nothing")
    func sameProfileLoadChangesNothing() throws {
        let core = try undocked()
        for _ in 0..<2 {
            core.execute("load_profile", args: [.string("solo")])
            #expect(order(core) == ["1", "2", "3", "5", "6"])
        }
    }

    /// `five` claims the held 5, which moves on to 7 and stays ahead
    /// of 6; the two new Spaces come in ahead of both.
    @Test("A profile with more Spaces puts them ahead of held ones")
    func newDeclaredSpacesLeadTheHeld() throws {
        let core = try undocked()
        try core.profiles.write(desk.fiveSpaces())
        core.execute("load_profile", args: [.string("five")])
        #expect(order(core) == ["1", "2", "3", "4", "5", "7", "6"])
    }

    /// `gui.json`'s list can be another profile's.
    @Test("The first profile of a session leads what gui.json seeded")
    func firstApplyLeads() throws {
        let core = try desk.docked()
        let fresh = makeTestCore(configDirectory: core.configDirectory)
        var config = GuiConfig()
        config.spaces = ["old", "2", "x"].map { SpaceID($0) }
        fresh.seedGuiSpaces(config)
        try #require(fresh.liveHome == nil)
        fresh.handle(.displaysChanged([desk.builtIn, desk.dell]))
        try #require(fresh.profiles.currentName == "desk")
        #expect(Array(order(fresh).prefix(4)) == ["1", "2", "3", "4"])
        #expect(order(fresh).contains("old"))
    }

    @Test("A Standard takes its own order, held Spaces last")
    func standardTakesItsOrder() throws {
        let core = try undocked()
        try save([3, 1, 2].map { SpaceID($0) }, on: core)
        let composed = try #require(
            ProfileComposition.compose(
                displays: core.state.workspaces.allDisplays,
                mainID: nil
            )
        )
        core.apply(composed: composed, forceRetile: true)
        let own = composed.spaces.map(\.raw)
        #expect(Array(order(core).prefix(own.count)) == own)
        let rest = order(core).dropFirst(own.count)
        #expect(!rest.isEmpty)
        #expect(rest.allSatisfy { core.state.heldSpaces[SpaceID($0)] != nil })
    }

    // MARK: - Settings and gui.json

    @Test("A Save takes the draft's order, held Spaces last")
    func saveTakesTheDraftsOrder() throws {
        let core = try undocked()
        try save([3, 1, 2].map { SpaceID($0) }, on: core)
        #expect(order(core) == ["3", "1", "2", "5", "6"])
    }

    @Test("A Space a Save adds or drops leaves held Spaces last")
    func saveAddsAndDrops() throws {
        let core = try undocked()
        try save(["1", "2", "3", "mail"].map { SpaceID($0) }, on: core)
        #expect(order(core) == ["1", "2", "3", "mail", "5", "6"])
        try save(["mail", "1", "3"].map { SpaceID($0) }, on: core)
        #expect(order(core) == ["mail", "1", "3", "5", "6"])
    }

    @Test("A reload keeps the saved order")
    func reloadKeepsTheOrder() throws {
        let core = try undocked()
        try save([3, 1, 2].map { SpaceID($0) }, on: core)
        try core.saveGuiConfig(
            core.guiConfigSeed(),
            keepingLiveModesExcept: []
        )
        try #require(core.isGuiManaged)
        let before = order(core)
        core.loadConfig()
        #expect(order(core) == before)
        #expect(before == ["3", "1", "2", "5", "6"])
    }

    /// The boot seed, with no profile behind it.
    @Test("gui.json's list is the order a boot seeds")
    func sidecarSeedsItsOrder() throws {
        let core = try undocked()
        var config = GuiConfig()
        config.spaces = [2, 3, 1].map { SpaceID($0) }
        core.seedGuiSpaces(config)
        #expect(order(core) == ["2", "3", "1", "5", "6"])
    }

    @Test("A reset ends on the first launch's order")
    func resetTakesTheStarterOrder() throws {
        let core = try undocked()
        try save([3, 1, 2].map { SpaceID($0) }, on: core)
        core.resetAllSettings(trash: {
            try FileManager.default.removeItem(at: $0)
        })
        let after = order(core)
        #expect(after.count > 1)
        #expect(after == core.starterSpaces().map(\.raw))
    }

    // MARK: - Verbs

    @Test(
        "move_space puts it at the place asked, held Spaces last",
        arguments: [
            ("3", 1, ["3", "1", "2"]),
            ("1", 2, ["2", "1", "3"]),
            ("1", 3, ["2", "3", "1"]),
        ]
    )
    func moveSpace(space: String, place: Int, expected: [String]) throws {
        let core = try managed()
        let args: [JSONValue] = [.string(space), .number(Double(place))]
        #expect(core.execute("move_space", args: args).isSuccess)
        #expect(order(core) == expected + ["5", "6"])
    }

    @Test("move_space leaves an unstored Space behind its neighbour")
    func moveSpaceKeepsNeighbours() throws {
        let core = try managed()
        core.execute("create_space", args: [.string("temp")])
        core.state.placeSpace("temp", after: "1")
        try #require(order(core) == ["1", "temp", "2", "3", "5", "6"])
        let args: [JSONValue] = [.string("3"), .number(2)]
        #expect(core.execute("move_space", args: args).isSuccess)
        #expect(order(core) == ["1", "temp", "3", "2", "5", "6"])
    }

    @Test("rename_space keeps the place")
    func renameKeepsThePlace() throws {
        let core = try managed()
        let args: [JSONValue] = [.string("2"), .string("mail")]
        #expect(core.execute("rename_space", args: args).isSuccess)
        #expect(order(core) == ["1", "mail", "3", "5", "6"])
    }

    @Test("Two Spaces trading names each keep their place")
    func swappedNamesKeepPlaces() throws {
        let core = try undocked()
        core.renameLiveSpaces([SpaceID(1): SpaceID(3), SpaceID(3): SpaceID(1)])
        #expect(order(core) == ["3", "2", "1", "5", "6"])
    }

    @Test("A Space made by its number goes last, ahead of held ones")
    func madeByItsNumber() throws {
        let core = try undocked()
        core.execute("create_space", args: [.string("9")])
        core.execute("create_space", args: [.string("8")])
        #expect(order(core) == ["1", "2", "3", "9", "8", "5", "6"])
    }

    @Test(
        "Any verb that makes one puts it ahead of the held ones",
        arguments: [
            "set_mode", "move_space_to_display", "pin_space_to_display",
        ]
    )
    func madeByAnyVerb(verb: String) throws {
        let core = try undocked()
        let mode = verb == "set_mode"
        let second: JSONValue = mode ? .string("bsp") : .number(1)
        #expect(core.execute(verb, args: [.string("9"), second]).isSuccess)
        #expect(order(core) == ["1", "2", "3", "9", "5", "6"])
    }

    // MARK: - Screens and restarts

    @Test("A screen unplugged and back leaves the order as it was")
    func unplugAndBack() throws {
        let core = try undocked()
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(core.profiles.currentName == "desk")
        #expect(core.state.heldSpaces.isEmpty)
        #expect(order(core) == ["1", "2", "3", "4"])
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(order(core) == ["1", "2", "3", "5", "6"])
    }

    /// Its hold ends only after the list is applied, so the list has
    /// to outrank "held Spaces last".
    @Test("A held Space going home under its name takes its place")
    func ownNameGoesHomeInPlace() throws {
        let core = try desk.docked(dellSpaces: [SpaceID(4), SpaceID(5)])
        var wide = try core.profiles.read(name: "wide")
        wide.spaces = [4, 1, 5, 2].map { SpaceID($0) }
        try core.profiles.write(wide)
        core.handle(.displaysChanged([desk.builtIn]))
        try #require(core.state.heldSpaces.keys.contains(SpaceID(4)))
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        #expect(core.profiles.currentName == "wide")
        #expect(order(core) == ["4", "1", "5", "2"])
    }

    @Test("A restart puts held Spaces back last, in their order")
    func restartKeepsTheOrder() throws {
        let core = try undocked()
        try save([3, 1, 2].map { SpaceID($0) }, on: core)
        let restart = HeldSpaceRestartTests()
        let next = restart.boot(
            from: core,
            screens: [desk.builtIn],
            profile: "solo",
            session: try restart.crossed(core.sessionSnapshot())
        )
        next.retile()
        #expect(order(next) == ["3", "1", "2", "5", "6"])
    }
}
