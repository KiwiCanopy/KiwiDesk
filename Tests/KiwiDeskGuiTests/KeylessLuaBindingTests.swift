import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Lua binding that has no key yet stays a Lua binding when its Lua
/// is a ready-made action's (#4431): filed under that action it would
/// share the action's one row, which draws the binding with the key.
@Suite("a Lua binding without a key stays listed (#4431)", .serialized)
@MainActor
struct KeylessLuaBindingTests {
    private static let goToSpace = "KiwiDesk.focus_space(\"1\")"

    /// The page of a saved desk whose "Go to Space 1" has a key.
    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(
                        combo: "control+option+1",
                        lua: Self.goToSpace,
                        kind: .navigation,
                        label: "Go to Space 1"
                    )
                ]
            )
        ]
        try core.guiConfigStore.save(config)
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
        return model
    }

    /// The Lua the Lua bindings list draws.
    private func listed(_ model: SettingsModel) -> [String] {
        model.config.layers[0].bindings
            .filter(ShortcutsGates.isLuaBinding).map(\.lua)
    }

    private func stored(_ model: SettingsModel) -> [KeyBinding] {
        model.core.guiConfigStore.load()?.layers.first?.bindings ?? []
    }

    @Test("it stays on the page over a Save, and can be removed")
    func staysListed() throws {
        let model = try makeModel()
        #expect(listed(model).isEmpty)
        model.config.layers[0].bindings.append(
            KeyBinding(lua: Self.goToSpace)
        )
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        #expect(stored(model).map(\.combo) == ["control+option+1", ""])
        #expect(listed(model) == [Self.goToSpace])
        #expect(!model.isDirty)

        let row = try #require(
            model.config.layers[0].bindings
                .first(where: ShortcutsGates.isLuaBinding)
        )
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        model.updateActiveProfile()
        #expect(stored(model).map(\.combo) == ["control+option+1"])
    }

    /// The other arms: with a key it is the action's, and a sequence
    /// draws every key it holds, so one without a chord is filed too.
    @Test("one with a key, and a sequence's step, are still filed")
    func theRestIsFiled() {
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    KeyBinding(combo: "control+option+1", lua: Self.goToSpace),
                    KeyBinding(lua: Self.goToSpace),
                    KeyBinding(
                        combo: "control+option+y",
                        kind: .sequence,
                        steps: [KeyBinding(lua: Self.goToSpace)]
                    ),
                ]
            )
        ]
        KeybindingImportClassifier.classify(&config)
        let rows = config.layers[0].bindings
        #expect(rows.map(\.kind) == [.navigation, .custom, .sequence])
        #expect(rows[2].steps?.map(\.kind) == [.navigation])
    }

    /// These cards draw a row per binding and read the Lua, so a row
    /// left in Lua bindings would be drawn twice.
    @Test(
        "one whose card draws every binding is filed without a key",
        arguments: [
            KeybindingCatalog.pocketApp("com.example.app").lua,
            AppleShortcutAction.binding("Notes").lua,
            KeybindingCatalog.appCommand("com.example.app"),
        ]
    )
    func perBindingCardsKeepTheirs(lua: String) {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(lua: lua)]
            )
        ]
        KeybindingImportClassifier.classify(&config)
        #expect(!config.layers[0].bindings.contains { $0.kind == .custom })
    }

    /// An import reads no row without a key, so one already on the page
    /// is no source for the step (#58).
    @Test("a keyless resize sets no resize step on an import")
    func keylessResizeSetsNoStep() {
        var config = GuiConfig()
        let step = config.settings.resizeStep
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(lua: "KiwiDesk.resize(\"x\", 120)")]
            )
        ]
        KeybindingImportClassifier.classify(&config, recoverResizeStep: true)
        #expect(step != 120)
        #expect(config.settings.resizeStep == step)
        config.layers[0].bindings[0].combo = "control+option+r"
        KeybindingImportClassifier.classify(&config, recoverResizeStep: true)
        #expect(config.settings.resizeStep == 120)
    }
}
