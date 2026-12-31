import Foundation
import Testing

@testable import KiwiDeskCore

/// A `move_to_space_and_follow_lineup` or `focus_space_and_show_lineup`
/// call names a Space and a lineup, so a rename of either follows it,
/// reaching whom it does for the calls that name one (#4472, #4441,
/// #4528).
@Suite("a rename reaches a move call's lineup (#4472)")
struct LineupMoveRenameTests {
    private static let verbs = [
        KiwiCore.moveFollowingLineupCommand,
        KiwiCore.focusSpaceShowingLineupCommand,
    ]

    private static func call(
        _ space: String,
        _ lineup: String,
        _ verb: String = KiwiCore.moveFollowingLineupCommand
    ) -> String {
        "KiwiDesk.\(verb)"
            + "(\"\(space)\", \"\(lineup)\")"
    }

    @Test(
        "both names change in one pass, and two can trade places",
        arguments: verbs
    )
    func onePass(_ verb: String) {
        let names = PageRenames(
            spaces: ["5": "6", "6": "5"],
            lineups: ["Focus": "Deep", "Deep": "Focus"]
        )
        #expect(
            names.renamed(Self.call("5", "Deep", verb))
                == Self.call("6", "Focus", verb)
        )
    }

    @Test("a name is read behind the Space's own literal")
    func reading() {
        let quoted = #"KiwiDesk.move_to_space_and_follow_lineup("a, \"b\"","#
        #expect(LineupLuaArg.named(in: quoted + #""Deep")"#) == "Deep")
        #expect(LineupLuaArg.named(in: quoted + " nil, 12)") == nil)
        #expect(LineupLuaArg.named(in: LineupLuaArg.focus("Deep")) == "Deep")
        // Lua that goes on is the user's own.
        #expect(LineupLuaArg.named(in: quoted + #""Deep" .. x)"#) == nil)
    }

    @Test(
        "a Space's bare number and loose spacing are renamed too",
        arguments: verbs
    )
    func bareNumber(_ command: String) {
        let verb = "KiwiDesk.\(command)"
        func renamed(_ arguments: String) -> String {
            SpaceLuaArg.rename(in: verb + arguments, from: "3", to: "$1\\")
        }
        let tail = #"("$1\\""#
        #expect(renamed(#"(3, "Deep")"#) == verb + tail + #", "Deep")"#)
        #expect(renamed(#"("3" , "Deep")"#) == verb + tail + #" , "Deep")"#)
        for kept in [#"(33, "Deep")"#, #"("4", "3")"#, #"(3 + 1, "3")"#] {
            #expect(renamed(kept) == verb + kept)
        }
        // One name, however its accent is stored.
        #expect(
            SpaceLuaArg.rename(
                in: verb + "(\"Cafe\u{301}\")",
                from: "Caf\u{E9}",
                to: "a"
            ) == verb + "(\"a\")"
        )
        #expect(
            SpaceLuaArg.rename(in: verb + "(3)", from: "03", to: "a")
                == verb + "(3)"
        )
    }

    /// A quoted name written into a string would end it.
    @Test("a number in a string that reads like a call stays")
    func numberInString() {
        let real = "KiwiDesk.focus_space(\"3\")"
        let text = #"print("focus_space(3)"); "#
        #expect(
            SpaceLuaArg.rename(in: text + real, from: "3", to: "a")
                == text + "KiwiDesk.focus_space(\"a\")"
        )
        let lineup = LineupLuaArg.focus("focus_space(3)")
        #expect(SpaceLuaArg.rename(in: lineup, from: "3", to: "a") == lineup)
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

    /// A name renamed and renamed back counts for nothing, though the
    /// record has touched it.
    @Test("only a name the shortcut lost keeps a profile's own")
    func restoredName() {
        for isSpaceBack in [true, false] {
            let row = renamed().page.layers[0].bindings[0]
            var old = row
            old.lua =
                isSpaceBack
                ? Self.call("Five", "Focus") : Self.call("5", "Deep")
            let touched = RenameReach(
                RenameRecord(
                    PageRenames(
                        spaces: ["5": "Five"],
                        lineups: ["Focus": "Deep"]
                    ),
                    from: [KeyLayer(name: "a", bindings: [old])],
                    to: [KeyLayer(name: "a", bindings: [row])]
                ),
                editing: "Work",
                spaceHolders: ["5": ["Home"], "Five": ["Home"]],
                lineupHolders: ["Focus": ["Desk"], "Deep": ["Desk"]]
            )
            #expect(
                touched.keeping(old, as: row)
                    == (isSpaceBack ? ["Desk"] : ["Home"])
            )
        }
    }

    @Test("two Spaces one shortcut calls count when they trade places")
    func swapInOneBody() {
        func body(_ first: String, _ second: String) -> KeyBinding {
            KeyBinding(
                combo: "a",
                lua: "KiwiDesk.focus_space(\"\(first)\"); "
                    + "KiwiDesk.move_to_space(\"\(second)\")"
            )
        }
        let old = body("5", "6")
        var row = body("6", "5")
        row.id = old.id
        let names = PageRenames(spaces: ["5": "6", "6": "5"])
        #expect(names.renamed(old.lua) == row.lua)
        let reach = RenameReach(
            RenameRecord(
                names,
                from: [KeyLayer(name: "a", bindings: [old])],
                to: [KeyLayer(name: "a", bindings: [row])]
            ),
            editing: "Work",
            spaceHolders: ["5": ["Home"], "6": ["Desk"]],
            lineupHolders: [:]
        )
        #expect(reach.keeping(old, as: row) == ["Home", "Desk"])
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
