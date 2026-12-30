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

    /// Space 5 is Five on Work's page.
    private func renamed(holders: Set<String>) -> RenameReach {
        var before = GuiConfig()
        before.spaces = ["5", "3"]
        before.appRules = [Self.app: "5"]
        var after = before
        let renamed = after.renameSpace(from: "5", to: "Five")
        #expect(renamed)
        var record = RenameRecord()
        record.log(space: "5", to: "Five", from: before, to: after)
        return RenameReach(
            record,
            editing: "Work",
            spaceHolders: ["5": holders],
            lineupHolders: [:]
        )
    }

    private static let app = "com.example.notes"
    private static let place = RenameRecord.Place(.appRule, app)

    @Test("a Space that was not renamed explains nothing")
    func explainsNeedsBoth() {
        let reach = renamed(holders: [])
        let none: SpaceID? = nil
        #expect(reach.explains("5", "Five", at: Self.place))
        #expect(!reach.explains("3", none, at: Self.place))
        #expect(!reach.explains("3", "Five", at: Self.place))
    }

    @Test("a profile that can't be read counts as having the old name")
    func unreadableHolds() {
        let reach = renamed(holders: ["Broken"])
        let shared = RuleReach.shared(joining: [])
        #expect(
            reach.reach(shared, of: "5", as: "Five", at: Self.place)
                == .listed(["Work"])
        )
        #expect(
            reach.reach(shared, of: "5", as: "3", at: Self.place) == shared
        )
        #expect(
            reach.reach(shared, leaving: "5", at: Self.place)
                == .listed(["Work"])
        )
        #expect(reach.reach(shared, leaving: "3", at: Self.place) == shared)
    }
}
