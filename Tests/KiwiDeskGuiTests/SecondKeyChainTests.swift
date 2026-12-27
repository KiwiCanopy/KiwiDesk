import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Several chords changed in one Save (#4312): what each profile left
/// out stays out, and nothing it held goes.
@Suite("several keys changed in one Save (#4312)", .serialized)
@MainActor
struct SecondKeyChainTests {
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
        "the first key gone, the second's new chord takes its place",
        arguments: [[], ["alt+l"]],
        ["Work", "Home"]
    )
    func firstGoneSecondMoved(_ leftOut: [String], page: String) throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: leftOut)
        if page == "Home" {
            guard leftOut.isEmpty else { return }
            model.selectEditTarget("Home")
        }
        model.config.layers[0].bindings.removeAll { $0.combo == "alt+j" }
        try record(model, "alt+l", "alt+m")
        save(model)
        #expect(try chords(model) == ["alt+m"])
        #expect(try chords(model, "Work") == ["alt+m"])
        #expect(
            try chords(model, "Home") == (leftOut.isEmpty ? ["alt+m"] : [])
        )
    }

    @Test(
        "a freed chord another action takes brings no left-out one back",
        arguments: ["alt+j", "alt+l"]
    )
    func freedChordTaken(_ old: String) throws {
        let k = KeyBinding(combo: "alt+k", lua: Self.other)
        let model = try makeModel([Self.j, Self.l, k], homeLeavesOut: [old])
        try record(model, old, "alt+m")
        try record(model, "alt+k", old)
        save(model)
        let kept = old == "alt+j" ? "alt+l" : "alt+j"
        #expect(try Set(chords(model, "Work")) == [kept, "alt+m"])
        #expect(try chords(model, "Home") == [kept])
        for name in [nil, "Work", "Home"] {
            #expect(try chords(model, name, Self.other) == [old])
        }
    }

    @Test("a left-out key's mark never hides the action that takes its chord")
    func markNeverHidesAnother() throws {
        let k = KeyBinding(combo: "alt+k", lua: Self.other)
        let model = try makeModel([Self.j, k], homeLeavesOut: ["alt+j"])
        try record(model, "alt+j", "alt+m")
        try record(model, "alt+k", "alt+j")
        save(model)
        #expect(try chords(model, "Home").isEmpty)
        #expect(try chords(model, "Home", Self.other) == ["alt+j"])
        #expect(try chords(model, "Work") == ["alt+m"])
    }

    @Test("both keys shifted, a profile keeps leaving the first one out")
    func bothShifted() throws {
        let model = try makeModel([Self.j, Self.l], homeLeavesOut: ["alt+j"])
        try record(model, "alt+l", "alt+m")
        try record(model, "alt+j", "alt+l")
        save(model)
        #expect(try Set(chords(model)) == ["alt+l", "alt+m"])
        #expect(try Set(chords(model, "Work")) == ["alt+l", "alt+m"])
        #expect(try chords(model, "Home") == ["alt+m"])
    }
}
