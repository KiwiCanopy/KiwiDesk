import Foundation
import Testing

@testable import KiwiDeskCore

/// A `move_to_space_and_follow_lineup` call names a Space and a lineup,
/// so a rename of either follows it, reaching whom it does for the
/// calls that name one (#4472, #4441).
@Suite("a rename reaches a move call's lineup (#4472)")
struct LineupMoveRenameTests {
    private static func call(_ space: String, _ lineup: String) -> String {
        "KiwiDesk.\(KiwiCore.moveFollowingLineupCommand)"
            + "(\"\(space)\", \"\(lineup)\")"
    }

    @Test("both names change in one pass, and two can trade places")
    func onePass() {
        let names = PageRenames(
            spaces: ["5": "6", "6": "5"],
            lineups: ["Focus": "Deep", "Deep": "Focus"]
        )
        #expect(
            names.renamed(Self.call("5", "Deep")) == Self.call("6", "Focus")
        )
    }

    @Test("a name is read behind the Space's own literal")
    func reading() {
        let quoted = #"KiwiDesk.move_to_space_and_follow_lineup("a, \"b\"","#
        #expect(LineupLuaArg.named(in: quoted + #""Deep")"#) == "Deep")
        #expect(LineupLuaArg.named(in: quoted + " nil, 12)") == nil)
        #expect(LineupLuaArg.named(in: LineupLuaArg.focus("Deep")) == "Deep")
    }

    /// Space 5 is Five and Focus is Deep on Work's page.
    private func renamed() -> (record: RenameRecord, page: GuiConfig) {
        var before = GuiConfig()
        before.spaces = ["5"]
        before.lineups = [
            Lineup(name: "Focus", count: 1, cells: [:])
        ].compactMap { $0 }
        before.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(combo: "a", lua: Self.call("5", "Focus"))
                ]
            )
        ]
        var record = RenameRecord()
        var middle = before
        let space = middle.renameSpace(from: "5", to: "Five")
        #expect(space)
        record.log(space: "5", to: "Five", from: before, to: middle)
        var after = middle
        let lineup = after.renameLineup(from: "Focus", to: "Deep")
        #expect(lineup)
        record.log(lineup: "Focus", to: "Deep", from: middle, to: after)
        return (record, after)
    }

    @Test("a profile with either old name keeps the shared shortcut")
    func holders() {
        let (record, page) = renamed()
        let reach = RenameReach(
            record,
            editing: "Work",
            spaceHolders: ["5": ["Home"]],
            lineupHolders: ["Focus": ["Desk"], "Deep": ["Late"]]
        )
        let row = page.layers[0].bindings[0]
        #expect(row.lua == Self.call("Five", "Deep"))
        #expect(
            reach.keeping(record.unrenamed(row), as: row) == ["Home", "Desk"]
        )
        let only = RenameReach(
            record,
            editing: "Work",
            spaceHolders: [:],
            lineupHolders: ["Deep": ["Late"]]
        )
        #expect(only.isHeld(row))
    }

    @Test("a Space's rename taken back leaves the lineup's")
    func takenBack() {
        let (record, page) = renamed()
        let back = record.takingSpacesBack(
            page,
            names: PageRenames(spaces: ["5": "Five"])
        )
        #expect(back.layers[0].bindings[0].lua == Self.call("5", "Deep"))
    }
}
