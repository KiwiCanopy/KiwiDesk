import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What a draft says and keeps while one action has two keys (#4312):
/// each row's reading and trash question, the save pill's rows, a
/// revert, and a write from outside Settings under it.
@Suite("a draft tells an action's keys apart (#4312)", .serialized)
@MainActor
struct SecondKeyDraftTests {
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

    private func row(_ model: SettingsModel, _ combo: String) throws
        -> KeyBinding
    {
        try #require(
            model.config.layers[0].bindings.first { $0.combo == combo }
        )
    }

    private func reaches(_ model: SettingsModel) -> [SettingsDiffRow] {
        model.reachDiffRows().filter {
            $0.instance?.hasPrefix("reach.") == true
        }
    }

    @Test("the second shared key reads as shared, whatever the first does")
    func secondReadsAsShared() throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: ["alt+l"])
        let id = key(Self.lua)
        #expect(model.keyReach(id, value: "alt+j")?.leftOut.isEmpty == true)
        #expect(model.keyReach(id, value: "alt+l")?.leftOut == ["Home"])
        try trash(model, "alt+j", .here)
        let left = try #require(model.keyReach(id, value: "alt+l"))
        #expect(left.shared)
        #expect(left.users == ["Work"])
    }

    @Test("with the first key left out, the second one's trash still asks")
    func secondStillAsks() throws {
        let model = try makeModel([Self.j, Self.l])
        try trash(model, "alt+j", .here)
        let second = try row(model, "alt+l")
        let asks = model.keyRemovalReach(second, layer: KeyLayer.defaultName)
        #expect(asks?.users == ["Work", "Home"])
        try trash(model, "alt+l", .here)
        save(model)
        #expect(try chords(model) == ["alt+j", "alt+l"])
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == ["alt+j", "alt+l"])
    }

    @Test("a key moved first and trashed then goes as it was opened")
    func movedThenTrashed() throws {
        let model = try makeModel([Self.j, Self.l])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == "alt+l" }
        )
        model.config.layers[0].bindings[at].combo = "alt+m"
        try trash(model, "alt+m", .here)
        save(model)
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j", "alt+l"])
    }

    @Test("the pill names a second key another profile loses")
    func pillNamesTheLoss() throws {
        let model = try makeModel([Self.j, Self.l])
        try trash(model, "alt+l", .everywhere)
        let gone = try #require(reaches(model).first)
        #expect(gone.instance == "reach.Home.\(key(Self.lua))")
        try trash(model, "alt+j", .here)
        #expect(!model.reachEdits.isEmpty)
        #expect(model.reachEdits.keepsTo("Work") == false)
    }

    @Test("the pill names a second key a tick takes")
    func pillNamesTheTaking() throws {
        let model = try makeModel([Self.j], home: [Self.h])
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+h", lua: Self.other)
        )
        model.setProfile(.key, key(Self.other), "Home", true)
        let names = reaches(model).map(\.instance)
        #expect(names.contains("reach.Home.\(key(Self.lua))"))
    }

    @Test("a revert brings the row back and forgets its removal")
    func revertForgets() throws {
        let model = try makeModel([Self.j, Self.l])
        try trash(model, "alt+l", .everywhere)
        #expect(!model.reachEdits.isEmpty)
        model.revertBinding(layer: KeyLayer.defaultName, lua: Self.lua)
        #expect(model.reachEdits.isEmpty)
        #expect(!model.isDirty)
    }

    @Test("a tick takes one of two shared keys, the other stays")
    func tickTakesASecondSharedKey() throws {
        let model = try makeModel([Self.j, Self.l], home: [])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == "alt+l" }
        )
        model.recordKeyRemoval(
            model.config.layers[0].bindings[at],
            layer: KeyLayer.defaultName,
            .here
        )
        model.config.layers[0].bindings[at] = KeyBinding(
            combo: "alt+l",
            lua: Self.other
        )
        let id = key(Self.other)
        model.setAllProfiles(.key, id, false)
        #expect(model.keyReach(id)?.takenBy["Home"] == Self.lua)
        model.setProfile(.key, id, "Home", true)
        save(model)
        #expect(try chords(model) == ["alt+j", "alt+l"])
        for name in ["Work", "Home"] {
            #expect(try chords(model, name) == ["alt+j"], "\(name)")
            #expect(try chords(model, name, Self.other) == ["alt+l"])
        }
    }

    // MARK: Own rows under new Lua

    @Test("an own key given a shared action's Lua stays the profile's")
    func ownKeyJoinsASharedAction() throws {
        let shared = KeyBinding(combo: "alt+o", lua: Self.other)
        let model = try makeModel([Self.j, shared], work: [Self.h])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == "alt+h" }
        )
        model.config.layers[0].bindings[at].lua = Self.other
        save(model)
        #expect(try chords(model, nil, Self.other) == ["alt+o"])
        #expect(try chords(model, "Work", Self.other) == ["alt+o", "alt+h"])
        #expect(try chords(model, "Home", Self.other) == ["alt+o"])
    }

    @Test("a key two profiles hold keeps both under new Lua")
    func listedKeyKeepsItsProfiles() throws {
        let model = try makeModel([], work: [Self.h], home: [Self.h])
        model.config.layers[0].bindings[0].lua = Self.other
        save(model)
        #expect(try chords(model, nil, Self.other).isEmpty)
        #expect(try chords(model, "Work", Self.other) == ["alt+h"])
        #expect(try chords(model, "Home", Self.other) == ["alt+h"])
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("an own key under new Lua can still be shared")
    func ownKeyNewLuaShared() throws {
        let model = try makeModel([Self.j], work: [Self.h])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == "alt+h" }
        )
        model.config.layers[0].bindings[at].lua = Self.other
        let id = key(Self.other)
        model.setAllProfiles(.key, id, true)
        model.setProfile(.key, id, "Home", true)
        model.setProfile(.key, id, "Home", false)
        #expect(model.keyReach(id)?.shared == true)
        save(model)
        #expect(try chords(model, nil, Self.other) == ["alt+h"])
    }

    @Test("a shared key under new Lua is still every profile's")
    func sharedKeyNewLua() throws {
        let model = try makeModel([Self.j])
        model.config.layers[0].bindings[0].lua = Self.other
        save(model)
        #expect(try chords(model, nil, Self.other) == ["alt+j"])
    }

    // MARK: A write from outside

    @Test("a second key removed outside leaves an open draft too")
    func removedOutside() throws {
        let model = try makeModel([Self.j, Self.l])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        var snapshot = try #require(model.core.ruleReachSnapshot())
        try snapshot.removeKeyRow(
            key(Self.lua),
            value: "alt+l",
            removal: .everywhere,
            editing: "Work"
        )
        try model.core.saveRuleReach(snapshot, origin: .outside)
        model.adoptRuleKeep()
        #expect(model.config.layers[0].bindings.map(\.combo) == ["alt+j"])
        save(model)
        #expect(try chords(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j"])
    }
}
