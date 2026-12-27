import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A built-in action draws one key, so a profile's second one works
/// unseen (#4302). A Save of that profile's shortcuts drops it and
/// says so; nothing else does.
@Suite("a hidden second key goes with the page's Save (#4302)", .serialized)
@MainActor
struct HiddenSecondKeyTests {
    private static let row = KeyBinding(
        combo: "alt+h",
        lua: "KiwiDesk.focus(\"left\")",
        kind: .navigation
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

    private static let shared = KeyBinding(
        combo: "alt+j",
        lua: row.lua,
        kind: .navigation
    )
    private static let other = KeyBinding(combo: "alt+o", lua: "print(9)")

    private func space(_ combo: String, _ name: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: "KiwiDesk.focus_space(\"\(name)\")",
            kind: .navigation
        )
    }

    /// The edit that writes the page's own shortcuts: an own row's key.
    private func editOwn(_ model: SettingsModel) throws {
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.lua == Self.other.lua
            }
        )
        model.config.layers[0].bindings[at].combo = "alt+p"
    }

    @Test("the own key goes, the shared one stays, and the page says so")
    func ownKeyGoes() throws {
        let model = try makeModel([Self.shared], work: [Self.row, Self.other])
        try editOwn(model)
        save(model)
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Work", Self.other.lua) == ["alt+p"])
        #expect(try chords(model, "Home") == ["alt+j"])
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+h"])
        #expect(model.droppedChords.map(\.kept.combo) == ["alt+j"])
    }

    @Test("a Space verb keeps its own digit, for this profile alone")
    func digitStays() throws {
        let model = try makeModel(
            [space("alt+j", "1")],
            work: [space("alt+1", "1"), Self.other]
        )
        try editOwn(model)
        save(model)
        let lua = space("", "1").lua
        #expect(try chords(model, "Work", lua) == ["alt+1"])
        #expect(try chords(model, "Home", lua) == ["alt+j"])
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+j"])
    }

    @Test("a digit that stays takes no reach picked for the shared key")
    func digitTakesNoPick() throws {
        let model = try makeModel(
            [space("alt+j", "1")],
            work: [space("alt+1", "1"), Self.other]
        )
        let lua = space("", "1").lua
        let key = RuleReachTable<String>.keyID(
            layer: KeyLayer.defaultName,
            lua: lua
        )
        model.setAllProfiles(.key, model.rowID(key, "alt+j"), false)
        try editOwn(model)
        save(model)
        #expect(try chords(model, "Work", lua) == ["alt+1"])
        #expect(try chords(model, "Home", lua) == ["alt+j"])
    }

    @Test("a key held instead of the shared one stays")
    func heldInstead() throws {
        let model = try makeModel([Self.shared], work: [Self.row, Self.other])
        var profile = try model.core.profiles.read(name: "Work")
        profile.layers?.removed = [KeyLayer.defaultName: ["alt+j"]]
        try model.core.profiles.write(profile)
        model.reload()
        try editOwn(model)
        save(model)
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(model.droppedChords.isEmpty)
    }

    @Test("a missing Space's rows stay")
    func orphanStays() throws {
        let model = try makeModel(
            [space("alt+j", "gone")],
            work: [space("alt+h", "gone"), Self.other]
        )
        try editOwn(model)
        save(model)
        let lua = space("", "gone").lua
        #expect(try chords(model, "Work", lua) == ["alt+j", "alt+h"])
    }

    @Test("a load, another edit and another page's Save drop nothing")
    func otherSavesDropNothing() throws {
        let model = try makeModel(
            [Self.shared],
            work: [Self.row, Self.other],
            home: [Self.row]
        )
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try chords(model, "Work") == ["alt+j", "alt+h"])
        try editOwn(model)
        save(model)
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
    }

    @Test("a stored page's Save drops its own")
    func storedPage() throws {
        let model = try makeModel([Self.shared], home: [Self.row, Self.other])
        model.selectEditTarget("Home")
        try editOwn(model)
        model.saveEditedProfile()
        #expect(model.profileWarning == nil)
        #expect(try chords(model, "Home") == ["alt+j"])
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+h"])
    }

    @Test("a Save that fails after the shortcuts landed still reports")
    func lateFailure() throws {
        let model = try makeModel([Self.shared], work: [Self.row, Self.other])
        let url = model.core.guiConfigStore.url
        func lock(_ locked: Bool) throws {
            try FileManager.default.setAttributes(
                [.immutable: locked],
                ofItemAtPath: url.path
            )
        }
        try editOwn(model)
        model.config.scrollGesture.stepLength += 0.25
        try lock(true)
        defer { try? lock(false) }
        model.updateActiveProfile()
        #expect(model.profileWarning != nil)
        #expect(try chords(model, "Work") == ["alt+j"])
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+h"])
        let page = model.config.layers.flatMap(\.bindings)
        #expect(!page.contains { $0.combo == "alt+h" })
        try lock(false)
        model.updateActiveProfile()
        #expect(try chords(model, "Home") == ["alt+j"])
    }
}
