import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A Lua binding with a key for an action whose row draws another
/// binding stays listed: filed under the action, it would work and be
/// drawn nowhere (#4437).
@Suite("a second key for an action stays listed (#4437)", .serialized)
@MainActor
struct SecondLuaKeyTests {
    private static let lua = "KiwiDesk.focus_space(\"1\")"
    private static let old = "alt+j"
    private static let new = "alt+k"

    private static func key(_ combo: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: lua,
            kind: .navigation,
            label: "Go to Space 1"
        )
    }

    /// Work is loaded, Home and Travel stored. `shared` is gui.json's
    /// layer, `work` the rows Work has of its own.
    private func makeModel(
        shared: [KeyBinding] = [key(old)],
        work: [KeyBinding] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: shared)
        ]
        try core.guiConfigStore.save(config)
        for name in ["Work", "Home", "Travel"] {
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
                        KeyLayer(name: KeyLayer.defaultName, bindings: work)
                    ]
                )
            }
            if name == "Work" {
                try core.profiles.save(profile)
            } else {
                try core.profiles.write(profile)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func base(_ model: SettingsModel) -> [KeyLayer] {
        model.core.guiConfigStore.load()?.layers ?? []
    }

    /// The keys that go to the Space in `name`, as its file has them.
    private func keys(_ model: SettingsModel, _ name: String) throws
        -> [String]
    {
        let base = base(model)
        let layers =
            try model.core.profiles.read(name: name).layers?
            .resolved(onto: base) ?? base
        return layers.flatMap(\.bindings).filter {
            $0.lua == Self.lua && !$0.combo.isEmpty
        }.map(\.combo)
    }

    /// The keys of the Lua bindings the page lists for the Space.
    private func listed(_ model: SettingsModel) -> [String] {
        model.config.layers[0].bindings.filter(ShortcutsGates.isLuaBinding)
            .filter { $0.lua == Self.lua }.map(\.combo)
    }

    /// The key the action's own row draws.
    private func drawn(_ model: SettingsModel) -> String? {
        drawn(model.config, Self.lua)
    }

    private func drawn(_ config: GuiConfig, _ lua: String) -> String? {
        config.layers[0].bindings.first {
            $0.kind == .navigation && $0.lua == lua
        }?.combo
    }

    private func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    private func classified(_ rows: [KeyBinding]) -> GuiConfig {
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: rows)
        ]
        KeybindingImportClassifier.classify(&config)
        return config
    }

    @Test("a key recorded later is listed, and can be removed")
    func recordedLater() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == Self.lua && $0.combo.isEmpty
            }
        )
        model.config.layers[0].bindings[at].combo = Self.new
        save(model)
        #expect(drawn(model) == Self.old)
        #expect(listed(model) == [Self.new])
        for name in ["Work", "Home", "Travel"] {
            #expect(try keys(model, name) == [Self.old, Self.new], "\(name)")
        }

        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == Self.new }
        )
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        save(model)
        for name in ["Work", "Home", "Travel"] {
            #expect(try keys(model, name) == [Self.old], "\(name)")
        }
    }

    @Test("a binding added with its key is listed")
    func addedWithKey() throws {
        let model = try makeModel()
        model.config.layers[0].bindings.append(
            KeyBinding(combo: Self.new, lua: Self.lua)
        )
        save(model)
        #expect(drawn(model) == Self.old)
        #expect(listed(model) == [Self.new])
    }

    @Test("a key of the profile's own beside a shared one is listed")
    func ownBesideShared() throws {
        let model = try makeModel(
            work: [KeyBinding(combo: Self.new, lua: Self.lua)]
        )
        #expect(drawn(model) == Self.old)
        #expect(listed(model) == [Self.new])
    }

    @Test("the action's row draws its own binding, whatever the order")
    func storedAhead() {
        let config = classified([
            KeyBinding(combo: Self.new, lua: Self.lua),
            Self.key(Self.old),
        ])
        #expect(
            config.layers[0].bindings.map(\.kind) == [.custom, .navigation]
        )
        #expect(drawn(config, Self.lua) == Self.old)
    }

    /// The row draws it all the same, as one with no key.
    @Test("a binding of the row without a key takes the row too")
    func keylessHolder() {
        let config = classified([
            Self.key(""), KeyBinding(combo: Self.new, lua: Self.lua),
        ])
        #expect(
            config.layers[0].bindings.map(\.kind) == [.navigation, .custom]
        )
    }

    /// The one row owns every spelling of its lens.
    @Test("two spellings of one lens are one action")
    func lensSpellings() {
        let config = classified([
            KeyBinding(combo: Self.old, lua: "kiwivision.toggle(\"Work\")"),
            KeyBinding(combo: Self.new, lua: "kiwivision.toggle(\"work\")"),
        ])
        #expect(
            config.layers[0].bindings.map(\.kind) == [.navigation, .custom]
        )
    }

    /// The dedupe an adoption takes next tells the spellings apart.
    @Test("an adoption lists the second spelling of a lens")
    func adoptedLensSpellings() {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: ["Work", "work"].enumerated().map {
                    KeyBinding(
                        combo: $0.offset == 0 ? Self.old : Self.new,
                        lua: "kiwivision.toggle(\"\($0.element)\")"
                    )
                }
            )
        ]
        KeybindingImportClassifier.classifyForAdoption(&config)
        #expect(
            config.layers[0].bindings.map(\.kind) == [.navigation, .custom]
        )
    }

    /// Controls: what was filed before still is.
    @Test("a lone binding is filed, and so is one whose row is free again")
    func loneIsFiled() throws {
        #expect(
            classified([KeyBinding(combo: Self.new, lua: Self.lua)])
                .layers[0].bindings.map(\.kind) == [.navigation]
        )
        let model = try makeModel(
            shared: [
                Self.key(Self.old), KeyBinding(combo: Self.new, lua: Self.lua),
            ]
        )
        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == Self.old }
        )
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        save(model)
        #expect(drawn(model) == Self.new)
        #expect(listed(model).isEmpty)
    }
}
