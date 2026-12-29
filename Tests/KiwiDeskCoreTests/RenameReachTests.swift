import Foundation
import Testing

@testable import KiwiDeskCore

/// The renames themselves, and whom one reaches.
@Suite("a rename's names and holders (#4441, #4442)")
struct RenameReachTests {
    @Test("two names trade places in one pass")
    func swapInOnePass() {
        let names = PageRenames(
            spaces: ["5": "6", "6": "5"],
            lineups: ["Focus": "Deep", "Deep": "Focus"]
        )
        #expect(
            names.renamed("KiwiDesk.focus_space(\"5\")")
                == "KiwiDesk.focus_space(\"6\")"
        )
        #expect(
            names.renamed(LineupLuaArg.focus("Deep"))
                == LineupLuaArg.focus("Focus")
        )
    }

    @Test("a rename onto a taken name, and one waiting for it, stay out")
    func blockedPairsStayOut() {
        let names: [SpaceID: SpaceID] = ["A": "B", "B": "C", "D": "E"]
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "C", "D"])
                == ["D": "E"]
        )
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "D"]) == names
        )
    }

    @Test("two names onto one stay out")
    func collidingPairsStayOut() {
        let names: [SpaceID: SpaceID] = ["A": "X", "B": "X", "C": "D"]
        #expect(
            PageRenames.replayable(names, among: ["A", "B", "C"])
                == ["C": "D"]
        )
    }

    @Test("an old name may have become each name a page gave it")
    func trailFollows() {
        var trail = RenameTrail()
        trail.add(space: "5", to: "Five")
        trail.add(space: "Five", to: "V")
        #expect(trail.spaces["5"] == ["V"])
        // Another Space on the name the first one's entries hold.
        trail.add(space: "6", to: "V")
        #expect(trail.spaces["5"] == ["V"] && trail.spaces["6"] == ["V"])
        // Its old name again: entries put back, or a Space added.
        trail.add(space: "5", to: "New")
        #expect(trail.spaces["5"] == ["V", "New"])
        #expect(
            trail.luas(from: "KiwiDesk.focus_space(\"5\")") == [
                "KiwiDesk.focus_space(\"V\")",
                "KiwiDesk.focus_space(\"New\")",
            ]
        )
    }

    @Test("a name put back is no rename")
    func trailThereAndBack() {
        var trail = RenameTrail()
        trail.add(lineup: "Focus", to: "Deep")
        trail.add(lineup: "Deep", to: "Focus")
        #expect(trail.lineups["Focus"] == nil)
        #expect(trail.luas(from: LineupLuaArg.focus("Focus")).isEmpty)
    }

    @Test("a row a rename changed takes its own name back")
    func takesBack() {
        func row(_ space: String, _ chord: String = "a") -> KeyBinding {
            KeyBinding(
                combo: chord,
                lua: "KiwiDesk.focus_space(\"\(space)\")"
            )
        }
        let trail = RenameTrail(
            PageRenames(
                spaces: ["5": "Five", "6": "Five"],
                lineups: ["Focus": "Deep"]
            )
        )
        #expect(trail.takingBack(row("Five"), to: row("Five")) == nil)
        #expect(trail.takingBack(row("3"), to: row("5")) == nil)
        for old in ["5", "6"] {
            let back = trail.takingBack(row("Five", "b"), to: row(old))
            #expect(back?.lua == row(old).lua && back?.combo == "b")
        }
        func lineup(_ name: String) -> KeyBinding {
            var row = KeyBinding(combo: "a", lua: LineupLuaArg.focus(name))
            row.label = LineupLuaArg.label(name)
            return row
        }
        let back = trail.takingBack(lineup("Deep"), to: lineup("Focus"))
        #expect(back?.label == lineup("Focus").label)
        func tree(_ first: String, _ second: String) -> KeyBinding {
            KeyBinding(
                combo: "g",
                kind: .sequence,
                steps: [row(first, "a"), row(second, "b")]
            )
        }
        let ends = trail.takingBack(tree("Five", "3"), to: tree("5", "3"))
        #expect(
            ends?.endKeys.map(\.binding.lua) == [row("5").lua, row("3").lua]
        )
    }

    @Test("a Space that was not renamed explains nothing")
    func explainsNeedsBoth() {
        let reach = RenameReach(
            RenameTrail(PageRenames(spaces: ["5": "Five"])),
            editing: "Work",
            spaceHolders: [:],
            lineupHolders: [:]
        )
        let none: SpaceID? = nil
        #expect(reach.explains(SpaceID("5"), SpaceID("Five")))
        #expect(!reach.explains(SpaceID("3"), none))
    }

    @Test("a profile that can't be read counts as having the old name")
    func unreadableHolds() {
        let reach = RenameReach(
            RenameTrail(PageRenames(spaces: ["5": "Five"])),
            editing: "Work",
            spaceHolders: ["5": ["Broken"]],
            lineupHolders: [:]
        )
        let shared = RuleReach.shared(joining: [])
        #expect(reach.reach(shared, of: "5", as: "Five") == .listed(["Work"]))
        #expect(reach.reach(shared, of: "5", as: "3") == shared)
    }
}
