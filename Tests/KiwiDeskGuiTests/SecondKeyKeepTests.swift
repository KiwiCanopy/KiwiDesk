import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A profile's own key given new Lua, and a draft of an action with two
/// keys written from outside Settings under it (#4312).
@Suite("a draft keeps an action's other key (#4312)", .serialized)
@MainActor
struct SecondKeyKeepTests {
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
        model.recordKeyRemoval(row, removal)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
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
        model.setAllProfiles(.key, model.rowID(id), true)
        model.setProfile(.key, model.rowID(id), "Home", true)
        model.setProfile(.key, model.rowID(id), "Home", false)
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

    @Test(
        "an own key given new Lua, or a new row, replaces no trashed one",
        arguments: [true, false]
    )
    func rowBesideATrashedOne(_ isNew: Bool) throws {
        let o = KeyBinding(combo: "alt+o", lua: Self.other)
        let model = try makeModel([Self.j], work: [Self.h, o], home: [o])
        let gone = try #require(
            model.config.layers[0].bindings.first { $0.combo == "alt+o" }
        )
        model.recordKeyRemoval(gone, .here)
        model.config.layers[0].bindings.removeAll { $0.id == gone.id }
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == "alt+h" }
        )
        if isNew {
            model.config.layers[0].bindings.remove(at: at)
            model.config.layers[0].bindings.append(
                KeyBinding(combo: "alt+h", lua: Self.other)
            )
        } else {
            model.config.layers[0].bindings[at].lua = Self.other
        }
        save(model)
        #expect(try chords(model, "Work", Self.other) == ["alt+h"])
        #expect(try chords(model, "Home", Self.other) == ["alt+o"])
    }

    // MARK: A write from outside

    private func removeOutside(_ model: SettingsModel, _ combo: String)
        throws
    {
        var snapshot = try #require(model.core.ruleReachSnapshot())
        let opened = snapshot.storedKeyLayers(for: "Work")
        var page = KeyPageDraft(
            profile: "Work",
            isLoaded: true,
            layers: opened,
            opened: opened,
            renames: .none
        )
        let rows = opened.flatMap(\.bindings)
        page.remove(
            try #require(
                rows.first { $0.lua == Self.lua && $0.combo == combo }?.id
            )
        )
        snapshot.encodeKeys(page)
        try model.core.saveRuleReach(snapshot, origin: .outside)
        model.adoptRuleKeep()
    }

    @Test("a second key removed outside leaves an open draft too")
    func removedOutside() throws {
        let model = try makeModel([Self.j, Self.l])
        model.config.settings.gapsGlobal.inner.horizontal += 7
        try removeOutside(model, "alt+l")
        #expect(model.config.layers[0].bindings.map(\.combo) == ["alt+j"])
        save(model)
        #expect(try chords(model) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+j"])
    }

    @Test("a key removed outside leaves the draft's edit of the other")
    func outsideKeepsTheMove() throws {
        let model = try makeModel([Self.j, Self.l])
        model.config.layers[0].bindings[0].combo = "alt+k"
        try removeOutside(model, "alt+l")
        #expect(model.config.layers[0].bindings.map(\.combo) == ["alt+k"])
        save(model)
        #expect(try chords(model) == ["alt+k"])
    }

    @Test("a key removed outside leaves the draft's trash of the other")
    func outsideKeepsTheTrash() throws {
        let model = try makeModel([Self.j, Self.l])
        try trash(model, "alt+j", .here)
        try removeOutside(model, "alt+l")
        #expect(model.config.layers[0].bindings.isEmpty)
        save(model)
        #expect(try chords(model, "Work").isEmpty)
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    // MARK: A row back on its chord

    @Test("a new row on a trashed one's chord puts it back")
    func trashedThenAdded() throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: ["alt+l"])
        try trash(model, "alt+l", .everywhere)
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+l", lua: Self.lua)
        )
        save(model)
        #expect(try chords(model) == ["alt+j", "alt+l"])
        #expect(try chords(model, "Home") == ["alt+j"])
    }
}
