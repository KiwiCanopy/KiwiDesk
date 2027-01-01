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
    let tap = GestureKey(.tap5)
    let other = GestureAction.run(LuaAction(lua: "x()"))

    /// Two shared layers, "Coding" and "Other", and `gesture` in the
    /// shared maps, with Work's `own` over them.
    func model(
        _ gesture: LayerGestures,
        own: LayerGestures? = nil
    ) throws -> SettingsModel {
        let core = makeTestCore()
        var config = GuiConfig()
        config.spaces = [SpaceID("1")]
        config.layers = [
            KeyLayer.defaultLayer, KeyLayer(name: "Coding"),
            KeyLayer(name: "Other"),
        ]
        config.gesture = gesture
        try core.guiConfigStore.save(config)
        var work = profile("Work")
        work.gesture = own
        try core.profiles.save(work)
        try core.profiles.write(profile("Home"))
        let model = makeTestModel(core: core)
        model.reload()
        return model
    }

    func profile(_ name: String) -> Profile {
        Profile(
            name: name,
            monitorSets: [MonitorSet(monitors: [])],
            spaces: [SpaceID("1")],
            spaceModes: [:],
            settings: TilingSettings()
        )
    }

    /// `action` on the tap of `layer`.
    func onTap(
        _ action: GestureAction,
        layer: String = KeyLayer.defaultName
    ) -> LayerGestures {
        LayerGestures([layer: GestureMap([tap: .bound(action)])])
    }

    func switching() throws -> SettingsModel {
        try model(onTap(switchTo("Coding")))
    }

    func page(
        _ model: SettingsModel,
        _ layer: String = KeyLayer.defaultName
    ) -> GestureAction? {
        model.config.gesture[layer][tap]?.action
    }

    /// The tap's row in the list of changes.
    func tapRow(_ model: SettingsModel) -> SettingsDiffRow? {
        let key = LayerGestureKey(KeyLayer.defaultName, tap)
        return SettingsDiffRowSource.rows(for: model).first {
            $0.key == .shortcuts(.gestureBindings)
                && $0.instance == GestureRowInstance.key(key).spelling
        }
    }

    func switchTo(_ layer: String) -> GestureAction {
        .run(LuaAction(lua: KeyLayerEdits.switchLua(layer), kind: .navigation))
    }

    /// What the encoded files have on the tap, per profile.
    func stored(
        _ model: SettingsModel,
        _ name: String,
        _ layer: String = KeyLayer.defaultName
    ) throws -> GestureAction? {
        let row = LayerGestureKey(layer, tap).spelling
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
}
