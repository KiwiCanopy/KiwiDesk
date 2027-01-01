import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What a way back in the draft leaves of the gestures (#4510).
extension LayerSwitchGestureDraftTests {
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

    @Test("the layers put back whole keep a gesture's ticks")
    func wholeLayersKeepThePicks() throws {
        let model = try model(onTap(other, layer: "Coding"))
        model.renameLayer("Coding", to: "Code")
        let mine = GestureAction.run(LuaAction(lua: "y()"))
        model.config.gesture["Code"][tap] = .bound(mine)
        let page = LayerGestureKey("Code", tap).spelling
        model.reachEdits.reach[.gesture] = [
            page: ReachPick(reach: .listed(["Work"]))
        ]
        model.takeTheirs(.shortcuts(.layers))
        let saved = LayerGestureKey("Coding", tap).spelling
        let gestures = try #require(model.encodedReach).gestures
        #expect(gestures.resolved(saved, for: "Work") == mine)
        #expect(gestures.resolved(saved, for: "Home") == other)
    }
}
