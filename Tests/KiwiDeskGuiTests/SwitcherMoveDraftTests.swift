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
        return model
    }

    private func combo(_ layers: [KeyLayer]) -> String? {
        layers.first { $0.isDefault }?.bindings.first?.combo
    }

    @Test("a clean draft re-reads the moved row")
    func cleanDraft() throws {
        let model = try model()
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        model.adoptSwitcherMove(to: .commandTab)
        #expect(combo(model.config.layers) == "command+tab")
        #expect(!model.isDirty)
    }

    @Test("a dirty draft takes the move beside its own edit")
    func dirtyDraft() throws {
        let model = try model()
        model.config.floatRules.append("com.example.dirty")
        #expect(model.core.moveSwitcher(to: .commandTab) == .moved)
        model.adoptSwitcherMove(to: .commandTab)
        #expect(combo(model.config.layers) == "command+tab")
        #expect(combo(model.cleanConfig.layers) == "command+tab")
        model.config.floatRules.removeAll { $0 == "com.example.dirty" }
        #expect(!model.isDirty)
    }

    @Test("the user's own change to that row stays")
    func ownEditStays() throws {
        let model = try model()
        let layer = try #require(
            model.config.layers.firstIndex { $0.isDefault }
        )
        model.config.layers[layer].bindings[0].combo = "control+option+y"
        model.adoptSwitcherMove(to: .commandTab)
        #expect(combo(model.config.layers) == "control+option+y")
        #expect(combo(model.cleanConfig.layers) == "command+tab")
    }
}
