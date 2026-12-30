import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A keep of an app-wide value while Settings holds an unsaved draft
/// (#4461 ▸ Ruling 4): the draft keeps its own edits, and its Save
/// leaves the kept value.
@Suite("App-wide keep under a draft (#4461)", .serialized)
@MainActor
struct KeepAppWideDraftTests {
    private func makeModel() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        try core.guiConfigStore.save(config)
        core.setAppWide(persisting: true) {
            $0.visionLenses = [VisionLens(name: "Writing")]
        }
        try core.profiles.save(
            Profile(
                name: "Work",
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        let model = makeTestModel(core: core)
        model.reload()
        core.onRulesKept = { [weak model] in model?.adoptRuleKeep() }
        return model
    }

    private func stored(_ model: SettingsModel) -> [VisionLens] {
        model.core.guiConfigStore.load()?.appWide?.visionLenses ?? []
    }

    @Test("a kept lens and the draft's lens edit both land")
    func draftKeepsItsEdits() throws {
        let model = try makeModel()
        let core = model.core
        model.updateLens("Writing") { $0.keepFocus = false }
        try #require(model.isDirty)
        #expect(
            core.execute(
                "kiwivision.define_lens",
                args: [.object(["name": .string("Reading")])]
            ).isSuccess
        )
        let id = KeepPointer.string(KeepJudge.lensPath)
        #expect(
            core.execute(
                KiwiCore.keepSettingsCommand,
                args: [.string(id)]
            ).isSuccess
        )
        // The keep stores the live list, not the draft's edit.
        #expect(stored(model).map(\.name) == ["Writing", "Reading"])
        #expect(stored(model).first?.keepFocus == true)
        #expect(model.isDirty)
        #expect(model.draftLenses.first?.keepFocus == false)
        #expect(model.draftLenses.map(\.name) == ["Writing", "Reading"])
        model.updateActiveProfile()
        #expect(stored(model).map(\.name) == ["Writing", "Reading"])
        #expect(stored(model).first?.keepFocus == false)
    }

    private func keepLenses(_ model: SettingsModel) {
        #expect(
            model.core.execute(
                KiwiCore.keepSettingsCommand,
                args: [.string(KeepPointer.string(KeepJudge.lensPath))]
            ).isSuccess
        )
    }

    @Test("a kept edit of the drafted lens keeps both fields")
    func sameLensMerges() throws {
        let model = try makeModel()
        model.updateLens("Writing") { $0.keepFocus = false }
        _ = model.core.execute(
            "kiwivision.define_lens",
            args: [.object(["name": .string("Writing"), "dim": .number(80)])]
        )
        keepLenses(model)
        let draft = try #require(model.draftLenses.first)
        #expect(!draft.keepFocus)
        #expect(draft.overrides.dim == 80)
        // The user's edit undone, the draft holds nothing.
        model.updateLens("Writing") { $0.keepFocus = true }
        #expect(model.reachEdits.lenses == nil)
        model.updateLens("Writing") { $0.keepFocus = false }
        model.updateActiveProfile()
        #expect(stored(model).first?.overrides.dim == 80)
        #expect(stored(model).first?.keepFocus == false)
    }

    @Test("a chord follows its lens when a keep takes the new name")
    func chordFollowsTheLens() throws {
        let model = try makeModel()
        model.config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "w",
                        lua: LensLuaArg.toggle("Writing"),
                        kind: .navigation
                    )
                ]
            )
        ]
        #expect(model.renameLens("Writing", to: "Reading") == nil)
        _ = model.core.execute(
            "kiwivision.define_lens",
            args: [.object(["name": .string("Reading")])]
        )
        keepLenses(model)
        #expect(model.draftLenses.map(\.name) == ["Writing", "Reading"])
        let chords = model.config.layers.flatMap(\.bindings)
            .compactMap { LensLuaArg.target(of: $0.lua) }
        #expect(chords == ["Writing"])
    }

    @Test("a dropped new lens's chord never toggles the stored one")
    func droppedLensTakesItsChord() throws {
        let model = try makeModel()
        #expect(model.renameLens("Writing", to: "Notes") == nil)
        model.addLens(named: "Writing")
        model.config.layers = ["Notes", "Writing"].map { lens in
            KeyLayer(
                name: lens == "Notes" ? KeyLayer.defaultName : "Second",
                bindings: [
                    KeyBinding(
                        combo: "w",
                        lua: LensLuaArg.toggle(lens),
                        kind: .navigation
                    )
                ]
            )
        }
        _ = model.core.execute(
            "kiwivision.define_lens",
            args: [.object(["name": .string("Notes")])]
        )
        keepLenses(model)
        #expect(model.draftLenses.map(\.name) == ["Writing", "Notes"])
        let chords = model.config.layers.map { layer in
            layer.bindings.compactMap { LensLuaArg.target(of: $0.lua) }
        }
        #expect(chords == [["Writing"], []])
    }

    @Test("a kept deletion leaves the draft's list")
    func deletionLeavesTheDraft() throws {
        let model = try makeModel()
        model.addLens(named: "Mail")
        _ = model.core.execute(
            "kiwivision.delete_lens",
            args: [.string("Writing")]
        )
        keepLenses(model)
        #expect(model.draftLenses.map(\.name) == ["Mail"])
        model.updateActiveProfile()
        #expect(stored(model).map(\.name) == ["Mail"])
    }

    @Test("a clean page lists the kept lens")
    func cleanPageFollows() throws {
        let model = try makeModel()
        _ = model.core.execute(
            "kiwivision.delete_lens",
            args: [.string("Writing")]
        )
        #expect(model.draftLenses.map(\.name) == ["Writing"])
        _ = model.core.execute(
            KiwiCore.keepSettingsCommand,
            args: [.string(KeepPointer.string(KeepJudge.lensPath))]
        )
        #expect(model.draftLenses.isEmpty)
        #expect(!model.isDirty)
    }
}
