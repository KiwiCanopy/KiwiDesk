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
        model.updateActiveProfile()
        #expect(stored(model).map(\.name) == ["Writing", "Reading"])
        #expect(stored(model).first?.keepFocus == false)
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
