import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Save as new profile… with an edit to a tiling-off value (#4513): the
/// new profile gets it as the Save left it in the page's file.
@Suite("Save as new profile… keeps a tiling-off edit (#4513)", .serialized)
@MainActor
struct SaveAsNewTilingOffTests {
    private typealias Table = RuleReachTable<Bool>

    private func profile(
        _ name: String,
        _ own: TilingToggleSettings = TilingToggleSettings()
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.settings.tiling = own
        return profile
    }

    private func makeModel(
        _ own: TilingToggleSettings = TilingToggleSettings()
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        try core.guiConfigStore.save(GuiConfig())
        try core.profiles.save(profile("Work", own))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func shared(_ key: String, _ core: KiwiCore) throws -> Bool {
        let base = core.appWideSettled
        let values = [
            Table.tilingStartKey: base.tilingStartGlobal,
            Table.offHidesBordersKey: base.tilingOffHidesBorders,
            Table.offHidesBarsKey: base.tilingOffHidesBars,
        ]
        return try #require(values[key] as Bool?)
    }

    private func own(_ key: String, _ name: String, _ core: KiwiCore)
        throws -> Bool?
    {
        let leaf = try #require(Table.tilingLeaves[key])
        return try core.profiles.read(name: name)
            .settings.tiling[keyPath: leaf]
    }

    @Test(
        "an own value edited is the saved one in both, and live",
        arguments: RuleReachTable<Bool>.tilingLeaves.keys.sorted(),
        [true, false]
    )
    func ownValueEdited(_ key: String, _ edit: Bool) throws {
        let leaf = try #require(Table.tilingLeaves[key])
        var stored = TilingToggleSettings()
        stored[keyPath: leaf] = !edit
        let model = try makeModel(stored)
        let core = model.core
        model.config.settings.tiling[keyPath: leaf] = edit
        model.saveAsNewProfile(named: "Travel")
        #expect(model.profileWarning == nil)
        try #require(core.profiles.currentName == "Travel")
        let base = try shared(key, core)
        for name in ["Work", "Travel"] {
            let held = try own(key, name, core)
            #expect((held ?? base) == edit, "\(name)")
        }
        let travel = try own(key, "Travel", core)
        let work = try own(key, "Work", core)
        #expect(travel == work)
        #expect(core.tiler.settings.tiling[keyPath: leaf] == travel)
        #expect(!model.isDirty)
    }

    @Test("a start value edited starts the new profile's Spaces by it")
    func startIsLive() throws {
        for edit in [true, false] {
            var stored = TilingToggleSettings()
            stored.start = !edit
            let model = try makeModel(stored)
            model.config.settings.tiling.start = edit
            model.saveAsNewProfile(named: "Travel")
            #expect(
                model.core.state.tilingStart.startsTiled(SpaceID("1"))
                    == edit
            )
        }
    }

    /// The control: a value the page does not save comes from live, one
    /// a command set for the session included.
    @Test("a session value beside the edit is stored as before")
    func sessionValueBesideTheEdit() throws {
        var stored = TilingToggleSettings()
        stored.offHidesBorders = false
        let model = try makeModel(stored)
        let core = model.core
        #expect(
            core.execute(
                "tiling.set_off_hides_bars",
                args: [.bool(true)]
            ).isSuccess
        )
        model.liveSettingsMoved()
        model.config.settings.tiling.offHidesBorders = true
        #expect(model.savedTilingKeys == [Table.offHidesBordersKey])
        model.saveAsNewProfile(named: "Travel")
        let work = try own(Table.offHidesBarsKey, "Work", core)
        let travel = try own(Table.offHidesBarsKey, "Travel", core)
        #expect(work == nil)
        #expect(travel == true)
        #expect(core.tiler.settings.tiling.offHidesBars == true)
        let base = try shared(Table.offHidesBordersKey, core)
        let borders = try own(Table.offHidesBordersKey, "Travel", core)
        #expect((borders ?? base) == true)
    }
}
