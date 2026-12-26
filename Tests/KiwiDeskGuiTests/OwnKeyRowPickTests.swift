import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The row a shortcut's pick was made on (#4302) lives as long as the
/// pick, under the same key: a revert drops only the pick, and brings
/// the row back under its old id.
@Suite("a pick and its row go together (#4302)")
@MainActor
struct OwnKeyRowPickTests {
    private func key(_ layer: String, _ lua: String) -> String {
        RuleReachTable<String>.keyID(layer: layer, lua: lua)
    }

    private func edits(_ key: String, _ row: UUID) -> RuleReachEdits {
        var edits = RuleReachEdits()
        edits.reach[.key] = [key: .listed(["Work"])]
        edits.ownKeyRows = [key: row]
        return edits
    }

    @Test("dropping the pick drops its row, another family's does not")
    func goesWithThePick() {
        let id = key("edit", "print(1)")
        let start = edits(id, UUID())
        var one = start
        one.reach[.key]?[id] = nil
        #expect(one.ownKeyRows.isEmpty)
        var all = start
        all.reach[.key] = nil
        #expect(all.ownKeyRows.isEmpty)
        var other = start
        other.reach[.space] = ["mail": .listed(["Work"])]
        #expect(other.ownKeyRows == start.ownKeyRows)
    }

    @Test("a renamed layer takes both along")
    func layerRename() {
        let row = UUID()
        var edits = edits(key("edit", "print(1)"), row)
        LayerRowPicks.renamed(&edits, from: "edit", to: "text")
        #expect(edits.ownKeyRows == [key("text", "print(1)"): row])
    }

    @Test("a renamed command takes both along")
    func commandRename() {
        let row = UUID()
        let model = makeTestModel(core: makeTestCore())
        model.reachEdits = edits(key("edit", "print(1)"), row)
        model.rekeyPicks(from: "print(1)", to: "print(2)")
        #expect(
            model.reachEdits.ownKeyRows == [key("edit", "print(2)"): row]
        )
    }

    @Test("a pick made on another row lets the own one go")
    func anotherRowsPick() {
        let id = key("edit", "print(1)")
        let model = makeTestModel(core: makeTestCore())
        model.reachEdits = edits(id, UUID())
        model.setReach(.space, "mail", .listed(["Work"]))
        #expect(model.reachEdits.ownKeyRows.count == 1)
        model.setReach(.key, id, .listed(["Work", "Home"]))
        #expect(model.reachEdits.ownKeyRows.isEmpty)
    }
}
