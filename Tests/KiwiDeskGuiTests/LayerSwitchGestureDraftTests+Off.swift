import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// An action a switch gesture had replaced, where its layer goes
/// (#4510): off in this profile alone, never in another.
extension LayerSwitchGestureDraftTests {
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

    @Test("a direction turned off stays off in this profile alone")
    func deleteOfAnUnsavedDirection() throws {
        let key = GestureKey(.swipe3, [.option])
        let act = LuaAction(lua: "x()")
        let run = LuaAction(
            lua: KeyLayerEdits.switchLua("Coding"),
            kind: .navigation
        )
        let was = GestureAction.split(
            GestureSplit(arms: [.up: act, .left: act])
        )
        let model = try model(
            LayerGestures([
                KeyLayer.defaultName: GestureMap([key: .bound(was)])
            ])
        )
        model.config.gesture[KeyLayer.defaultName][key] = .bound(
            .split(GestureSplit(arms: [.up: run, .left: act]))
        )
        model.deleteLayer("Coding", .here)
        let gestures = try #require(model.encodedReach).gestures
        let row = LayerGestureKey(KeyLayer.defaultName, key).spelling
        #expect(gestures.resolved(row, for: "Home") == was)
        #expect(
            gestures.resolved(row, for: "Work")
                == .split(GestureSplit(arms: [.left: act]))
        )
    }

    @Test("a trash for every profile stands when a switch took its place")
    func deleteKeepsAnAnsweredTrash() throws {
        let model = try model(onTap(other))
        let row = LayerGestureKey(KeyLayer.defaultName, tap).spelling
        model.recordRemoval(.gesture, row, .everywhere)
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Coding"))
        model.deleteLayer("Coding", .here)
        #expect(try stored(model, "Home") == nil)
    }

    @Test("a joined layer's revert leaves no switch to it")
    func joinedLayerRevert() throws {
        let model = try model(LayerGestures())
        try model.core.profiles.write(leavingCodingOut())
        model.reload()
        #expect(!model.config.layers.contains { $0.name == "Coding" })
        #expect(model.addLayer("Coding"))
        model.config.gesture[KeyLayer.defaultName][tap] =
            .bound(switchTo("Coding"))
        model.revertLayer(stored: nil, page: "Coding")
        #expect(!model.config.layers.contains { $0.name == "Coding" })
        #expect(page(model) == nil)
    }

    private func leavingCodingOut() -> Profile {
        var work = profile("Work")
        work.layers = KeyLayerOverride(leftOut: ["Coding"])
        return work
    }
}
