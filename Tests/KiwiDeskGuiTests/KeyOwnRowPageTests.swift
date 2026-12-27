import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The loaded page's edits of a row its profile holds as its own
/// (#4302): a second key for a shared action, or a row in its own
/// words. Each stays the profile's, and none reaches the shared rows.
/// Every test reads the files after a Save.
@Suite("a profile's own shortcut row on its page (#4302)", .serialized)
@MainActor
struct KeyOwnRowPageTests {
    private static let row = KeyBinding(combo: "alt+h", lua: "print(1)")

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

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    /// Work is loaded, Home stored; `shared` is gui.json's layer.
    private func makeModel(
        _ shared: [KeyBinding],
        work: [KeyBinding]? = nil,
        home: [KeyBinding]? = nil
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer(shared)]
        try core.guiConfigStore.save(config)
        func over(_ rows: [KeyBinding]?) -> KeyLayerOverride? {
            rows.map { KeyLayerOverride(layers: [layer($0)]) }
        }
        try core.profiles.save(profile("Work", over(work)))
        try core.profiles.write(profile("Home", over(home)))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func base(_ model: SettingsModel) -> [KeyLayer] {
        model.core.guiConfigStore.load()?.layers ?? []
    }

    private func file(
        _ model: SettingsModel,
        _ name: String
    ) throws -> KeyLayerOverride? {
        try model.core.profiles.read(name: name).layers
    }

    /// The chords `name` runs `lua` on, as its file resolves them.
    private func chords(
        _ model: SettingsModel,
        _ name: String,
        _ lua: String = row.lua
    ) throws -> [String] {
        let shared = base(model)
        let layers = try file(model, name)?.resolved(onto: shared) ?? shared
        return layers.flatMap(\.bindings).filter { $0.lua == lua }
            .map(\.combo)
    }

    private func save(_ model: SettingsModel) {
        model.updateActiveProfile()
        #expect(model.profileWarning == nil)
    }

    private static let shared = KeyBinding(combo: "alt+j", lua: row.lua)

    private func shared(_ model: SettingsModel) -> [String] {
        base(model).flatMap(\.bindings).filter { $0.lua == Self.row.lua }
            .map(\.combo)
    }

    /// Shared ⌥J, Work's own ⌥H beside it, Work loaded.
    private func edited(
        _ change: (inout [KeyBinding]) -> Void
    ) throws -> SettingsModel {
        let model = try makeModel([Self.shared], work: [Self.row])
        #expect(
            model.config.layers[0].bindings.map(\.combo)
                == ["alt+j", "alt+h"]
        )
        change(&model.config.layers[0].bindings)
        save(model)
        #expect(!model.isDirty)
        return model
    }

    @Test("a deleted own key goes")
    func deleteOwn() throws {
        let model = try edited { $0.removeAll { $0.combo == "alt+h" } }
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a changed own key stays the profile's")
    func changeOwn() throws {
        let model = try edited { $0[1].combo = "alt+k" }
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j", "alt+k"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a deleted shared key leaves the own one the profile's")
    func deleteShared() throws {
        let model = try edited { $0.removeAll { $0.combo == "alt+j" } }
        #expect(shared(model).isEmpty)
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("a changed shared key moves alone")
    func changeShared() throws {
        let model = try edited { $0[0].combo = "alt+k" }
        #expect(shared(model) == ["alt+k"])
        #expect(try chords(model, "Work") == ["alt+k", "alt+h"])
        #expect(try chords(model, "Home") == ["alt+k"])
    }

    @Test("the profile's own words never reach the shared row")
    func ownWordsStayOutOfTheBase() throws {
        var worded = Self.shared
        worded.desc = "Mine"
        let model = try makeModel([Self.shared], work: [worded])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(base(model).flatMap(\.bindings).map(\.desc) == [""])
        let own = try file(model, "Work")?.layers.first?.bindings
        #expect(own?.map(\.desc) == ["Mine"])
    }

    @Test("a shared move onto a chord the profile uses keeps its own row")
    func moveOntoATakenChord() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let rival = KeyBinding(combo: "alt+j", lua: "print(2)")
        let model = try makeModel([Self.row], home: [worded, rival])
        model.config.layers[0].bindings[0].combo = "alt+j"
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+h"])
        #expect(try chords(model, "Home", rival.lua) == ["alt+j"])
    }

    @Test("an own row a shared move left behind is listed as the profile's")
    func reachOfARowLeftBehind() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let model = try makeModel([Self.row], home: [worded])
        model.config.layers[0].bindings[0].combo = "alt+j"
        save(model)
        let key = RuleReachTable<String>.keyID(
            layer: KeyLayer.defaultName,
            lua: Self.row.lua
        )
        let table = try #require(model.encodedReach?.keyLayers)
        #expect(table.values(key, for: "Home") == ["alt+j", "alt+h"])
        #expect(table.values(key, for: "Work") == ["alt+j"])
    }

    /// Two shared chords of one action, and the profile's own third.
    @Test("each of two shared chords is edited alone")
    func twoSharedChords() throws {
        let second = KeyBinding(combo: "alt+l", lua: Self.row.lua)
        func opened() throws -> SettingsModel {
            try makeModel([Self.shared, second], work: [Self.row])
        }
        let moved = try opened()
        moved.config.layers[0].bindings[0].combo = "alt+k"
        save(moved)
        #expect(Set(shared(moved)) == ["alt+k", "alt+l"])
        #expect(
            try Set(chords(moved, "Work")) == ["alt+k", "alt+l", "alt+h"]
        )
        let deleted = try opened()
        deleted.config.layers[0].bindings.removeAll { $0.combo == "alt+l" }
        save(deleted)
        #expect(shared(deleted) == ["alt+j"])
        #expect(try Set(chords(deleted, "Work")) == ["alt+j", "alt+h"])
    }

    @Test("an unrelated Save leaves the profile's file as it is")
    func unrelatedSaveWritesNoKeys() throws {
        let model = try makeModel([Self.shared], work: [Self.row])
        let before = try file(model, "Work")
        #expect(model.pendingReach == nil)
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try file(model, "Work") == before)
        #expect(shared(model) == ["alt+j"])
    }

    @Test("a shared key removed here alone keeps the own one")
    func deleteSharedHere() throws {
        let model = try makeModel([Self.shared], work: [Self.row])
        model.config.layers[0].bindings.removeAll { $0.combo == "alt+j" }
        let key = RuleReachTable<String>.keyID(
            layer: KeyLayer.defaultName,
            lua: Self.row.lua
        )
        model.recordRemoval(.key, key, .here)
        save(model)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    @Test("a stored page edits its own key alone")
    func storedPage() throws {
        let model = try makeModel([Self.shared], home: [Self.row])
        model.selectEditTarget("Home")
        #expect(model.reachProfile == "Home")
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.combo == "alt+h"
            }
        )
        model.config.layers[0].bindings[at].combo = "alt+k"
        model.saveEditedProfile()
        #expect(model.profileWarning == nil)
        #expect(shared(model) == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j", "alt+k"])
    }
}
