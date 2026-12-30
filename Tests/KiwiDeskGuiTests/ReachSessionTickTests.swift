import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// `tiling.set_off_hides_*` gives the loaded profile a value for the
/// session (#4424): the page follows it, but a Settings Save hands it
/// on to no other profile, as `ReachSessionStartTests` holds for the
/// start value.
@Suite("A session tick is no reach (#4424)", .serialized)
@MainActor
struct ReachSessionTickTests {
    private typealias Table = RuleReachTable<Bool>

    private func model() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    private func setBars(_ on: Bool, in model: SettingsModel) {
        #expect(
            model.core.execute(
                "tiling.set_off_hides_bars",
                args: [.bool(on)]
            ).isSuccess
        )
        model.liveSettingsMoved()
        // Vacuity: the page did follow live.
        #expect(model.tilingOffHidesOn(Table.offHidesBarsKey) == on)
    }

    @Test("a clean draft stays clean, its checklist on the stored value")
    func cleanDraftStaysClean() throws {
        let model = try model()
        setBars(true, in: model)
        #expect(!model.isDirty)
        #expect(model.reachDiffRows().isEmpty)
        #expect(!model.tilingOffHidesReached(Table.offHidesBarsKey))
    }

    @Test("an unrelated Save moves no shared value")
    func unrelatedSaveKeepsTheBase() throws {
        let model = try model()
        setBars(true, in: model)
        model.config.settings.resizeStep += 10
        model.updateActiveProfile()
        let core = model.core
        #expect(!core.appWideSettled.tilingOffHidesBars)
        #expect(
            try core.profiles.read(name: "Home").settings.tiling
                .offHidesBars == nil
        )
        #expect(core.tiler.settings.tiling.offHidesBars == true)
    }

    @Test("saving an edit back over a session value lands the edit")
    func editBackIsSaved() throws {
        let model = try model()
        setBars(true, in: model)
        model.config.settings.tiling.offHidesBars = false
        #expect(model.isDirty)
        model.updateActiveProfile()
        let core = model.core
        let work = try core.profiles.read(name: "Work")
        #expect(work.settings.tiling.offHidesBars == nil)
        #expect(core.tiler.settings.tiling.offHidesBars == nil)
        #expect(!model.tilingOffHidesOn(Table.offHidesBarsKey))
        #expect(!model.isDirty)
    }

    @Test("editing one tick leaves the other's session value")
    func ticksAreJudgedApart() throws {
        let model = try model()
        setBars(true, in: model)
        #expect(!model.savesStoredTiling(Table.offHidesBarsKey))
        model.config.settings.tiling.offHidesBorders = true
        #expect(model.savesStoredTiling(Table.offHidesBordersKey))
        #expect(!model.savesStoredTiling(Table.offHidesBarsKey))
        let kept = model.keepingLiveTilingToggle(
            model.config.settings.tiling
        )
        #expect(kept.offHidesBars == true)
        #expect(kept.offHidesBorders == nil)
    }
}
