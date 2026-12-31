import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A temporary lineup joining a profile whose file, session or
/// Spaces no longer match what is live (#4234).
@Suite("Temporary lineup joins the profile (#4234)", .serialized)
@MainActor
struct NewLineupJoinTests {
    private let desk = HeldSpaceDesk()

    /// `desk` docked with Temp up on T1 and T2, a window in each.
    private func core() throws -> KiwiCore {
        let core = try desk.docked()
        LocalizationManager.shared.select("en")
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
        return core
    }

    private func slot(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number)!
    }

    private func move(_ core: KiwiCore, _ space: String, to screen: Display) {
        let moved = core.execute(
            "move_space_to_display",
            args: [.string(space), .string(screen.name)]
        )
        #expect(moved.isSuccess)
    }

    /// As an editor saves it: KiwiDesk's own write would take the
    /// sets live at once.
    private func writeSetsByHand(
        _ sets: [[String]],
        in core: KiwiCore
    ) throws {
        let url = try core.profiles.fileURL(name: "desk")
        var json = try #require(
            try JSONSerialization.jsonObject(with: Data(contentsOf: url))
                as? [String: Any]
        )
        json["monitor_sets"] = sets.map { ["monitors": $0] }
        try JSONSerialization.data(withJSONObject: json).write(to: url)
    }

    @Test("a joined Space keeps its cell through another profile")
    func joinedSpaceComesHome() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("T1"))
        core.execute("load_profile", args: [.string("solo")])
        try #require(core.profiles.currentName == "solo")
        try #require(core.state.heldSpaces["T1"] != nil)
        core.execute("load_profile", args: [.string("desk")])
        try #require(core.state.heldSpaces["T1"] == nil)
        let spaces = core.lineups.temporary.named("Temp")?.cells.values
        #expect(spaces?.contains("T1") == true)
    }

    /// The session hides a deleted name whatever profile is live.
    @Test("a kept lineup never takes a deleted name")
    func skipsADeletedName() throws {
        let core = try core()
        let own = try #require(
            Lineup(name: "1", count: 2, cells: [slot(1): "1"])
        )
        core.lineups.stored = [own]
        #expect(core.execute("delete_lineup", args: [.string("1")]).isSuccess)
        core.lineups.stored = []
        let name = try core.addLineupToProfile("Temp").get()
        #expect(name == "2")
        #expect(core.lineups.effective.map(\.name) == ["2"])
    }

    /// The write adopts the file's order, so what it stores is
    /// numbered in that one.
    @Test("a file whose screens were swapped gets its own numbers")
    func storesInTheFilesOrder() throws {
        let core = try core()
        try writeSetsByHand(
            [[desk.dell.fingerprint, desk.builtIn.fingerprint]],
            in: core
        )
        try #require(core.liveSlot(of: "T1") == slot(1))
        let name = try core.addLineupToProfile("Temp").get()
        let written = try core.profiles.read(name: "desk")
        #expect(
            written.lineups?.named(name)?.cells
                == [slot(2): "T1", slot(1): "T2"]
        )
        let pins = core.runtimePins(of: written)
        #expect(pins["T1"] == desk.builtIn.fingerprint)
        #expect(pins["T2"] == desk.dell.fingerprint)
        let reading = core.lineupReadings.first { $0.lineup.name == name }
        #expect(reading?.liveCells.count == 2)
    }

    /// 5 holds the DELL's cell off its pin, and 6 lies there too.
    @Test("a Space left out for its pin frees its cell for another")
    func movedSpaceFreesItsCell() throws {
        let core = try core()
        #expect(core.addSpaceToProfile("T1"))
        move(core, "T1", to: desk.dell)
        move(core, "T2", to: desk.builtIn)
        move(core, "T2", to: desk.dell)
        #expect(core.lineupScopeRefusal(of: "Temp") == nil)
        let name = try core.addLineupToProfile("Temp").get()
        let written = try core.profiles.read(name: "desk")
        #expect(written.lineups?.named(name)?.cells == [slot(2): "T2"])
    }

    @Test("what stands in the way is named, by the file")
    func namesTheReason() throws {
        let core = try core()
        let others = [["LEFT:10x10", "RIGHT:10x10"]]
        try writeSetsByHand(others, in: core)
        let file = try core.profiles.read(name: "desk")
        try #require(file.monitorSets.map(\.monitors) == others)
        // The live sets still cover these screens.
        try #require(
            core.profiles.active?.monitorSets.map(\.monitors) != others
        )
        #expect(core.lineupScopeRefusal(of: "Temp") == .otherScreens)
        #expect(core.addLineupToProfile("Temp") == .failure(.otherScreens))
        core.handle(.displaysChanged([desk.builtIn]))
        #expect(core.lineupScopeRefusal(of: "Temp") == .otherCount)
    }
}
