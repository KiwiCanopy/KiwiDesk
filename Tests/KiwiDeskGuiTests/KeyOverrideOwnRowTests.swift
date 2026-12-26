import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The rows a shared change leaves alone (#4299): a profile's row in
/// its own words, and its second key for an action. The rows that do
/// follow are `KeyOverrideCopyTests`'.
@Suite("a profile's own shortcut row outlives a shared change", .serialized)
@MainActor
struct KeyOverrideOwnRowTests {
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

    @Test("a row in the profile's own words is its own, and stays")
    func ownWordsStay() throws {
        var worded = Self.row
        worded.desc = "Mine"
        for home in [
            [worded], [worded, KeyBinding(combo: "alt+k", lua: Self.row.lua)],
        ] {
            let model = try makeModel([Self.row], home: home)
            #expect(!model.isDirty)
            let before = try file(model, "Home")
            model.config.layers[0].bindings[0].combo = "alt+j"
            save(model)
            #expect(try file(model, "Home") == before)
            model.config.layers[0].bindings = []
            save(model)
            #expect(try file(model, "Home") == before)
        }
    }
    @Test("another action taking its chord leaves a row in own words")
    func ownWordsKeepATakenChord() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let other = KeyBinding(combo: "alt+x", lua: "print(2)")
        let model = try makeModel([Self.row, other], home: [worded])
        let before = try file(model, "Home")
        model.config.layers[0].bindings = [
            KeyBinding(combo: "alt+h", lua: other.lua)
        ]
        save(model)
        #expect(try file(model, "Home") == before)
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("the shortcut base switch leaves a row in own words its chord")
    func ownWordsKeepTheBaseSwitch() throws {
        let seed = try #require(
            DefaultKeybindings.bindings(
                spaces: [SpaceID("1")],
                resizeStep: 50,
                base: .standard
            ).first
        )
        var worded = seed
        worded.desc = "Mine"
        let model = try makeModel([seed], home: [worded])
        model.setShortcutBase(.hyper)
        save(model)
        #expect(try chords(model, "Home", seed.lua).contains(seed.combo))
        let own = try file(model, "Home")?.layers.first?.bindings
        #expect(own?.map(\.desc) == ["Mine"])
    }

    @Test("beside an own row, only the copy follows")
    func copyBesideAnOwnRow() throws {
        let other = KeyBinding(combo: "alt+x", lua: "print(2)")
        var worded = other
        worded.desc = "Mine"
        let model = try makeModel(
            [Self.row, other],
            home: [Self.row, worded]
        )
        model.config.layers[0].bindings[0].combo = "alt+j"
        save(model)
        #expect(try file(model, "Home")?.layers.first?.bindings == [worded])
        #expect(try chords(model, "Home") == ["alt+j"])
    }

    /// Nothing on disk tells it from a copy, and the page shows it as
    /// following from the moment the two match.
    @Test("an own key the shared one moved onto follows from then on")
    func anOwnKeyThatCameToMatch() throws {
        let mine = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        let model = try makeModel([Self.row], home: [mine])
        for chord in ["alt+j", "alt+k"] {
            model.config.layers[0].bindings[0].combo = chord
            save(model)
        }
        #expect(try chords(model, "Home") == ["alt+k"])
    }

    @Test("a second key stays when the shared key moves or goes")
    func secondKeyOutlivesTheSharedOne() throws {
        let shared = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        let model = try makeModel([shared], home: [Self.row, shared])
        model.config.layers[0].bindings[0].combo = "alt+l"
        save(model)
        #expect(try chords(model, "Home").sorted() == ["alt+h", "alt+l"])
        model.config.layers[0].bindings = []
        save(model)
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    /// Two keys for one action look the same on disk whether left over
    /// or meant, so both stay.
    @Test("a second key already on disk stays, and stays put")
    func divergedKeyStays() throws {
        let shared = KeyBinding(combo: "alt+j", lua: Self.row.lua)
        let model = try makeModel([shared], home: [Self.row])
        let before = try file(model, "Home")
        #expect(!model.isDirty)
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try file(model, "Home") == before)
        #expect(try chords(model, "Home") == ["alt+j", "alt+h"])
    }
}
