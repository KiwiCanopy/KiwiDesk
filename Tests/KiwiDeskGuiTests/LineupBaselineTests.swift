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

    /// #4480: a keep from outside brings a lineup under the name the
    /// draft gave another one.
    @Test("a kept lineup never replaces one the draft renamed")
    func keptUnderARenamedName() {
        let model = Fix.model([work])
        model.renameLineup(from: "Work", to: "Post")
        let post = Fix.lineup("Post", [Fix.left: "2"])
        model.adoptLiveWrite(
            .kept(KeptLeaves(lineups: [.init("Post", post)])),
            persisted: true
        )
        #expect(model.config.lineups == [work, post])
        #expect(model.cleanConfig.lineups == [work, post])
    }

    @Test("nor where a new lineup took the stored name")
    func keptWhereTheStoredNameIsTaken() {
        let model = Fix.model([work])
        model.renameLineup(from: "Work", to: "Post")
        let new = Fix.lineup("Work", [Fix.left: "3"])
        model.config.lineups.append(new)
        let post = Fix.lineup("Post", [Fix.left: "2"])
        model.adoptLiveWrite(
            .kept(KeptLeaves(lineups: [.init("Post", post)])),
            persisted: true
        )
        var renamed = work
        renamed.name = "Work 2"
        #expect(model.config.lineups == [renamed, new, post])
        #expect(model.draftLog.lineups.names == ["Work": "Work 2"])
    }

    @Test("a kept lineup names no area the draft merged")
    func keptAfterAMerge() throws {
        let model = Fix.model([work])
        let survivor = try #require(model.mergeArea(0, with: 1, on: Fix.wide))
        let kept = survivor == 0 ? Fix.left : Fix.right
        let post = Fix.lineup("Post", [Fix.left: "1", Fix.right: "3"])
        model.adoptLiveWrite(
            .kept(KeptLeaves(lineups: [.init("Post", post)])),
            persisted: true
        )
        let drafted = try #require(model.config.lineups.named("Post"))
        #expect(Array(drafted.cells.keys) == [kept])
        #expect(model.cleanConfig.lineups.named("Post") == post)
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

    /// The sync sheet's Theirs and the order row's ↺.
    @Test("the list taken back whole takes its shortcuts along")
    func wholeListReverts() {
        let model = Fix.model([work])
        model.config.layers = [Self.layer(["w": "Work"])]
        model.renameLineup(from: "Work", to: "Play")
        model.addLineup(.currentSpaces)
        model.revertLineup(nil)
        #expect(model.config.lineups == [work])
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
        model.config.layers = [Self.layer(["w": "Work", "l": "1"])]
        model.deleteLineup("Work")
        model.addLineup(.currentSpaces)
        #expect(Fix.rows(model).map(\.instance) == ["1", "Work"])
        model.revertLineup("1")
        #expect(model.config.lineups.isEmpty)
        model.revertLineup("Work")
        #expect(model.config.lineups == [work])
        #expect(Self.chords(model) == ["w": "Work", "l": "1"])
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

    /// "1" renamed frees its name for the next Add Lineup, so
    /// the second one's rename is not the first one's.
    @Test("a freed default name keeps two lineups apart")
    func freedNameIsNotTheOld() {
        let first = Fix.lineup("1", [Fix.left: "2"])
        let model = Fix.model([first])
        model.renameLineup(from: "1", to: "Mail")
        model.addLineup(.currentSpaces)
        #expect(Fix.rows(model).map(\.newValue) == ["Mail", nil])
        model.renameLineup(from: "1", to: "Play")
        let rows = Fix.rows(model)
        #expect(rows.map(\.instance) == ["Mail", "Play"])
        #expect(rows.map(\.oldValue) == ["1", nil])
        model.revertLineup("Play")
        model.revertLineup("Mail")
        #expect(model.config.lineups == [first])
    }

    @Test("a rename onto a deleted lineup's name lists both")
    func renameOntoDeletedName() throws {
        let mail = Fix.lineup("Mail", [Fix.left: "2"])
        let model = Fix.model([mail, work])
        model.deleteLineup("Mail")
        model.renameLineup(from: "Work", to: "Mail")
        let rows = Fix.rows(model)
        #expect(rows.map(\.oldValue) == ["Work", nil])
        #expect(Set(rows.map(\.id)).count == 2)
        #expect(rows.last?.revert == SettingsRowRevert.none)
        // A restored Space reads the renamed lineup's own cells.
        #expect(
            model.baseline(restoring: "3").lineups.map(\.cells)
                == [work.cells]
        )
        // While another holds the saved name, the rename has no ↺.
        model.renameLineup(from: "Mail", to: "Play")
        model.addLineup(.currentSpaces)
        model.renameLineup(from: "1", to: "Work")
        let blocked = try #require(
            Fix.rows(model).first { $0.instance == "Play" }
        )
        #expect(blocked.revert == SettingsRowRevert.none)
    }

    @Test("a Space renamed onto a deleted one's name is not it")
    func spaceOntoDeletedName() {
        let model = Fix.model([Fix.lineup("Work", [Fix.left: "1"])])
        model.config.removeSpace("1")
        model.renameSpace(from: "3", to: "1")
        #expect(model.config.lineups[0].cells.isEmpty)
        #expect(Fix.rows(model).isEmpty)
        // A new Space under a freed name is not the renamed one.
        let next = Fix.model([work])
        next.renameSpace(from: "3", to: "mail")
        next.config.spaces.append("3")
        next.renameSpace(from: "3", to: "web")
        #expect(next.draftLog.spaces.names == ["3": "mail"])
        #expect(Fix.rows(next).isEmpty)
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
