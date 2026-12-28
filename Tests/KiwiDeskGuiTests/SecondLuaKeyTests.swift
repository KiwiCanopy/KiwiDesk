import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A key recorded on a Lua binding whose action has one already is not
/// saved: both would work and the page draws one (#4437).
@Suite("a Lua binding gets no second key for an action", .serialized)
@MainActor
struct SecondLuaKeyTests {
    private static let lua = "KiwiDesk.focus_space(\"1\")"
    private static let old = "alt+j"
    private static let new = "alt+k"
    private static let other = KeyBinding(combo: "alt+o", lua: "print(9)")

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

    /// The Lua bindings the page lists, as key and Lua.
    private func listed(_ model: SettingsModel) -> [String] {
        model.config.layers[0].bindings.filter(ShortcutsGates.isLuaBinding)
            .filter { $0.lua == Self.lua }.map(\.combo)
    }

    private func save(_ model: SettingsModel) {
        if model.editingProfile != nil {
            model.saveEditedProfile()
        } else {
            model.updateActiveProfile()
        }
        #expect(model.profileWarning == nil)
    }

    /// Records `combo` on the page's Lua binding without a key.
    @discardableResult
    private func record(_ combo: String, on model: SettingsModel) throws
        -> String
    {
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == Self.lua && $0.combo.isEmpty
            }
        )
        model.config.layers[0].bindings[at].combo = combo
        return model.config.layers[0].bindings[at].id.uuidString
    }

    private func named(_ model: SettingsModel) -> [String] {
        model.droppedChords.flatMap { [$0.dropped.combo, $0.kept.combo] }
    }

    /// The Space's own digit loses too: the other profiles may have
    /// something else on it.
    @Test(
        "a key recorded later is not saved",
        arguments: ["alt+k", "control+option+1"],
        [false, true]
    )
    func recordedLater(combo: String, stored: Bool) throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        if stored { model.selectEditTarget("Home") }
        try record(combo, on: model)
        save(model)
        for name in ["Work", "Home", "Travel"] {
            #expect(try keys(model, name) == [Self.old], "\(name)")
        }
        #expect(listed(model) == [""])
        #expect(named(model) == [combo, Self.old])
        #expect(!model.isDirty)
    }

    @Test("a binding added with its key leaves the page")
    func addedWithKey() throws {
        let model = try makeModel()
        model.config.layers[0].bindings.append(
            KeyBinding(combo: Self.new, lua: Self.lua)
        )
        save(model)
        #expect(try keys(model, "Work") == [Self.old])
        #expect(try keys(model, "Home") == [Self.old])
        #expect(base(model).flatMap(\.bindings).count == 1)
        #expect(named(model) == [Self.new, Self.old])
    }

    @Test("the row's ticks go with the key")
    func tickedForSome() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        let id = try record(Self.new, on: model)
        model.setAllProfiles(.key, id, false)
        model.setProfile(.key, id, "Travel", false)
        try #require(model.reachEdits.reach[.key]?[id] != nil)
        save(model)
        for name in ["Work", "Home", "Travel"] {
            #expect(try keys(model, name) == [Self.old], "\(name)")
            #expect(
                try model.core.profiles.read(name: name).layers == nil,
                "\(name)"
            )
        }
    }

    @Test("a key of the profile's own stays")
    func ownKeyStays() throws {
        let model = try makeModel(
            shared: [KeyBinding(lua: Self.lua)],
            work: [Self.key(Self.old)]
        )
        try record(Self.new, on: model)
        save(model)
        #expect(try keys(model, "Work") == [Self.old])
        #expect(try keys(model, "Home").isEmpty)
    }

    @Test("a new profile saved from the page gets no second key either")
    func savedAsNew() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        try record(Self.new, on: model)
        model.saveAsNewProfile(named: "Fresh")
        #expect(model.profileWarning == nil)
        #expect(try keys(model, "Fresh") == [Self.old])
        #expect(try keys(model, "Home") == [Self.old])
    }

    @Test("a key is saved once the old one is cleared")
    func clearedFirst() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        try record(Self.new, on: model)
        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == Self.old }
        )
        model.recordKeyRemoval(row, .everywhere)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        save(model)
        #expect(try keys(model, "Work") == [Self.new])
        #expect(try keys(model, "Home") == [Self.new])
        #expect(model.droppedChords.isEmpty)
    }

    /// Both are in the files, for every profile: one page does not
    /// settle them.
    @Test("two keys the files have stay")
    func filedKeysStay() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), Self.key(Self.new)],
            work: [Self.other]
        )
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == Self.other.lua
            }
        )
        model.config.layers[0].bindings[at].combo = "alt+p"
        save(model)
        #expect(try keys(model, "Work") == [Self.old, Self.new])
        #expect(try keys(model, "Home") == [Self.old, Self.new])
    }

    @Test("a failed Save puts the key and its ticks back")
    func failedSave() throws {
        let model = try makeModel(
            shared: [Self.key(Self.old), KeyBinding(lua: Self.lua)]
        )
        let id = try record(Self.new, on: model)
        model.setAllProfiles(.key, id, false)
        let ticks = try #require(model.reachEdits.reach[.key]?[id])
        model.droppingHiddenKeys { _ in }
        #expect(model.config.layers[0].bindings.last?.combo == Self.new)
        #expect(model.reachEdits.reach[.key]?[id] == ticks)
        #expect(model.droppedChords.isEmpty)
    }
}
