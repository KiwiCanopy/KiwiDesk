import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What a restart restores of a temporary lineup, what an adoption
/// of `init.lua` stores, and identical screens (#4234).
@Suite("Temporary lineup at a restart and an adoption (#4234)", .serialized)
@MainActor
struct NewLineupBootTests {
    private let desk = HeldSpaceDesk()

    /// `desk` docked with Temp up on T1 and T2, a window in each, then
    /// switched to `other`, which holds both.
    private func heldCore() throws -> KiwiCore {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        core.execute("focus_space", args: [.string("3")])
        core.execute("focus_space", args: [.string("1")])
        #expect(core.execute("new_lineup").isSuccess)
        for (window, space) in [(30, "T1"), (31, "T2")] {
            core.state.windows.upsert(desk.window(window))
            core.state.workspaces.add(
                WindowID(UInt32(window)),
                to: SpaceID(space)
            )
        }
        try core.profiles.write(
            desk.profile(
                "other",
                screens: [desk.builtIn.fingerprint, desk.dell.fingerprint],
                spaces: ["1", "3"],
                pins: ["3": desk.dell.fingerprint]
            )
        )
        core.execute("load_profile", args: [.string("other")])
        try #require(core.profiles.currentName == "other")
        try #require(core.state.heldSpaces["T1"] != nil)
        try #require(core.state.heldSpaces["T2"] != nil)
        return core
    }

    private func boot(
        from a: KiwiCore,
        profile: String
    ) throws -> KiwiCore {
        let session = try JSONDecoder().decode(
            StateSnapshot.self,
            from: JSONEncoder().encode(a.sessionSnapshot())
        )
        try #require(session.temporaryLineups?.count == 1)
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

    private func cells(_ core: KiwiCore) -> [SpaceID] {
        core.lineups.temporary.flatMap { Array($0.cells.values) }
    }

    @Test("a restart keeps the cells of held Spaces")
    func restartKeepsHeldCells() throws {
        let b = try boot(from: heldCore(), profile: "other")
        let held = b.state.heldSpaces.keys.filter {
            b.state.workspaces[$0]?.windows.isEmpty == false
        }
        #expect(cells(b).count == 2)
        #expect(Set(cells(b)) == Set(held))
    }

    @Test("a restart into another arrangement restores no lineup")
    func restartUnderAnotherProfile() throws {
        let b = try boot(from: heldCore(), profile: "desk")
        // Vacuity: the Spaces of its cells are back.
        #expect(b.state.workspaces["T1"] != nil)
        #expect(b.state.workspaces["T2"] != nil)
        #expect(b.lineups.temporary.isEmpty)
    }

    @Test("an adoption stores the script's lineups, no temporary one")
    func adoptionLeavesOutTemporary() throws {
        let core = try heldCore()
        let slot = try #require(ScreenSlotKey(count: 2, number: 1))
        core.lineups.define(
            try #require(Lineup(name: "Lua", count: 2, cells: [slot: "1"]))
        )
        try #require(core.lineups.temporary.count == 1)
        let adopted = try core.adoptConfigIntoGui(classifying: { _ in })
        #expect(adopted.config.lineups.map(\.name) == ["Lua"])
    }

    /// No slot tells two such screens apart, so there is one area.
    @Test("identical screens refuse as one area, and say so")
    func identicalScreens() throws {
        LocalizationManager.shared.select("en")
        let core = try desk.docked()
        let twin = Display(
            id: DisplayID(4),
            name: desk.builtIn.name,
            frame: desk.builtIn.frame.offsetBy(dx: 100, dy: 0)
        )
        try #require(twin.fingerprint == desk.builtIn.fingerprint)
        try core.profiles.write(
            desk.profile(
                "twins",
                screens: [desk.builtIn.fingerprint, twin.fingerprint],
                spaces: ["1", "2"]
            )
        )
        core.handle(.displaysChanged([desk.builtIn, twin]))
        core.execute("load_profile", args: [.string("twins")])
        try #require(core.profiles.currentName == "twins")
        #expect(core.newLineupRefusal == .sameScreens)
        let row = core.barMenuRows(.space("1")).first {
            $0.title == "New Lineup"
        }
        #expect(row?.enabled == false)
        #expect(row?.subtitle == "Identical screens count as one area")
    }
}
