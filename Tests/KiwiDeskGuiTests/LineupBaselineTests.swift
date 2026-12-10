import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the lineups diff and revert against (#3821): an edit on
/// another page is no lineup edit, and no ↺ undoes one.
@MainActor
@Suite("Lineup baseline (#3821)", .serialized)
struct LineupBaselineTests {
    private typealias Fix = LineupFixture

    private let work = Fix.lineup(
        "Work",
        [Fix.left: "1", Fix.right: "3"],
        focus: Fix.right
    )

    @Test("a Space's rename is no lineup row, wherever it moved")
    func spaceRenames() {
        let model = Fix.model([work])
        model.renameSpace(from: "3", to: "mail")
        model.config.spaces = ["mail", "1", "2"]
        #expect(Fix.rows(model).isEmpty)
        model.editLineup("Work") { $0.setCell(Fix.right, to: nil) }
        #expect(Fix.rows(model).map(\.instance) == ["Work"])
        model.revertLineup("Work")
        #expect(
            model.config.lineups[0].cells
                == [Fix.left: "1", Fix.right: "mail"]
        )
        #expect(model.config.lineups[0].focus == Fix.right)
    }

    @Test("a new Space in a deleted one's place is not its rename")
    func deletedSpaceIsNotRenamed() {
        let model = Fix.model([work])
        model.config.removeSpace("3")
        model.config.spaces.append("new")
        #expect(Fix.rows(model).isEmpty)
        model.editLineup("Work") { $0.icon = "star" }
        model.revertLineup("Work")
        #expect(model.config.lineups[0].cells == [Fix.left: "1"])
    }

    /// Ruling 23: undoing a Space's deletion restores its cell and
    /// focus, under whatever name the lineup has by then.
    @Test("a restored Space returns to a renamed lineup")
    func restoredSpaceFindsItsLineup() throws {
        let model = Fix.model([work])
        model.renameLineup(from: "Work", to: "Play")
        model.config.removeSpace("3")
        let writer = try #require(
            SettingsRevertRegister.config[.spaces(.spaceList)]
        )
        writer.apply(model, "3")
        var play = work
        play.name = "Play"
        #expect(model.config.lineups == [play])
    }

    /// A merge of two areas moves the cell; the lineup's ↺ never
    /// names the area that went, and does once the split is back.
    @Test("a revert after an area merge names no gone area")
    func mergedAreaStaysGone() throws {
        let model = Fix.model([work])
        let split = model.config.settings.displayAreas
        let survivor = try #require(model.mergeArea(0, with: 1, on: Fix.wide))
        let kept = survivor == 0 ? Fix.left : Fix.right
        #expect(model.config.lineups[0].cells.count == 1)
        #expect(Fix.rows(model).isEmpty)
        model.editLineup("Work") { $0.icon = "star" }
        model.revertLineup("Work")
        #expect(Array(model.config.lineups[0].cells.keys) == [kept])
        #expect(model.config.lineups[0].focus == kept)
        model.config.settings.displayAreas = split
        #expect(Fix.rows(model).map(\.instance) == ["Work"])
        model.revertLineup("Work")
        #expect(model.config.lineups == [work])
    }

    @Test("a rename, an edit and a move together revert as one")
    func renamedEditedMoved() {
        let mail = Fix.lineup("Mail", [Fix.left: "2"])
        let model = Fix.model([work, mail])
        model.config.layers = [Self.layer(["w": "Work"])]
        model.renameLineup(from: "Work", to: "Play")
        model.editLineup("Play") { $0.setFocus(nil) }
        model.moveLineup("Play", by: 1)
        #expect(Fix.rows(model).map(\.instance) == ["Play"])
        model.revertLineup("Play")
        #expect(model.config.lineups == [mail, work])
        #expect(Self.chords(model) == ["w": "Work"])
    }

    @Test("a renamed, deleted lineup returns with its shortcut")
    func deletedRenameReturns() {
        let model = Fix.model([work])
        model.config.layers = [Self.layer(["w": "Work"])]
        model.renameLineup(from: "Work", to: "Play")
        model.deleteLineup("Play")
        #expect(Fix.rows(model).map(\.instance) == ["Work"])
        model.revertLineup("Work")
        #expect(model.config.lineups == [work])
        #expect(Self.chords(model) == ["w": "Work"])
    }

    @Test("a lineup added in a deleted one's place is its own")
    func addedIsNotARename() {
        let model = Fix.model([work])
        model.config.layers = [Self.layer(["w": "Work", "l": "Lineup 1"])]
        model.deleteLineup("Work")
        model.addLineup()
        #expect(Fix.rows(model).map(\.instance) == ["Lineup 1", "Work"])
        model.revertLineup("Lineup 1")
        #expect(model.config.lineups.isEmpty)
        model.revertLineup("Work")
        #expect(model.config.lineups == [work])
        #expect(Self.chords(model) == ["w": "Work", "l": "Lineup 1"])
    }

    /// Live changed under the open draft: the Save keeps both edits,
    /// and stores no declared lineup.
    @Test("a Save lays the draft over live as it is now")
    func saveRebases() {
        let model = Fix.model([work])
        model.renameSpace(from: "1", to: "web")
        model.renameLineup(from: "Work", to: "Play")
        var live = work
        live.removeSpace("3")
        model.core.lineups.stored = [live, Fix.lineup("Other")]
        model.core.lineups.define(Fix.lineup("Declared"))
        #expect(
            model.committedLineups == [
                Fix.lineup("Play", [Fix.left: "web"]), Fix.lineup("Other"),
            ]
        )
    }

    @Test("a lineup keeps its name as typed")
    func namesStayAsTyped() {
        #expect(NamedRow.lineup.stored("007") == "007")
        #expect(NamedRow.space.stored("007") == "7")
    }

    private static func layer(_ rows: [String: String]) -> KeyLayer {
        KeyLayer(
            name: KeyLayer.defaultName,
            bindings: rows.map {
                KeyBinding(
                    combo: $0.key,
                    lua: LineupLuaArg.focus($0.value),
                    kind: .navigation,
                    label: LineupLuaArg.label($0.value)
                )
            }
        )
    }

    private static func chords(_ model: SettingsModel) -> [String: String] {
        model.config.layers[0].bindings.reduce(into: [:]) {
            $0[$1.combo] = LineupLuaArg.target(of: $1.lua)
        }
    }
}
