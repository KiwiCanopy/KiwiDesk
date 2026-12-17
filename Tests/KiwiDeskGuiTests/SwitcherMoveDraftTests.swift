import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An open Settings draft follows setup's ⌘⇥ answer (#3952), or its
/// Save would put the old shortcut back.
@Suite("Settings follows setup's ⌘⇥ answer (#3952)", .serialized)
@MainActor
struct SwitcherMoveDraftTests {
    private func model() throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        let layer = try #require(config.layers.firstIndex { $0.isDefault })
        config.layers[layer].bindings = [
            DefaultKeybindings.windowSwitcherLastAppRow()
        ]
        try core.guiConfigStore.save(config)
        let model = makeTestModel(core: core)
        model.reload()
        // As `AppDelegate` wires it.
        core.onRulesKept = { [weak model] in model?.adoptRuleKeep() }
        return model
    }

    private func combo(_ layers: [KeyLayer]) -> String? {
        layers.first { $0.isDefault }?.bindings.first?.combo
    }

    @Test("a clean draft re-reads the moved row")
    func cleanDraft() throws {
        let model = try model()
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        #expect(combo(model.config.layers) == "command+tab")
        #expect(!model.isDirty)
    }

    @Test("a dirty draft takes the move beside its own edit")
    func dirtyDraft() throws {
        let model = try model()
        model.config.floatRules.append("com.example.dirty")
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        #expect(combo(model.config.layers) == "command+tab")
        #expect(combo(model.cleanConfig.layers) == "command+tab")
        model.config.floatRules.removeAll { $0 == "com.example.dirty" }
        #expect(!model.isDirty)
    }

    /// The tour's answer is the newer act, as any outside write's.
    @Test("the answer wins over an unsaved edit of that row")
    func answerWins() throws {
        let model = try model()
        let layer = try #require(
            model.config.layers.firstIndex { $0.isDefault }
        )
        model.config.layers[layer].bindings[0].combo = "control+option+y"
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        #expect(combo(model.config.layers) == "command+tab")
        #expect(combo(model.cleanConfig.layers) == "command+tab")
        #expect(!model.isDirty)
    }

    @Test("a stored profile's dirty draft follows the moved base row")
    func storedDraft() throws {
        let model = try model()
        try model.core.profiles.write(
            Profile(
                name: "Home",
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
        )
        model.target = .storedProfile("Home")
        model.reload()
        model.config.floatRules.append("com.example.dirty")
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        #expect(combo(model.config.layers) == "command+tab")
        let base = try #require(model.profileEditingBaseLayers)
        #expect(combo(base) == "command+tab")
    }
}
