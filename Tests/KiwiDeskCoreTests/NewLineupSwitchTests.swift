import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary lineup across a profile switch, a restart and its own
/// way into the profile (#4234).
@Suite("Temporary lineup switches and saves (#4234)", .serialized)
@MainActor
struct NewLineupSwitchTests {
    private let desk = HeldSpaceDesk()

    /// `desk` docked with Temp up on T1 and T2, a window in each while
    /// `used`.
    private func core(used: Bool = true) throws -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        #expect(core.execute("new_lineup").isSuccess)
        guard used else { return core }
        for (window, space) in [(30, "T1"), (31, "T2")] {
            core.state.windows.upsert(desk.window(window))
            core.state.workspaces.add(
                WindowID(UInt32(window)),
                to: SpaceID(space)
            )
        }
        return core
    }

    private func spaces(_ core: KiwiCore) -> Set<String> {
        Set(core.lineups.temporary.flatMap { $0.cells.values.map(\.raw) })
    }

    /// A two-screen profile whose own Spaces are T1 and T2.
    private func writeFive(_ core: KiwiCore) throws {
        try core.profiles.write(
            desk.profile(
                "five",
                screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
                spaces: ["T1", "T2"],
                pins: ["T2": desk.dell.fingerprint]
            )
        )
    }

    /// A profile of these screens that names neither T1 nor T2.
    private func writeOther(
        _ core: KiwiCore,
        lineups: [Lineup]? = nil
    ) throws {
        var other = desk.profile(
            "other",
            screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
            spaces: ["1", "3"],
            pins: ["3": desk.dell.fingerprint]
        )
        other.lineups = lineups
        try core.profiles.write(other)
    }

    @Test("a held Space's cell follows the number a later switch gives it")
    func heldRenumber() throws {
        let core = try core()
        try writeOther(core)
        try writeFive(core)
        core.execute("load_profile", args: [.string("other")])
        #expect(spaces(core) == ["T1", "T2"])
        core.execute("load_profile", args: [.string("five")])
        let held = Set(
            core.state.heldSpaces.filter {
                ["T1", "T2"].contains($0.value.name)
            }
            .keys.map(\.raw)
        )
        #expect(held.count == 2)
        #expect(held.isDisjoint(with: ["T1", "T2"]))
        #expect(spaces(core) == held)
    }

    /// A `T` name matches by chance, so both Spaces move off it with
    /// their windows (#4530) and the lineup follows.
    @Test("Spaces whose names the next profile has move, in the lineup")
    func namedByTheNextProfile() throws {
        let core = try core()
        try writeFive(core)
        core.execute("load_profile", args: [.string("five")])
        #expect(!core.isTemporary("T1"))
        #expect(core.state.workspaces["T1"]?.windows.isEmpty == true)
        #expect(core.state.workspaces["T3"]?.windows == [WindowID(30)])
        #expect(core.state.workspaces["T4"]?.windows == [WindowID(31)])
        #expect(spaces(core) == ["T3", "T4"])
    }

    @Test("empty Spaces the next profile names are its own")
    func emptyTrap() throws {
        let core = try core(used: false)
        try writeFive(core)
        core.execute("load_profile", args: [.string("five")])
        #expect(core.state.workspaces["T1"] != nil)
        #expect(core.lineups.temporary.isEmpty)
    }

    @Test("a stored Temp keeps the name")
    func storedTemp() throws {
        let core = try core()
        let stored = try #require(
            Lineup(
                name: "Temp",
                count: 2,
                cells: [ScreenSlotKey(count: 2, number: 1)!: "1"]
            )
        )
        try writeOther(core, lineups: [stored])
        core.execute("load_profile", args: [.string("other")])
        #expect(core.lineups.stored.map(\.name) == ["Temp"])
        #expect(core.lineups.temporary.map(\.name) == ["Temp 2"])
    }

    private func crossed(_ snapshot: StateSnapshot) throws -> StateSnapshot {
        try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(snapshot)
        )
    }

    private func boot(
        from a: KiwiCore,
        profile: String,
        session: StateSnapshot
    ) -> KiwiCore {
        let core = makeTestCore(configDirectory: a.configDirectory)
        core.handle(.displaysChanged([desk.builtIn, desk.dell]))
        core.execute("load_profile", args: [.string(profile)])
        for window in [30, 31] {
            core.state.windows.upsert(desk.window(window))
            core.state.workspaces.add(WindowID(UInt32(window)), to: "1")
        }
        core.arrangeBootDesk(session: session)
        return core
    }

    @Test("a restart brings it back, under the same profile alone")
    func restart() throws {
        let a = try core()
        let session = try crossed(a.sessionSnapshot())
        #expect(session.temporaryLineups?.map(\.name) == ["Temp"])
        let b = boot(from: a, profile: "desk", session: session)
        #expect(b.lineups.temporary.map(\.name) == ["Temp"])
        #expect(spaces(b) == ["T1", "T2"])
        try writeFive(a)
        let c = boot(from: a, profile: "five", session: session)
        #expect(c.lineups.temporary.isEmpty)
    }

    @Test("an unreadable record costs only itself")
    func unreadable() throws {
        let a = try core()
        let data = try JSONEncoder().encode(a.sessionSnapshot())
        var json = try #require(
            try JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        // The stored key, pinned: older files spell it so.
        #expect(json["temporaryLineups"] != nil)
        json["temporaryLineups"] = 7
        let read = try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONSerialization.data(withJSONObject: json)
        )
        #expect(read.temporaryLineups == nil)
        #expect(read.spaces.count == a.sessionSnapshot().spaces.count)
    }

    @Test("adding it writes its Spaces and the lineup once")
    func addToProfile() throws {
        let core = try core()
        var told = 0
        var storedAtTheAnnouncement: [String] = []
        core.onLiveProfileWritten = { edit, persisted in
            guard case .addLineup = edit, persisted else { return }
            told += 1
            storedAtTheAnnouncement = core.lineups.stored.map(\.name)
        }
        #expect(core.lineupScopeRefusal(of: "Temp") == nil)
        #expect(try core.addLineupToProfile("Temp").get() == "1")
        #expect(told == 1)
        #expect(storedAtTheAnnouncement == ["1"])
        #expect(core.lineups.temporary.isEmpty)
        #expect(!core.isTemporary("T1") && !core.isTemporary("T2"))
        let file = try core.profiles.read(name: "desk")
        #expect(file.orderedSpaces == ["1", "T1", "2", "3", "T2", "4"])
        #expect(core.runtimePins(of: file)["T2"] == desk.dell.fingerprint)
        let kept = try #require(file.lineups?.first)
        #expect(kept.name == "1")
        #expect(Set(kept.cells.values) == ["T1", "T2"])
        // Its cells are live, so it still shows.
        core.execute(
            "focus_spaces",
            args: [.array([.string("1"), .string("3")])]
        )
        let show = core.execute("focus_lineup", args: [.string("1")])
        #expect(show.isSuccess)
        #expect(core.state.workspaces.activeSpace == "T1")
    }

    @Test("the kept name is free in the draft and in Lua")
    func keptNameIsFree() throws {
        let core = try core()
        let one = try #require(
            Lineup(
                name: "1",
                count: 2,
                cells: [ScreenSlotKey(count: 2, number: 1)!: "1"]
            )
        )
        var two = one
        two.name = "2"
        core.lineups.define(one)
        core.barMenuHooks.draftLineups = { [two] }
        #expect(try core.addLineupToProfile("Temp").get() == "3")
    }

    @Test("a Space the profile already took is not added twice")
    func partlyAdded() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("T1"))
        _ = try core.addLineupToProfile("Temp").get()
        let file = try core.profiles.read(name: "desk")
        #expect(file.orderedSpaces.filter { $0 == "T1" }.count == 1)
        #expect(file.orderedSpaces.contains("T2"))
        #expect(file.lineups?.first?.cells.count == 2)
    }

    @Test("what cannot be added says why and writes nothing")
    func refusals() throws {
        let core = try core()
        let before = try core.profiles.read(name: "desk")
        #expect(core.lineupScopeRefusal(of: "Nope") == .notATemporaryLineup)
        #expect((try? core.addLineupToProfile("Nope").get()) == nil)
        core.initDeclaredSpaces = ["T2"]
        #expect(
            core.lineupScopeRefusal(of: "Temp")
                == .declaredElsewhere("init.lua")
        )
        #expect((try? core.addLineupToProfile("Temp").get()) == nil)
        core.initDeclaredSpaces = []
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.lineupScopeRefusal(of: "Temp") == .otherCount)
        #expect((try? core.addLineupToProfile("Temp").get()) == nil)
        #expect(try core.profiles.read(name: "desk") == before)
    }

    /// The draft takes the edit the file took; its own lineup of the
    /// name stays.
    @Test("an open draft takes the lineup and its Spaces")
    func draft() throws {
        let lineup = try #require(
            Lineup(
                name: "1",
                count: 1,
                cells: [ScreenSlotKey(count: 1, number: 1)!: "T1"]
            )
        )
        let edit = LiveProfileEdit.addLineup(
            lineup,
            spaces: [
                .init(
                    "T1",
                    AddedSpace(after: "1", mode: .stack, pin: nil, icon: nil)
                )
            ]
        )
        #expect(edit.redeclares)
        var config = GuiConfig()
        config.spaces = ["1", "2"]
        config.apply(edit)
        #expect(config.spaces == ["1", "T1", "2"])
        #expect(config.spaceModes["T1"] == .stack)
        #expect(config.lineups == [lineup])
        let own = try #require(
            Lineup(name: "1", count: 3, cells: [:])
        )
        config.lineups = [own]
        config.apply(edit)
        #expect(config.lineups == [own])
    }
}
