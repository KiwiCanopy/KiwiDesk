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
    typealias Leaf = WritableKeyPath<TilingToggleSettings, Bool?>

    enum Value: CaseIterable {
        case start, borders, bars

        var leaf: Leaf {
            switch self {
            case .start: \.start
            case .borders: \.offHidesBorders
            case .bars: \.offHidesBars
            }
        }
    }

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

    private func shared(_ value: Value, _ core: KiwiCore) -> Bool {
        let base = core.appWideSettled
        return switch value {
        case .start: base.tilingStartGlobal
        case .borders: base.tilingOffHidesBorders
        case .bars: base.tilingOffHidesBars
        }
    }

    private func own(_ value: Value, _ name: String, _ core: KiwiCore)
        throws -> Bool?
    {
        try core.profiles.read(name: name)
            .settings.tiling[keyPath: value.leaf]
    }

    @Test(
        "an own value edited is the saved one in both, and live",
        arguments: Value.allCases,
        [true, false]
    )
    func ownValueEdited(_ value: Value, _ edit: Bool) throws {
        var stored = TilingToggleSettings()
        stored[keyPath: value.leaf] = !edit
        let model = try makeModel(stored)
        let core = model.core
        model.config.settings.tiling[keyPath: value.leaf] = edit
        model.saveAsNewProfile(named: "Travel")
        #expect(model.profileWarning == nil)
        try #require(core.profiles.currentName == "Travel")
        let base = shared(value, core)
        for name in ["Work", "Travel"] {
            #expect(try (own(value, name, core) ?? base) == edit, "\(name)")
        }
        let travel = try own(value, "Travel", core)
        #expect(try travel == own(value, "Work", core))
        #expect(core.tiler.settings.tiling[keyPath: value.leaf] == travel)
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
        #expect(try own(.bars, "Work", core) == nil)
        #expect(try own(.bars, "Travel", core) == true)
        #expect(core.tiler.settings.tiling.offHidesBars == true)
        let base = shared(.borders, core)
        #expect(try (own(.borders, "Travel", core) ?? base) == true)
    }
}
