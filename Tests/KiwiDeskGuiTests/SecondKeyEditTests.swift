import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Edits on the Shortcuts page where one action has two keys (#4312):
/// two shared ones, or one shared and one a profile's own. Every test
/// reads the files after a Save.
@Suite("an edit acts on the key it was made on (#4312)", .serialized)
@MainActor
struct SecondKeyEditTests {
    private static let lua = "print(1)"
    private static let j = KeyBinding(combo: "alt+j", lua: lua)
    private static let l = KeyBinding(combo: "alt+l", lua: lua)
    private static let h = KeyBinding(combo: "alt+h", lua: lua)
    private static let other = "print(2)"

    private func profile(
        _ name: String,
        _ rows: [KeyBinding]?,
        removed: [String] = []
    ) -> Profile {
        var profile = Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1"), SpaceID("2")],
            spaceModes: [:],
            settings: TilingSettings()
        )
        if rows != nil || !removed.isEmpty {
            profile.layers = KeyLayerOverride(
                layers: rows.map { [layer($0)] } ?? [],
                removed: [KeyLayer.defaultName: removed]
            )
        }
        return profile
    }

    private func layer(_ rows: [KeyBinding]) -> KeyLayer {
        KeyLayer(name: KeyLayer.defaultName, bindings: rows)
    }

    /// Work is loaded, Home stored; `shared` is gui.json's layer.
    private func makeModel(
        _ shared: [KeyBinding],
        work: [KeyBinding]? = nil,
        home: [KeyBinding]? = nil,
        homeLeavesOut: [String] = []
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1"), SpaceID("2")]
        config.layers = [layer(shared)]
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work", work))
        try core.profiles.write(
            profile("Home", home, removed: homeLeavesOut)
        )
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    /// The chords `name` runs `lua` on, as its file resolves them; the
    /// shared ones for nil.
    private func chords(
        _ model: SettingsModel,
        _ name: String? = nil,
        _ lua: String = lua
    ) throws -> [String] {
        let shared = model.core.guiConfigStore.load()?.layers ?? []
        let own = try name.map {
            try model.core.profiles.read(name: $0).layers
        }
        let layers = own??.resolved(onto: shared) ?? shared
        return layers.flatMap(\.bindings).filter { $0.lua == lua }
            .map(\.combo)
    }

    private func save(_ model: SettingsModel) {
        if model.editingProfile == nil {
            model.updateActiveProfile()
        } else {
            model.saveEditedProfile()
        }
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    private func key(_ lua: String) -> String {
        RuleReachTable<String>.keyID(layer: KeyLayer.defaultName, lua: lua)
    }

    /// The trash of the row on `combo`, as its button runs it.
    private func trash(
        _ model: SettingsModel,
        _ combo: String,
        _ removal: RuleRemoval
    ) throws {
        let rows = model.config.layers[0].bindings
        let row = try #require(rows.first { $0.combo == combo })
        model.recordKeyRemoval(row, layer: KeyLayer.defaultName, removal)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
    }

    // MARK: Two shared keys

    @Test(
        "a shared key removed here alone stays the others'",
        arguments: [("alt+j", "alt+l"), ("alt+l", "alt+j")],
        ["Work", "Home"]
    )
    func removedHere(_ keys: (gone: String, kept: String), page: String)
        throws
    {
        let model = try makeModel([Self.j, Self.l])
        let another = page == "Work" ? "Home" : "Work"
        if page == "Home" { model.selectEditTarget(page) }
        try trash(model, keys.gone, .here)
        save(model)
        #expect(try chords(model) == ["alt+j", "alt+l"])
        #expect(try chords(model, page) == [keys.kept])
        #expect(try chords(model, another) == ["alt+j", "alt+l"])
    }

    @Test(
        "a shared key removed everywhere leaves the other one",
        arguments: [("alt+j", "alt+l"), ("alt+l", "alt+j")],
        ["Work", "Home"]
    )
    func removedEverywhere(
        _ keys: (gone: String, kept: String),
        page: String
    ) throws {
        let model = try makeModel([Self.j, Self.l])
        if page == "Home" { model.selectEditTarget(page) }
        try trash(model, keys.gone, .everywhere)
        save(model)
        #expect(try chords(model) == [keys.kept])
        #expect(try chords(model, "Work") == [keys.kept])
        #expect(try chords(model, "Home") == [keys.kept])
    }

    // MARK: A chord another profile's second key holds

    @Test("a tick names the action it takes the key from, and takes it")
    func tickTakesASecondKey() throws {
        let model = try makeModel([Self.j], home: [Self.h])
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+h", lua: Self.other)
        )
        let row = try #require(model.keyReach(key(Self.other)))
        #expect(row.takenBy["Home"] == Self.lua)
        #expect(row.leftOut == ["Home"])
        #expect(row.clashing.isEmpty)
        model.setProfile(.key, key(Self.other), "Home", true)
        save(model)
        #expect(try chords(model, "Home") == ["alt+j"])
        #expect(try chords(model, "Home", Self.other) == ["alt+h"])
        #expect(try chords(model, "Work", Self.other) == ["alt+h"])
    }

    @Test("without the tick the other profile's second key stays")
    func untickedKeepsTheSecondKey() throws {
        let model = try makeModel([Self.j], home: [Self.h])
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+h", lua: Self.other)
        )
        save(model)
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
        #expect(try chords(model, "Home", Self.other).isEmpty)
    }

    @Test("a key sequence on that chord is refused there")
    func sequenceIsRefused() throws {
        let model = try makeModel([Self.j], home: [Self.h])
        model.config.layers[0].bindings.append(
            .sequence(
                combo: "alt+h",
                steps: [KeyBinding(combo: "x", lua: Self.other)]
            )
        )
        let id = RuleReachTable<String>.sequenceID(
            layer: KeyLayer.defaultName,
            leader: "alt+h"
        )
        #expect(model.keyReach(id)?.clashing == ["Home"])
        model.setProfile(.key, id, "Home", true)
        save(model)
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
    }

    // MARK: An own row given another action

    @Test("a profile's own second key stays its own under new Lua")
    func ownKeyNewLua() throws {
        let model = try makeModel([Self.j], work: [Self.h])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.combo == "alt+h"
            }
        )
        model.config.layers[0].bindings[at].lua = Self.other
        #expect(model.keyReach(key(Self.other))?.users == ["Work"])
        save(model)
        #expect(try chords(model, nil, Self.other).isEmpty)
        #expect(try chords(model, "Work", Self.other) == ["alt+h"])
        #expect(try chords(model, "Home", Self.other).isEmpty)
        #expect(try chords(model, "Work") == ["alt+j"])
    }
}
