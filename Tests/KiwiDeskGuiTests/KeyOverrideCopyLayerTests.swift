import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A layer act over a copy of that layer a profile's file already
/// holds (#4299): the copy goes along. The rows' half is
/// `KeyOverrideCopyTests`.
@Suite("a copied shared layer follows its layer acts (#4299)", .serialized)
@MainActor
struct KeyOverrideCopyLayerTests {
    private static let row = KeyBinding(combo: "alt+h", lua: "print(1)")
    private static let edit = KeyLayer(
        name: "edit",
        icon: "star",
        bindings: [row]
    )

    private func profile(
        _ name: String,
        _ layers: KeyLayerOverride? = nil
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.layers = layers
        return profile
    }

    /// Work is loaded; Home's file holds a copy of the shared layer.
    private func makeModel() throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [KeyLayer(name: KeyLayer.defaultName), Self.edit]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        try core.profiles.write(
            profile("Home", KeyLayerOverride(layers: [Self.edit]))
        )
        let model = makeTestModel(core: core)
        model.reload()
        #expect(!model.isDirty)
        return model
    }

    /// Home's layers beside the default one, as its file resolves them.
    private func home(_ model: SettingsModel) throws -> [KeyLayer] {
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        let own = try model.core.profiles.read(name: "Home").layers
        return (own?.resolved(onto: shared) ?? shared)
            .filter { $0.name != KeyLayer.defaultName }
    }

    private func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    @Test("a rename takes the copy along")
    func rename() throws {
        let model = try makeModel()
        model.renameLayer("edit", to: "write")
        save(model)
        #expect(try home(model).map(\.name) == ["write"])
        #expect(try home(model).first?.bindings == [Self.row])
    }

    @Test("a layer deleted everywhere leaves no copy")
    func delete() throws {
        let model = try makeModel()
        model.deleteLayer("edit", .everywhere)
        save(model)
        #expect(try home(model).isEmpty)
    }

    @Test("a layer taken from the profile takes its copy")
    func unshare() throws {
        let model = try makeModel()
        model.setLayerAllProfiles("edit", false)
        model.setLayerProfile("edit", "Home", false)
        save(model)
        #expect(try home(model).isEmpty)
    }

    @Test("a new icon reaches the copy")
    func icon() throws {
        let model = try makeModel()
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "edit" }
        )
        model.config.layers[at].icon = "moon"
        save(model)
        #expect(try home(model).map(\.icon) == ["moon"])
    }
}
