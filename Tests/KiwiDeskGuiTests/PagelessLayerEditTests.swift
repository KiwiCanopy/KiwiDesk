import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A layer renamed or deleted while a built-in arrangement is live, so
/// no profile is on the page, reaches every profile's file as it does
/// with one loaded (#4371). Each test reads the files after a Save.
@Suite("Layer edits with no profile loaded (#4371)", .serialized)
@MainActor
struct PagelessLayerEditTests {
    private let tap = GestureKey(.tap5)

    private var map: GestureMap {
        GestureMap([tap: .bound(.run(LuaAction(lua: "x()")))])
    }

    private func row(_ combo: String, _ lua: String) -> KeyBinding {
        KeyBinding(combo: combo, lua: lua)
    }

    /// gui.json shares `nav`, with `a()` on H and `b()` on J; Home is
    /// stored and nothing is loaded.
    private func makeModel(
        _ override: KeyLayerOverride?,
        gesture: LayerGestures? = nil
    ) throws -> SettingsModel {
        LocalizationManager.shared.select("en")
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [
                    row(
                        "alt+n",
                        KeybindingCatalog.switchLayerCommand("nav").lua
                    )
                ]
            ),
            KeyLayer(
                name: "nav",
                bindings: [row("h", "a()"), row("j", "b()")]
            ),
        ]
        try core.guiConfigStore.save(config)
        var home = Profile(
            name: "Home",
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings(),
            gesture: gesture
        )
        home.layers = override
        try core.profiles.write(home)
        let model = makeTestModel(core: core)
        model.reload()
        try #require(model.reachProfile == nil)
        try #require(model.pendingReach == nil)
        return model
    }

    /// Home's own `c()` on H in `nav`.
    private var ownKey: KeyLayerOverride {
        KeyLayerOverride(
            layers: [KeyLayer(name: "nav", bindings: [row("h", "c()")])]
        )
    }

    private func save(_ model: SettingsModel) {
        model.saveGlobals(mergingLiveSpaces: false)
        #expect(model.profileWarning == nil)
        #expect(!model.isDirty)
    }

    private func home(_ model: SettingsModel) throws -> Profile {
        try model.core.profiles.read(name: "Home")
    }

    /// What Home runs, as `chord lua`, by layer.
    private func runs(_ model: SettingsModel) throws -> [String: Set<String>] {
        let shared = try #require(model.core.guiConfigStore.load()?.layers)
        let layers = try home(model).layers?.resolved(onto: shared) ?? shared
        return Dictionary(
            uniqueKeysWithValues: layers.map { layer in
                (
                    layer.name,
                    Set(layer.bindings.map { "\($0.combo) \($0.lua)" })
                )
            }
        )
    }

    private var toNav2: Set<String> {
        ["alt+n \(KeybindingCatalog.switchLayerCommand("nav2").lua)"]
    }

    // MARK: Rename

    @Test("a rename takes a profile's own key in the layer along")
    func renameTakesAnOwnKey() throws {
        let model = try makeModel(ownKey)
        model.renameLayer("nav", to: "nav2")
        save(model)
        #expect(
            try runs(model) == [
                KeyLayer.defaultName: toNav2, "nav2": ["h c()", "j b()"],
            ]
        )
    }

    @Test("a profile that leaves the layer out still does after a rename")
    func renameKeepsTheLayerLeftOut() throws {
        let model = try makeModel(KeyLayerOverride(leftOut: ["nav"]))
        model.renameLayer("nav", to: "nav2")
        save(model)
        #expect(try home(model).layers?.leftOut == ["nav2"])
        #expect(try runs(model).keys.sorted() == [KeyLayer.defaultName])
    }

    @Test("a rename takes a profile's gestures in the layer along")
    func renameTakesGestures() throws {
        let model = try makeModel(nil, gesture: LayerGestures(["nav": map]))
        model.renameLayer("nav", to: "nav2")
        save(model)
        #expect(try home(model).gesture == LayerGestures(["nav2": map]))
    }

    /// The rename moves Home's file by itself, so the key's mark must
    /// not wait for a file nothing else moves.
    @Test("a key moved in the Save that renames its layer stays left out")
    func renameAndMove() throws {
        var over = ownKey
        over.removed = ["nav": ["j"]]
        let model = try makeModel(over)
        model.renameLayer("nav", to: "nav2")
        model.config.layers[1].bindings[1].combo = "k"
        save(model)
        #expect(
            try runs(model) == [
                KeyLayer.defaultName: toNav2, "nav2": ["h c()"],
            ]
        )
        #expect(try home(model).layers?.removed["nav2"] == ["k"])
    }

    @Test("a name a profile's own layer has is refused")
    func renameOntoAnOwnLayer() throws {
        let model = try makeModel(
            KeyLayerOverride(layers: [KeyLayer(name: "Focus")])
        )
        #expect(
            model.layerRenameRefusal("nav", "Focus")
                == LayerReachWords.clash("Home", "Focus")
        )
        #expect(model.layerRenameRefusal("nav", "nav2") == nil)
        #expect(!model.canAddLayer("Focus"))
        #expect(model.canAddLayer("Fresh"))
    }

    // MARK: Delete

    @Test("a delete leaves no profile's keys or gestures behind")
    func deleteLeavesNothing() throws {
        let model = try makeModel(ownKey, gesture: LayerGestures(["nav": map]))
        // Home's own keys go too, so it asks first.
        #expect(model.layerDeleteAsks("nav"))
        model.deleteLayer("nav", .everywhere)
        save(model)
        #expect(try runs(model) == [KeyLayer.defaultName: []])
        #expect(try home(model).layers == nil)
        #expect(try home(model).gesture == nil)
    }

    @Test("a delete clears the mark of a profile leaving the layer out")
    func deleteClearsTheMark() throws {
        let model = try makeModel(KeyLayerOverride(leftOut: ["nav"]))
        model.deleteLayer("nav", .everywhere)
        save(model)
        #expect(try home(model).layers == nil)
    }

    @Test("a layer of app rows alone asks while a profile has it")
    func bareLayerAsks() throws {
        let model = try makeModel(nil)
        #expect(model.addLayer("Fresh"))
        #expect(!model.layerDeleteAsks("Fresh"))
        save(model)
        #expect(model.layerDeleteAsks("Fresh"))
    }
}
