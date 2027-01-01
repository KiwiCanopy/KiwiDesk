import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A gesture that switches to a layer follows the layer's rename,
/// delete and revert in a Settings draft (#4510), and an action such
/// a gesture had replaced is never lost with the layer. Work is loaded
/// and edited; Home shares everything. Main-actor spend: one test
/// core, two small file writes and two model reloads per test.
@Suite("Layer switch gestures in a draft (#4510)", .serialized)
@MainActor
struct LayerSwitchGestureDraftTests {
    private let tap = GestureKey(.tap5)
    private let other = GestureAction.run(LuaAction(lua: "x()"))

    /// Two shared layers, "Coding" and "Other", and `gesture` in the
    /// shared maps.
    private func model(_ gesture: LayerGestures) throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer.defaultLayer, KeyLayer(name: "Coding"),
            KeyLayer(name: "Other"),
        ]
        config.gesture = gesture
        try core.guiConfigStore.save(config)
        try core.profiles.save(profile("Work"))
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    private func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    /// `action` on the tap of `layer`.
    private func onTap(
        _ action: GestureAction,
        layer: String = KeyLayer.defaultName
    ) -> LayerGestures {
        LayerGestures([layer: GestureMap([tap: .bound(action)])])
    }

    private func switching() throws -> SettingsModel {
        try model(onTap(switchTo("Coding")))
    }

    private func page(
        _ model: SettingsModel,
        _ layer: String = KeyLayer.defaultName
    ) -> GestureAction? {
        model.config.gesture[layer][tap]?.action
    }

    /// The tap's row in the list of changes.
    private func tapRow(_ model: SettingsModel) -> SettingsDiffRow? {
        let key = LayerGestureKey(KeyLayer.defaultName, tap)
        return SettingsDiffRowSource.rows(for: model).first {
            $0.key == .shortcuts(.gestureBindings)
                && $0.instance == GestureRowInstance.key(key).spelling
        }
    }

    private func switchTo(_ layer: String) -> GestureAction {
        .run(LuaAction(lua: KeyLayerEdits.switchLua(layer), kind: .navigation))
    }

    /// What the encoded files have on the tap, per profile.
    private func stored(_ model: SettingsModel, _ name: String) throws
        -> GestureAction?
    {
        let row = LayerGestureKey(KeyLayer.defaultName, tap).spelling
        return try #require(model.encodedReach).gestures
            .resolved(row, for: name)
    }

    @Test("a rename carries a gesture that switches to the layer")
    func renameCarriesTheSwitch() throws {
        let model = try switching()
        model.renameLayer("Coding", to: "Code")
        #expect(
            model.config.gesture[KeyLayer.defaultName][tap]?.action
                == switchTo("Code")
        )
        #expect(try stored(model, "Work") == switchTo("Code"))
        #expect(try stored(model, "Home") == switchTo("Code"))
    }

    @Test("a delete turns such a gesture off where the layer goes")
    func deleteDropsTheSwitch() throws {
        let model = try switching()
        model.deleteLayer("Coding", .here)
        #expect(
            model.config.gesture[KeyLayer.defaultName][tap]?.action == nil
        )
        #expect(try stored(model, "Work") == nil)
        #expect(try stored(model, "Home") == switchTo("Coding"))
        model.revertLayer(stored: "Coding", page: nil)
        #expect(
            model.config.gesture[KeyLayer.defaultName][tap]?.action
                == switchTo("Coding")
        )
        #expect(try stored(model, "Work") == switchTo("Coding"))
        model.deleteLayer("Coding", .everywhere)
        #expect(try stored(model, "Home") == nil)
    }

    /// The files never had the switch, so a tap left empty would read
    /// as a trash of the action they have, for every profile.
    @Test(
        "a delete takes an unsaved switch off this profile alone",
        arguments: [RuleRemoval.here, .everywhere]
    )
    func deleteOfAnUnsavedSwitch(removal: RuleRemoval) throws {
        let model = try model(onTap(other))
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Coding"))
        model.deleteLayer("Coding", removal)
        #expect(page(model) == nil)
        #expect(try stored(model, "Work") == nil)
        #expect(try stored(model, "Home") == other)
        let row = try #require(tapRow(model))
        model.revert(row)
        #expect(page(model) == other)
        #expect(try stored(model, "Work") == other)
    }

    /// The rule the row was opened as stays Home's.
    @Test("a moved gesture that became a switch leaves its rule to others")
    func deleteOfAMovedSwitch() throws {
        let model = try model(onTap(other))
        let target = GestureKey(.tap2, [.option])
        #expect(model.rekeyGesture(tap, to: target))
        model.config.gesture[KeyLayer.defaultName][target] =
            .bound(switchTo("Coding"))
        model.deleteLayer("Coding", .here)
        #expect(try stored(model, "Work") == nil)
        #expect(try stored(model, "Home") == other)
    }

    @Test("a rename's revert keeps the switches under the saved name")
    func renameRevertKeepsNewSwitches() throws {
        let model = try model(onTap(other))
        model.renameLayer("Coding", to: "Code")
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Code"))
        model.revertLayer(stored: "Coding", page: "Code")
        #expect(page(model) == switchTo("Coding"))
    }

    @Test("a new layer's revert takes its switch off this profile alone")
    func newLayerRevert() throws {
        let model = try model(onTap(other))
        #expect(model.addLayer("Fresh"))
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Fresh"))
        model.revertLayer(stored: nil, page: "Fresh")
        #expect(page(model) == nil)
        #expect(try stored(model, "Home") == other)
    }

    @Test("a layer's revert leaves a trashed switch off")
    func revertLeavesATrash() throws {
        let model = try switching()
        let key = LayerGestureKey(KeyLayer.defaultName, tap).spelling
        model.recordRemoval(.gesture, key, .here)
        model.config.gesture[KeyLayer.defaultName][tap] = nil
        model.deleteLayer("Coding", .here)
        model.revertLayer(stored: "Coding", page: nil)
        #expect(page(model) == nil)
    }

    @Test("a layer deleted here and joined again keeps its gestures")
    func rejoinKeepsTheGestures() throws {
        let model = try model(onTap(other, layer: "Coding"))
        model.deleteLayer("Coding", .here)
        #expect(model.addLayer("Coding"))
        #expect(page(model, "Coding") == other)
        let gestures = try #require(model.encodedReach).gestures
        let row = LayerGestureKey("Coding", tap).spelling
        #expect(gestures.resolved(row, for: "Home") == other)
        #expect(gestures.resolved(row, for: "Work") == other)
    }

    @Test("a revert brings nothing back on a layer that is gone")
    func revertSkipsADeletedLayer() throws {
        let model = try model(onTap(switchTo("Coding"), layer: "Other"))
        model.deleteLayer("Other", .everywhere)
        model.deleteLayer("Coding", .everywhere)
        model.revertLayer(stored: "Coding", page: nil)
        #expect(model.config.gesture["Other"].isEmpty)
        model.revertLayer(stored: "Other", page: nil)
        #expect(page(model, "Other") == switchTo("Coding"))
    }

    @Test("a layer comes back with its switches under today's names")
    func revertedLayerFollowsTheOthers() throws {
        let model = try model(onTap(switchTo("Coding"), layer: "Other"))
        model.renameLayer("Coding", to: "Code")
        model.deleteLayer("Other", .everywhere)
        model.revertLayer(stored: "Other", page: nil)
        #expect(page(model, "Other") == switchTo("Code"))
        model.deleteLayer("Other", .everywhere)
        model.deleteLayer("Code", .everywhere)
        model.revertLayer(stored: "Other", page: nil)
        #expect(page(model, "Other") == nil)
    }

    @Test("a gesture row that followed a layer goes back with it")
    func followedRowRevertsWithTheLayer() throws {
        let model = try switching()
        model.renameLayer("Coding", to: "Code")
        let renamed = try #require(tapRow(model))
        #expect(renamed.revert == .layer(stored: "Coding", page: "Code"))
        model.revert(renamed)
        #expect(page(model) == switchTo("Coding"))
        #expect(model.config.layers.contains { $0.name == "Coding" })
        model.deleteLayer("Coding", .everywhere)
        let deleted = try #require(tapRow(model))
        #expect(deleted.revert == .layer(stored: "Coding", page: nil))
    }

    @Test("a gesture's own ↺ never names a layer the page lost")
    func ownRowRevertsToTodaysName() throws {
        let model = try switching()
        model.renameLayer("Coding", to: "Code")
        model.config.gesture[KeyLayer.defaultName][tap] = .bound(other)
        let row = try #require(tapRow(model))
        #expect(row.revert == .census)
        model.revert(row)
        #expect(page(model) == switchTo("Code"))
        #expect(try stored(model, "Home") == switchTo("Code"))
    }

    @Test("the layers put back whole bring their gestures along")
    func wholeLayersBringTheGestures() throws {
        var gestures = onTap(switchTo("Coding"))
        gestures["Coding"] = GestureMap([tap: .bound(other)])
        let model = try model(gestures)
        model.renameLayer("Coding", to: "Code")
        model.takeTheirs(.shortcuts(.layers))
        #expect(model.config.gesture == gestures)
        model.deleteLayer("Coding", .everywhere)
        model.takeTheirs(.shortcuts(.layers))
        #expect(model.config.gesture == gestures)
        // One of the draft's own takes the stored name.
        model.renameLayer("Other", to: "More")
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("More"))
        model.takeTheirs(.shortcuts(.layers))
        #expect(page(model) == switchTo("Other"))
    }

    @Test("a base's revert beside a rename keeps a pinned seed")
    func baseRevertKeepsAPinnedSeed() throws {
        let seed = try #require(
            GestureSeeds.seeds(on: .standard, layer: KeyLayer.defaultName)
                .sorted { $0.key < $1.key }
                .first { !$0.key.chord.isEmpty }
        )
        var gestures = onTap(switchTo("Coding"))
        gestures[KeyLayer.defaultName][seed.key] = .bound(seed.value)
        let model = try model(gestures)
        model.renameLayer("Coding", to: "Code")
        model.setShortcutBase(.hyper)
        SettingsRevertRegister.writers[.shortcuts(.shortcutBase)]?
            .apply(model, nil)
        #expect(model.config.gesture == model.savedGestures())
        #expect(page(model) == switchTo("Code"))
    }

    @Test("a gesture alone makes a layer's delete ask")
    func aGestureMakesTheDeleteAsk() throws {
        let model = try model(LayerGestures())
        #expect(model.addLayer("Fresh"))
        model.setLayerAllProfiles("Fresh", false)
        model.setLayerProfile("Fresh", "Home", false)
        #expect(!model.layerDeleteAsks("Fresh"))
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Fresh"))
        #expect(model.layerDeleteAsks("Fresh"))
    }
}
