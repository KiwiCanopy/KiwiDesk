import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// One Save that edits a shared row and the profile's own beside it
/// (#4302): each row stands for the one it was opened as, so neither
/// takes the other's place. Every test reads the files after a Save.
@Suite("a page's rows keep their identity (#4302)", .serialized)
@MainActor
struct KeyRowIdentityTests {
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

    /// Shared ⌥J, Work's own ⌥H beside it, Work loaded and saved.
    private func edited(
        _ change: (inout [KeyBinding]) -> Void
    ) throws -> SettingsModel {
        let model = try makeModel([Self.shared], work: [Self.row])
        change(&model.config.layers[0].bindings)
        save(model)
        return model
    }

    @Test("the own key goes and the shared one takes its chord")
    func sharedTakesTheOwnChord() throws {
        let model = try edited {
            $0.remove(at: 1)
            $0[0].combo = "alt+h"
        }
        #expect(shared(model) == ["alt+h"])
        #expect(try chords(model, "Work") == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("Replace moves the shared key onto the own one's chord")
    func replaceEmptiesTheOwnRow() throws {
        let model = try edited {
            $0[0].combo = "alt+h"
            $0[1].combo = ""
        }
        #expect(shared(model) == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
        #expect(try chords(model, "Work").first == "alt+h")
    }

    @Test("a cleared own row hides no other unbound row")
    func clearedRowHidesNoOther() throws {
        let unbound = KeyBinding(combo: "", lua: "print(3)")
        let model = try makeModel([Self.shared, unbound], work: [Self.row])
        let at = try #require(
            model.config.layers[0].bindings.firstIndex {
                $0.combo == "alt+h"
            }
        )
        model.config.layers[0].bindings[at].combo = ""
        save(model)
        #expect(try chords(model, "Work", unbound.lua) == [""])
        #expect(base(model).flatMap(\.bindings).count == 2)
    }

    @Test("the chord of the own key, taken in the Save of a base switch")
    func baseSwitchInTheSameSave() throws {
        let stored = KeyBinding(combo: "control+option+j", lua: Self.row.lua)
        let model = try makeModel([stored], work: [Self.row])
        ShortcutBaseSwitch.apply(.hyper, to: &model.config)
        #expect(model.config.layers[0].bindings[0].combo != stored.combo)
        model.config.layers[0].bindings.remove(at: 1)
        model.config.layers[0].bindings[0].combo = "alt+h"
        save(model)
        #expect(shared(model) == ["alt+h"])
        #expect(try chords(model, "Home") == ["alt+h"])
    }

    @Test("both shared rows a profile leaves out keep their words")
    func leftOutRowsKeepTheirWords() throws {
        var first = Self.shared
        first.desc = "a"
        let second = KeyBinding(combo: "alt+l", lua: Self.row.lua, desc: "b")
        let model = try makeModel([first, second], work: [])
        var profile = try model.core.profiles.read(name: "Work")
        profile.layers = KeyLayerOverride(
            layers: [],
            removed: [KeyLayer.defaultName: ["alt+j", "alt+l"]]
        )
        try model.core.profiles.write(profile)
        model.reload()
        model.config.layers[0].bindings.append(
            KeyBinding(combo: "alt+x", lua: "print(7)")
        )
        save(model)
        let rows = base(model).flatMap(\.bindings)
            .filter { $0.lua == Self.row.lua }
        #expect(rows.map(\.combo) == ["alt+j", "alt+l"])
        #expect(rows.map(\.desc) == ["a", "b"])
    }

    @Test("the shared key goes and the own one changes")
    func ownNeverFillsTheSharedPlace() throws {
        let model = try edited {
            $0.remove(at: 0)
            $0[0].combo = "alt+k"
        }
        #expect(shared(model).isEmpty)
        #expect(try chords(model, "Work") == ["alt+k"])
        #expect(try chords(model, "Home").isEmpty)
    }

    @Test("rows the profile rebinds in place are no edit")
    func reboundRowsAreNoEdit() throws {
        func focus(_ combo: String, _ way: String) -> KeyBinding {
            KeyBinding(
                combo: combo,
                lua: "KiwiDesk.focus(\"\(way)\")",
                kind: .navigation
            )
        }
        let model = try makeModel(
            [focus("alt+h", "left"), focus("alt+j", "down")],
            work: [Self.row, KeyBinding(combo: "alt+j", lua: "print(2)")]
        )
        model.config.settings.gapsGlobal.inner.horizontal += 7
        #expect(model.encodedReach?.pageMoved == false)
    }

    @Test("the order of the page's rows is no edit")
    func rowOrderIsNoEdit() throws {
        let other = KeyBinding(combo: "alt+k", lua: "print(2)")
        let model = try makeModel([Self.shared], work: [Self.row, other])
        model.config.layers[0].bindings.reverse()
        #expect(model.encodedReach?.pageMoved == false)
        model.config.layers[0].bindings[0].combo = "alt+n"
        #expect(model.encodedReach?.pageMoved == true)
    }

    @Test("a profile's file and its page file one value")
    func fileAndPageAgree() throws {
        let second = KeyBinding(combo: "alt+l", lua: Self.row.lua)
        let taken = KeyBinding(combo: "alt+h", lua: "print(2)")
        let model = try makeModel(
            [taken, Self.shared, second],
            work: [Self.row],
            home: [Self.row]
        )
        for name in ["Work", "Home"] {
            var profile = try model.core.profiles.read(name: name)
            profile.layers?.removed = [KeyLayer.defaultName: ["alt+j"]]
            try model.core.profiles.write(profile)
        }
        model.reload()
        #expect(model.pendingReach == nil)
        model.config.settings.gapsGlobal.inner.horizontal += 7
        save(model)
        #expect(try Set(chords(model, "Home")) == ["alt+h", "alt+l"])
    }

    @Test("a stored page's move leaves its own words out of the base")
    func storedPageWords() throws {
        var worded = Self.shared
        worded.desc = "Mine"
        let model = try makeModel([Self.shared], home: [worded])
        model.selectEditTarget("Home")
        model.config.layers[0].bindings[0].combo = "alt+k"
        model.saveEditedProfile()
        #expect(model.profileWarning == nil)
        #expect(shared(model) == ["alt+k"])
        #expect(base(model).flatMap(\.bindings).map(\.desc) == [""])
    }

    @Test("one changed word takes no other along")
    func oneWordAlone() throws {
        var worded = Self.shared
        worded.desc = "Mine"
        let model = try makeModel([Self.shared], work: [worded])
        model.config.layers[0].bindings[0].symbol = "star"
        save(model)
        #expect(base(model).flatMap(\.bindings).map(\.desc) == [""])
    }

    /// Its trash takes the key from this page alone, so it must not
    /// ask about the other holder.
    @Test("the trash of an own key another profile holds asks nothing")
    func ownKeyOfTwoProfiles() throws {
        let model = try makeModel(
            [Self.shared],
            work: [Self.row],
            home: [Self.row]
        )
        var home = try model.core.profiles.read(name: "Home")
        home.layers?.removed = [KeyLayer.defaultName: ["alt+j"]]
        try model.core.profiles.write(home)
        model.reload()
        let layer = KeyLayer.defaultName
        let rows = model.config.layers[0].bindings
        let first = try #require(rows.first { $0.combo == "alt+j" })
        model.recordKeyRemoval(first, layer: layer, .here)
        model.config.layers[0].bindings.removeAll { $0.id == first.id }
        let own = try #require(model.config.layers[0].bindings.first)
        let key = RuleReachTable<String>.keyID(layer: layer, lua: own.lua)
        let reading = model.keyReach(key, value: own.combo)
        #expect(reading?.users == ["Work", "Home"])
        #expect(model.keyRemovalReach(own, layer: layer) == nil)
    }

    @Test("a removal from outside keeps the own rows in a dirty draft")
    func outsideRemoval() throws {
        var worded = Self.row
        worded.desc = "Mine"
        let more = KeyBinding(combo: "alt+m", lua: Self.row.lua)
        let model = try makeModel([Self.shared], work: [worded, more])
        model.config.floatRules.append("com.dirty")
        #expect(
            model.core.execute("shortcut.remove", args: [.string("alt+j")])
                .isSuccess
        )
        model.adoptRuleKeep()
        for config in [model.config, model.cleanConfig] {
            let rows = config.layers[0].bindings
            #expect(rows.map(\.combo) == ["alt+h", "alt+m"])
            #expect(rows.map(\.desc) == ["Mine", ""])
        }
        save(model)
        #expect(try chords(model, "Work") == ["alt+h", "alt+m"])
    }

    @Test("a removal from outside beside an unbound own row takes no other")
    func outsideRemovalKeepsUnboundRows() throws {
        let own = KeyBinding(combo: "", lua: Self.row.lua)
        let other = KeyBinding(combo: "", lua: "print(3)")
        let model = try makeModel([Self.shared, other], work: [own])
        model.config.floatRules.append("com.dirty")
        #expect(
            model.core.execute("shortcut.remove", args: [.string("alt+j")])
                .isSuccess
        )
        model.adoptRuleKeep()
        for config in [model.config, model.cleanConfig] {
            #expect(config.layers[0].bindings.map(\.lua).contains(other.lua))
        }
        save(model)
        #expect(try chords(model, "Home", other.lua) == [""])
    }
}
