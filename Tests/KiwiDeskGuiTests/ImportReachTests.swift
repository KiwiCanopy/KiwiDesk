import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An import replaces a shortcut on the page it is made on; every other
/// profile keeps what it has until it is ticked (#4421).
@Suite("an import takes no other profile's shortcut (#4421)", .serialized)
@MainActor
struct ImportReachTests {
    private static let lua = "KiwiDesk.focus_space(\"1\")"
    private static let digit = "control+option+1"
    private static let names = ["Work", "Home", "Travel"]
    private static let left = "KiwiDesk.focus(\"left\")"
    private static let right = "KiwiDesk.focus(\"right\")"

    private static func row(_ combo: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: lua, kind: .navigation)
    }

    private static func key(_ combo: String) -> KeyBinding {
        KeyBinding(
            combo: combo,
            lua: lua,
            kind: .navigation,
            label: "Go to Space 1"
        )
    }

    /// Home is loaded; `shared` is gui.json's layer, `own` the rows a
    /// profile has of its own and `out` the shared chords it leaves out.
    private func makeModel(
        shared: [KeyBinding],
        own: [String: [KeyBinding]] = [:],
        out: [String: [String]] = [:],
        loading: Bool = true
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: shared)
        ]
        try core.guiConfigStore.save(config)
        for name in Self.names {
            var profile = Profile(
                name: name,
                monitorSets: [MonitorSet(monitors: [])],
                spaces: [SpaceID("1")],
                spaceModes: [:],
                settings: TilingSettings()
            )
            if own[name] != nil || out[name] != nil {
                var layers = KeyLayerOverride(
                    layers: [
                        KeyLayer(
                            name: KeyLayer.defaultName,
                            bindings: own[name] ?? []
                        )
                    ]
                )
                if let chords = out[name] {
                    layers.removed = [KeyLayer.defaultName: chords]
                }
                profile.layers = layers
            }
            if name == "Home", loading {
                try core.profiles.save(profile)
            } else {
                try core.profiles.write(profile)
            }
        }
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func importing(
        _ combo: String,
        _ lua: String = lua,
        on model: SettingsModel
    ) {
        model.importShortcuts([
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: combo, lua: lua)]
            )
        ])
    }

    /// The keys that run `lua` in `name`, as its file has them.
    private func keys(
        _ model: SettingsModel,
        _ name: String,
        _ lua: String = lua
    ) throws -> [String] {
        let base = model.core.guiConfigStore.load()?.layers ?? []
        let layers =
            try model.core.profiles.read(name: name).layers?
            .resolved(onto: base) ?? base
        return layers.flatMap(\.bindings).filter { $0.lua == lua }
            .map(\.combo)
    }

    private func save(_ model: SettingsModel, stored: Bool) {
        if stored {
            model.saveEditedProfile()
        } else {
            model.updateActiveProfile()
        }
        #expect(model.profileWarning == nil)
    }

    /// Opens Home, loaded or as a stored page beside a loaded Work.
    private func page(_ stored: Bool, _ model: SettingsModel) -> String {
        if stored { model.selectEditTarget("Work") }
        return stored ? "Work" : "Home"
    }

    @Test(
        "a Space's own digit replaces the key here",
        arguments: [true, false]
    )
    func digitReplaces(stored: Bool) throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        let here = page(stored, model)
        importing(Self.digit, on: model)
        #expect(model.droppedChords.map(\.dropped.combo) == ["alt+f1"])
        save(model, stored: stored)
        for name in Self.names {
            let expected = name == here ? Self.digit : "alt+f1"
            #expect(try keys(model, name) == [expected], "\(name)")
        }
    }

    @Test("both shared keys stay in the others", arguments: [true, false])
    func twoShared(stored: Bool) throws {
        let model = try makeModel(
            shared: [Self.key("alt+f1"), Self.key("alt+f2")]
        )
        let here = page(stored, model)
        importing(Self.digit, on: model)
        #expect(model.droppedChords.count == 2)
        save(model, stored: stored)
        for name in Self.names {
            let expected =
                name == here ? [Self.digit] : ["alt+f1", "alt+f2"]
            #expect(try keys(model, name) == expected, "\(name)")
        }
    }

    /// Work already has the digit, so the import adds nothing: only
    /// Work gives up the shared key it draws nowhere.
    @Test("a key the page already had takes none from the others")
    func ownDigitStays() throws {
        let model = try makeModel(
            shared: [Self.key("alt+f1")],
            own: ["Work": [Self.key(Self.digit)]]
        )
        model.selectEditTarget("Work")
        importing(Self.digit, on: model)
        save(model, stored: true)
        #expect(try keys(model, "Work") == [Self.digit])
        #expect(try keys(model, "Home") == ["alt+f1"])
        #expect(try keys(model, "Travel") == ["alt+f1"])
    }

    @Test(
        "another action on a shared key stays here",
        arguments: [true, false]
    )
    func otherAction(stored: Bool) throws {
        let model = try makeModel(shared: [Self.row("alt+h", Self.left)])
        let here = page(stored, model)
        importing("alt+h", Self.right, on: model)
        save(model, stored: stored)
        for name in Self.names {
            let isHere = name == here
            #expect(
                try keys(model, name, Self.left) == (isHere ? [] : ["alt+h"]),
                "\(name)"
            )
            #expect(
                try keys(model, name, Self.right) == (isHere ? ["alt+h"] : []),
                "\(name)"
            )
        }
    }

    @Test("a shared key this page leaves out stays in the others")
    func leftOutChord() throws {
        let model = try makeModel(
            shared: [Self.key("alt+f1"), Self.row(Self.digit, Self.left)],
            out: ["Home": [Self.digit]]
        )
        importing(Self.digit, on: model)
        importing("alt+f1", Self.right, on: model)
        save(model, stored: false)
        #expect(try keys(model, "Home") == [Self.digit])
        #expect(try keys(model, "Home", Self.right) == ["alt+f1"])
        for name in ["Work", "Travel"] {
            #expect(try keys(model, name) == ["alt+f1"], "\(name)")
            #expect(
                try keys(model, name, Self.left) == [Self.digit],
                "\(name)"
            )
        }
    }

    @Test("an added shortcut gives no profile a second key")
    func addedBesideOwn() throws {
        let model = try makeModel(
            shared: [],
            own: ["Travel": [Self.row("alt+l", Self.right)]]
        )
        importing("alt+h", Self.right, on: model)
        save(model, stored: false)
        #expect(try keys(model, "Home", Self.right) == ["alt+h"])
        #expect(try keys(model, "Travel", Self.right) == ["alt+l"])
    }

    @Test("an added shortcut nobody has still reaches everyone")
    func addedForAll() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        importing("alt+h", Self.right, on: model)
        save(model, stored: false)
        for name in Self.names {
            #expect(try keys(model, name, Self.right) == ["alt+h"], "\(name)")
            #expect(try keys(model, name) == ["alt+f1"], "\(name)")
        }
    }

    @Test("a profile ticked after the import gets the new key alone")
    func tickedAfterwards() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        importing(Self.digit, on: model)
        let row = try #require(
            model.config.layers[0].bindings.first { $0.lua == Self.lua }
        )
        model.setProfile(.key, row.id.uuidString, "Travel", true)
        save(model, stored: false)
        #expect(try keys(model, "Home") == [Self.digit])
        #expect(try keys(model, "Travel") == [Self.digit])
        #expect(try keys(model, "Work") == ["alt+f1"])
    }

    @Test("the same shortcut again keeps its row")
    func refreshed() throws {
        let model = try makeModel(shared: [Self.key("alt+f1")])
        let before = model.config.layers[0].bindings.map(\.id)
        importing("alt+f1", on: model)
        #expect(model.config.layers[0].bindings.map(\.id) == before)
        #expect(model.reachEdits.reach[.key] ?? [:] == [:])
        #expect(model.reachEdits.removal[.key] ?? [:] == [:])
    }

    /// Work leaves the old shortcut out. The new one is another row,
    /// which that says nothing about.
    @Test("with no profile loaded, a swapped action is a row of its own")
    func noProfileLoaded() throws {
        let model = try makeModel(
            shared: [Self.row("alt+h", Self.left)],
            out: ["Work": ["alt+h"]],
            loading: false
        )
        try #require(model.reachProfile == nil)
        let before = model.config.layers[0].bindings.map(\.id)
        importing("alt+h", Self.right, on: model)
        let after = model.config.layers[0].bindings
        #expect(after.map(\.lua) == [Self.right])
        #expect(after.map(\.id) != before)
    }
}
