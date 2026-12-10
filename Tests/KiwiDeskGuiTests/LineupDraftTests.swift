import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Lineups card's draft writes (#3821 rulings 4, 8, 23).
@MainActor
@Suite("Lineup draft (#3821)", .serialized)
struct LineupDraftTests {
    private typealias Fix = LineupFixture

    @Test("the places read each draft Space's area")
    func placesReadTheDraft() {
        let model = Fix.model()
        let places = model.lineupPlaces
        #expect(places.count == 1)
        #expect(places.slots == [Fix.left, Fix.right])
        #expect(
            places.slotOf == [
                "1": Fix.left, "2": Fix.left, "3": Fix.right,
            ]
        )
        model.config.spacePins["2"] = Fix.right
        #expect(model.lineupPlaces.slotOf["2"] == Fix.right)
    }

    @Test("Add Lineup starts from each area's Space, with no focus")
    func addSeeds() throws {
        let model = Fix.model([Fix.lineup("Lineup 1")])
        model.addLineup()
        let added = try #require(model.config.lineups.last)
        #expect(added.name == "Lineup 2")
        #expect(added.count == 1)
        #expect(Set(added.cells.keys) == [Fix.left, Fix.right])
        #expect(added.cells[Fix.right] == "3")
        #expect(added.focus == nil)
    }

    /// The shown Space seeds its area; one the draft moved to
    /// another area gives way, so no Space is seeded twice.
    @Test("a seed is a Space the draft has in that area")
    func seedFollowsTheDraft() {
        let places = Fix.model().lineupPlaces
        let spaces: [SpaceID] = ["1", "2", "3"]
        #expect(
            places.seed(shown: [Fix.left: "2", Fix.right: "3"], of: spaces)
                == [Fix.left: "2", Fix.right: "3"]
        )
        #expect(
            places.seed(shown: [Fix.left: "3", Fix.right: "3"], of: spaces)
                == [Fix.left: "1", Fix.right: "3"]
        )
        #expect(
            places.seed(shown: [Fix.right: "3"], of: ["3"])
                == [Fix.right: "3"]
        )
    }

    @Test("an edit keeps one cell per Space and the focus on a cell")
    func editsKeepTheInvariants() {
        let model = Fix.model([
            Fix.lineup(
                "Work",
                [Fix.left: "1", Fix.right: "3"],
                focus: Fix.left
            )
        ])
        model.editLineup("Work") { $0.setCell(Fix.right, to: "1") }
        #expect(model.config.lineups[0].cells == [Fix.right: "1"])
        #expect(model.config.lineups[0].focus == nil)
        // The name is the rename door's.
        model.editLineup("Work") { $0.name = "Other" }
        #expect(model.config.lineups[0].name == "Work")
    }

    @Test("a rename takes its shortcut and its checklist pick along")
    func renameCarriesTheChord() {
        let model = Fix.model([Fix.lineup("Work")])
        model.config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "w",
                        lua: LineupLuaArg.focus("Work"),
                        kind: .navigation,
                        label: LineupLuaArg.label("Work")
                    )
                ]
            )
        ]
        let renamed = model.renameLineup(from: "Work", to: "Play")
        #expect(renamed)
        #expect(model.config.lineups.map(\.name) == ["Play"])
        #expect(
            model.config.layers[0].bindings.map(\.lua)
                == [LineupLuaArg.focus("Play")]
        )
        #expect(!model.renameLineup(from: "Gone", to: "New"))
    }

    @Test("a move steps over other screen counts' lineups")
    func movesWithinTheCount() {
        let model = Fix.model([
            Fix.lineup("A"), Fix.lineup("Two", count: 2), Fix.lineup("B"),
        ])
        #expect(!model.canMoveLineup("A", by: -1))
        #expect(!model.canMoveLineup("Two", by: 1))
        #expect(!model.canMoveLineup("B", by: 1))
        model.moveLineup("A", by: 1)
        #expect(model.config.lineups.map(\.name) == ["B", "Two", "A"])
    }

    // MARK: - Revert and readout

    private func rows(_ model: SettingsModel) -> [SettingsDiffRow] {
        SettingsValueReadout.rows(
            for: .spaces(.lineups),
            old: model.cleanConfig,
            new: model.config
        )
    }

    @Test("each edit reads as one row, and its revert undoes it")
    func revertsEachRow() throws {
        let work = Fix.lineup("Work", [Fix.left: "1"], focus: Fix.left)
        let mail = Fix.lineup("Mail", [Fix.right: "3"])
        let edits: [(String, (SettingsModel) -> Void)] = [
            ("Work", { $0.editLineup("Work") { $0.setFocus(nil) } }),
            ("Play", { $0.renameLineup(from: "Work", to: "Play") }),
            ("Work", { $0.deleteLineup("Work") }),
            ("Lineup 1", { $0.addLineup() }),
        ]
        for (name, edit) in edits {
            let model = Fix.model([work, mail])
            edit(model)
            let drawn = rows(model)
            #expect(drawn.map(\.instance) == [name])
            model.revertLineup(try #require(drawn.first).instance)
            #expect(model.config.lineups == [work, mail], "\(name)")
            #expect(rows(model).isEmpty)
        }
        let moved = Fix.model([work, mail])
        moved.moveLineup("Work", by: 1)
        #expect(rows(moved).map(\.instance) == [nil])
        moved.revertLineup(nil)
        #expect(moved.config.lineups == [work, mail])
    }

    /// A Space's rename or deletion reaches the cells through Core's
    /// Space doors; only the Space's own row says so.
    @Test("a Space's edit is no lineup row, and a revert keeps it")
    func spaceEditsStayTheSpaces() {
        let work = Fix.lineup("Work", [Fix.left: "1", Fix.right: "3"])
        let model = Fix.model([work])
        model.config.renameSpace(from: "1", to: "web")
        #expect(model.config.lineups[0].cells[Fix.left] == "web")
        #expect(rows(model).isEmpty)
        model.editLineup("Work") { $0.setCell(Fix.right, to: nil) }
        #expect(rows(model).map(\.instance) == ["Work"])
        model.revertLineup("Work")
        #expect(
            model.config.lineups[0].cells
                == [Fix.left: "web", Fix.right: "3"]
        )
        model.config.removeSpace("3")
        #expect(model.config.lineups[0].cells == [Fix.left: "web"])
        #expect(rows(model).isEmpty)
    }
}
