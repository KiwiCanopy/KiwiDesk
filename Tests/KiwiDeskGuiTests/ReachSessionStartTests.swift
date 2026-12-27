import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// `tiling.set_start` lasts the session: the page follows it, but
/// its checklist and other profiles keep the stored value (#4381).
@Suite("A session start value is no reach (#4381)", .serialized)
@MainActor
struct ReachSessionStartTests {
    /// Work loaded with its own start value, Home following On.
    private func model(own: Bool?) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        var work = profile("Work")
        work.settings.tiling.start = own
        try core.profiles.save(work)
        try core.profiles.write(profile("Home"))
        core.tiler.settings.tiling = work.settings.tiling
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

    private func setStart(_ on: Bool, in model: SettingsModel) {
        #expect(
            model.core.execute("tiling.set_start", args: [.bool(on)])
                .isSuccess
        )
        model.liveSettingsMoved()
        // Vacuity: the page did follow live.
        #expect(model.tilingStartOn == on)
    }

    @Test("a clean draft stays clean")
    func cleanDraftStaysClean() throws {
        let model = try model(own: nil)
        setStart(false, in: model)
        #expect(model.reachDiffRows().isEmpty)
        #expect(!model.isDirty)
    }

    @Test("a tick hands on the stored value, which the checklist names")
    func tickHandsOnTheStoredValue() throws {
        let model = try model(own: false)
        setStart(true, in: model)
        #expect(!model.tilingStartReached)
        model.setProfile(
            .tilingStart,
            RuleReachTable<Bool>.tilingStartKey,
            "Home",
            true
        )
        #expect(model.isDirty)
        #expect(model.reachDiffRows().count == 1)
    }

    @Test("an edited start value is what the checklist names")
    func editIsReached() throws {
        let model = try model(own: false)
        #expect(!model.tilingStartReached)
        model.config.settings.tiling.start = true
        #expect(model.tilingStartReached)
    }
}
