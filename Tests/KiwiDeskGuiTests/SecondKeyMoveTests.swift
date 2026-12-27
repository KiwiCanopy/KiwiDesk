import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A new chord recorded on one of an action's two shared keys, and a
/// second one added (#4312): each reaches the profiles as a change of
/// the first key does.
@Suite("a shared key changes the same, first or second (#4312)", .serialized)
@MainActor
struct SecondKeyMoveTests {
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

    private func record(
        _ model: SettingsModel,
        _ old: String,
        _ new: String
    ) throws {
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.combo == old }
        )
        model.config.layers[0].bindings[at].combo = new
    }

    @Test(
        "a new chord on a shared key is every profile's",
        arguments: ["alt+j", "alt+l"],
        ["Work", "Home"]
    )
    func changeReachesAll(_ old: String, page: String) throws {
        let model = try makeModel([Self.j, Self.l])
        if page == "Home" { model.selectEditTarget("Home") }
        try record(model, old, "alt+m")
        let row = try #require(model.keyReach(key(Self.lua), value: "alt+m"))
        #expect(row.shared)
        #expect(Set(row.users) == ["Work", "Home"])
        let other = page == "Home" ? "Work" : "Home"
        #expect(
            model.reachDiffRows().contains {
                $0.instance == "reach.\(other).\(key(Self.lua))"
            }
        )
        save(model)
        let left = Set(["alt+j", "alt+l", "alt+m"]).subtracting([old])
        for name in [nil, "Work", "Home"] {
            #expect(try Set(chords(model, name)) == left, "\(name ?? "")")
        }
    }

    @Test(
        "a profile that leaves the key out leaves the new chord out",
        arguments: ["alt+j", "alt+l"]
    )
    func leftOutStaysOut(_ old: String) throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: [old])
        try record(model, old, "alt+m")
        let row = try #require(model.keyReach(key(Self.lua), value: "alt+m"))
        #expect(row.leftOut == ["Home"])
        save(model)
        let kept = old == "alt+j" ? "alt+l" : "alt+j"
        #expect(try Set(chords(model, "Work")) == [kept, "alt+m"])
        #expect(try chords(model, "Home") == [kept])
    }

    @Test(
        "the action holding the new chord elsewhere is named",
        arguments: ["alt+j", "alt+l"],
        [true, false]
    )
    func takerIsNamed(_ old: String, ticked: Bool) throws {
        let held = KeyBinding(combo: "alt+m", lua: Self.other)
        let model = try makeModel([Self.j, Self.l], home: [held])
        try record(model, old, "alt+m")
        let id = key(Self.lua)
        let row = try #require(model.keyReach(id, value: "alt+m"))
        #expect(row.takenBy["Home"] == Self.other)
        #expect(row.leftOut == ["Home"])
        if ticked {
            model.setProfile(.key, model.rowID(id, "alt+m"), "Home", true)
        }
        save(model)
        let kept = old == "alt+j" ? "alt+l" : "alt+j"
        #expect(
            try Set(chords(model, "Home"))
                == (ticked ? [kept, "alt+m"] : [kept])
        )
        #expect(
            try chords(model, "Home", Self.other)
                == (ticked ? [] : ["alt+m"])
        )
    }

    @Test("a new chord takes it from the shared action that held it")
    func takesFromAShared() throws {
        let held = KeyBinding(combo: "alt+m", lua: Self.other)
        let model = try makeModel([Self.j, Self.l, held])
        model.config.layers[0].bindings.removeAll { $0.lua == Self.other }
        try record(model, "alt+l", "alt+m")
        save(model)
        for name in [nil, "Work", "Home"] {
            #expect(try Set(chords(model, name)) == ["alt+j", "alt+m"])
            #expect(try chords(model, name, Self.other).isEmpty)
        }
    }

    @Test("two actions swap their second chords")
    func swap() throws {
        let first = KeyBinding(combo: "alt+o", lua: Self.other)
        let second = KeyBinding(combo: "alt+m", lua: Self.other)
        let model = try makeModel([Self.j, Self.l, first, second])
        try record(model, "alt+m", "alt+x")
        try record(model, "alt+l", "alt+m")
        try record(model, "alt+x", "alt+l")
        save(model)
        for name in [nil, "Work", "Home"] {
            #expect(try Set(chords(model, name)) == ["alt+j", "alt+m"])
            #expect(
                try Set(chords(model, name, Self.other))
                    == ["alt+o", "alt+l"]
            )
        }
    }

    @Test("a profile on the second key alone takes its new chord")
    func filedOnTheSecond() throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: ["alt+j"])
        model.selectEditTarget("Home")
        try record(model, "alt+l", "alt+m")
        save(model)
        #expect(try Set(chords(model)) == ["alt+j", "alt+m"])
        #expect(try Set(chords(model, "Work")) == ["alt+j", "alt+m"])
        #expect(try chords(model, "Home") == ["alt+m"])
    }

    @Test("a second key added is shared, and names who holds its chord")
    func added() throws {
        let held = KeyBinding(combo: "alt+m", lua: Self.other)
        let model = try makeModel([Self.j], home: [held])
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+m", lua: Self.lua)
        )
        let row = try #require(model.keyReach(key(Self.lua), value: "alt+m"))
        #expect(row.takenBy["Home"] == Self.other)
        save(model)
        #expect(try chords(model) == ["alt+j", "alt+m"])
        #expect(try chords(model, "Home") == ["alt+j"])
        #expect(try chords(model, "Home", Self.other) == ["alt+m"])
    }

    @Test(
        "a stored page's swap keeps the other action's third chord",
        arguments: ["alt+j", ""]
    )
    func storedSwap(_ rival: String) throws {
        let model = try makeModel([
            Self.j, KeyBinding(combo: "alt+k", lua: Self.other),
            KeyBinding(combo: "alt+m", lua: Self.other),
        ])
        model.selectEditTarget("Home")
        try record(model, "alt+k", "alt+x")
        try record(model, "alt+j", "alt+k")
        try record(model, "alt+x", rival)
        save(model)
        for name in [nil, "Work", "Home"] {
            #expect(try chords(model, name) == ["alt+k"])
            #expect(
                try Set(chords(model, name, Self.other)) == [rival, "alt+m"]
            )
        }
    }

    @Test("with its first key left out, a profile's second still is shared")
    func secondAloneIsShared() throws {
        let model = try makeModel([Self.j, Self.l])
        let row = try #require(
            model.config.layers[0].bindings.first { $0.combo == "alt+j" }
        )
        model.recordKeyRemoval(row, .here)
        model.config.layers[0].bindings.removeAll { $0.id == row.id }
        try record(model, "alt+l", "alt+k")
        save(model)
        #expect(try Set(chords(model)) == ["alt+j", "alt+k"])
        #expect(try Set(chords(model, "Home")) == ["alt+j", "alt+k"])
        #expect(try chords(model, "Work") == ["alt+k"])
    }

    @Test("a second key added on a stored page is that profile's")
    func addedOnAStoredPage() throws {
        let model = try makeModel([Self.j])
        model.selectEditTarget("Home")
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+m", lua: Self.lua)
        )
        let row = try #require(model.keyReach(key(Self.lua), value: "alt+m"))
        #expect(!row.shared)
        #expect(row.users == ["Home"])
        save(model)
        #expect(try chords(model) == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j", "alt+m"])
    }
}
