import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An import that puts "Go to Space 1" on its own digit drops the key
/// the page had for it. That is a change of key, never a removal from
/// the profiles the page is not about (#4421).
@Suite("an imported Space key replaces the page's (#4421)", .serialized)
@MainActor
struct ImportReplacedKeyTests {
    private static let lua = "KiwiDesk.focus_space(\"1\")"
    private static let digit = "control+option+1"
    private static let names = ["Work", "Home", "Travel"]

    private static func key(_ combo: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: lua,
            kind: .navigation,
            label: "Go to Space 1"
        )
    }

    /// Home is loaded; `shared` are gui.json's keys for the Space, and
    /// `work` the ones Work has of its own.
    private func makeModel(
        shared: [String],
        work: [String] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: shared.map(Self.key)
            )
        ]
        try core.guiConfigStore.save(config)
        for name in Self.names {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if name == "Work", !work.isEmpty {
                profile.layers = KeyLayerOverride(
                    layers: [
                        KeyLayer(
                            name: KeyLayer.defaultName,
                            bindings: work.map(Self.key)
                        )
                    ]
                )
            }
            if name == "Home" {
                try core.profiles.save(profile)
            } else {
                try core.profiles.write(profile)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func importing(_ combo: String, on model: SettingsModel) {
        model.importShortcuts([
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: combo, lua: Self.lua)]
            )
        ])
    }

    /// The keys that go to the Space in `name`, as its file has them.
    private func keys(_ model: SettingsModel, _ name: String) throws
        -> [String]
    {
        let base = model.core.guiConfigStore.load()?.layers ?? []
        let layers =
            try model.core.profiles.read(name: name).layers?
            .resolved(onto: base) ?? base
        return layers.flatMap(\.bindings).filter { $0.lua == Self.lua }
            .map(\.combo)
    }

    private func save(_ model: SettingsModel, stored: Bool) {
        if stored {
            model.saveEditedProfile()
        } else {
            model.updateActiveProfile()
        }
        #expect(model.profileWarning == nil)
    }

    @Test("the shared key moves for everyone", arguments: [true, false])
    func movesForAll(stored: Bool) throws {
        let model = try makeModel(shared: ["alt+f1"])
        if stored { model.selectEditTarget("Work") }
        importing(Self.digit, on: model)
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+f1"])
        save(model, stored: stored)
        for name in Self.names {
            #expect(try keys(model, name) == [Self.digit], "\(name)")
        }
    }

    @Test("a profile unticked before the import keeps the old key")
    func untickedKeeps() throws {
        let model = try makeModel(shared: ["alt+f1"])
        let row = try #require(
            model.config.layers[0].bindings.first { $0.lua == Self.lua }
        )
        model.setAllProfiles(.key, row.id.uuidString, false)
        model.setProfile(.key, row.id.uuidString, "Travel", false)
        importing(Self.digit, on: model)
        save(model, stored: false)
        #expect(try keys(model, "Home") == [Self.digit])
        #expect(try keys(model, "Work") == [Self.digit])
        #expect(try keys(model, "Travel") == ["alt+f1"])
    }

    /// Work already has the digit, so the import adds nothing: only
    /// Work gives up the shared key it draws nowhere.
    @Test("a key the page already had takes none from the others")
    func ownDigitStays() throws {
        let model = try makeModel(shared: ["alt+f1"], work: [Self.digit])
        model.selectEditTarget("Work")
        importing(Self.digit, on: model)
        save(model, stored: true)
        #expect(try keys(model, "Work") == [Self.digit])
        #expect(try keys(model, "Home") == ["alt+f1"])
        #expect(try keys(model, "Travel") == ["alt+f1"])
    }

    @Test("with two shared keys, no profile is left without one")
    func twoShared() throws {
        let model = try makeModel(shared: ["alt+f1", "alt+f2"])
        model.selectEditTarget("Work")
        importing(Self.digit, on: model)
        #expect(model.droppedChords.count == 2)
        save(model, stored: true)
        #expect(try keys(model, "Work") == [Self.digit])
        for name in ["Home", "Travel"] {
            #expect(
                try Set(keys(model, name)) == [Self.digit, "alt+f2"],
                "\(name)"
            )
        }
    }
}
