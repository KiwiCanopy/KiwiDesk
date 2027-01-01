import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shared layer deleted here and added again before the Save: Work has
/// the shared gestures of it, and Home loses nothing (#4575).
extension LayerSwitchGestureDraftTests {
    func rejoin(_ model: SettingsModel, _ names: String...) {
        for name in names { #expect(model.addLayer(name)) }
    }

    /// The page reads what the files would have, so a Save of it alone
    /// writes no gesture.
    private func expectQuiet(
        _ model: SettingsModel,
        _ home: LayerGestures,
        sourceLocation: SourceLocation = #_sourceLocation
    ) throws {
        let pass = try #require(model.layeredReach)
        let encoded = try #require(model.encodedReach)
        #expect(
            pass.gestures.resolved(for: "Work")
                == encoded.gestures.resolved(for: "Work"),
            sourceLocation: sourceLocation
        )
        #expect(
            encoded.gestures.resolved(for: "Home")
                == RuleReachTable<GestureAction>.gestureSeedsUnder(
                    home,
                    shortcutBase: .standard
                ),
            sourceLocation: sourceLocation
        )
    }

    @Test(
        "a layer added back after its delete has the shared gestures",
        arguments: [false, true]
    )
    func rejoinedLayerHasItsGestures(renamed: Bool) throws {
        let gestures = onTap(other, layer: "Coding")
        let model = try model(gestures)
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        #expect(page(model, "Coding") == other)
        try expectQuiet(model, gestures)
        guard renamed else { return }
        model.renameLayer("Coding", to: "Code")
        #expect(page(model, "Code") == other)
        #expect(model.savedGestures()["Code"][tap]?.action == other)
        #expect(try stored(model, "Home", "Code") == other)
    }

    @Test("a layer added back has the profile's own gestures (#4582)")
    func rejoinedLayerHasOwn() throws {
        let mine = GestureAction.run(LuaAction(lua: "y()"))
        let gestures = onTap(other, layer: "Coding")
        let model = try model(gestures, own: onTap(mine, layer: "Coding"))
        #expect(page(model, "Coding") == mine)
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        #expect(page(model, "Coding") == mine)
        #expect(model.reachEdits.isEmpty)
        try expectQuiet(model, gestures)
    }

    /// A file's pass over the deletes ran by name, so each order of the
    /// two names is a case, and so is which one comes back.
    @Test(
        "a switch between two deleted layers is off in this profile alone",
        arguments: [["Coding"], ["Other"], ["Coding", "Other"]],
        [false, true]
    )
    func rejoinedLayersBesideADelete(
        _ back: [String],
        deletedLast: Bool
    ) throws {
        let gestures = LayerGestures([
            "Coding": GestureMap([tap: .bound(switchTo("Other"))]),
            "Other": GestureMap([tap: .bound(switchTo("Coding"))]),
        ])
        let model = try model(gestures)
        let names = ["Coding", "Other"]
        if deletedLast, let first = back.first, back.count == 1 {
            model.deleteLayer(first, .here)
            rejoin(model, first)
            for name in names where name != first {
                model.deleteLayer(name, .here)
            }
        } else {
            for name in names { model.deleteLayer(name, .here) }
            for name in deletedLast ? back.reversed() : back {
                rejoin(model, name)
            }
        }
        for name in back {
            let to = name == "Coding" ? "Other" : "Coding"
            let has = back.contains(to) ? switchTo(to) : nil
            #expect(page(model, name) == has)
        }
        try expectQuiet(model, gestures)
    }

    @Test("a layer deleted everywhere leaves no switch on one added back")
    func rejoinedLayerBesideADeleteEverywhere() throws {
        let gestures = onTap(switchTo("Other"), layer: "Coding")
        let model = try model(gestures)
        model.deleteLayer("Coding", .here)
        model.deleteLayer("Other", .everywhere)
        rejoin(model, "Coding")
        #expect(page(model, "Coding") == nil)
        try expectQuiet(model, LayerGestures())
    }

    /// Work's own map turned the shared gesture off.
    @Test("the layers put back whole leave no shared gesture behind")
    func wholeRevertOfARejoinedLayer() throws {
        let gestures = onTap(other, layer: "Coding")
        let model = try model(
            gestures,
            own: LayerGestures(["Coding": GestureMap([tap: .unbound])])
        )
        let saved = model.config.gesture
        #expect(page(model, "Coding") == nil)
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        #expect(page(model, "Coding") == nil)
        model.takeTheirs(.shortcuts(.layers))
        #expect(model.config.gesture == saved)
        #expect(model.reachEdits.isEmpty)
        try expectQuiet(model, gestures)
    }

    /// A tick taken back left the edit equal to the files' members with
    /// Work counted in, and so dropped it.
    @Test(
        "a tick taken back leaves a joined layer joined",
        arguments: [false, true]
    )
    func tickTakenBackKeepsTheJoin(deleted: Bool) throws {
        let gestures = onTap(other, layer: "Coding")
        let model =
            deleted ? try model(gestures) : try leftOut(gestures)
        if deleted { model.deleteLayer("Coding", .here) }
        rejoin(model, "Coding")
        model.setLayerProfile("Coding", "Home", false)
        model.setLayerProfile("Coding", "Home", true)
        let pass = try #require(model.layeredReach)
        #expect(pass.layerTable.resolved("Coding", for: "Work") != nil)
        #expect(page(model, "Coding") == other)
        try expectQuiet(model, gestures)
    }

    /// What `savedGestures` says by hand is what the layer pass does to
    /// the files, whatever Work had of its own on the gesture.
    @Test(
        "the saved page agrees with the files after a layer is added back",
        arguments: [
            nil, KiwiDeskCore.GestureEntry.unbound,
            .bound(.run(LuaAction(lua: "y()"))),
        ],
        [nil, RuleRemoval.here, .everywhere]
    )
    func savedPageMatchesTheFiles(
        mine: KiwiDeskCore.GestureEntry?,
        other: RuleRemoval?
    ) throws {
        var gestures = LayerGestures([
            "Coding": GestureMap([tap: .bound(switchTo("Other"))]),
            "Other": GestureMap([tap: .bound(switchTo("Coding"))]),
        ])
        let own = mine.map { entry in
            LayerGestures([
                "Coding": GestureMap([tap: entry]),
                "Other": GestureMap([tap: entry]),
            ])
        }
        let model = try model(gestures, own: own)
        model.deleteLayer("Coding", .here)
        if let other { model.deleteLayer("Other", other) }
        rejoin(model, "Coding")
        if other == .everywhere {
            gestures = gestures.removing("Other", over: .standard)
        }
        var kept = other == nil ? switchTo("Other") : nil
        if case .bound(let own)? = mine { kept = own }
        if mine == .unbound { kept = nil }
        #expect(page(model, "Coding") == kept)
        #expect(model.savedGestures() == model.config.gesture)
        try expectQuiet(model, gestures)
        model.renameLayer("Coding", to: "Code")
        #expect(page(model, "Code") == kept)
        #expect(model.savedGestures() == model.config.gesture)
        try expectQuiet(model, gestures.renaming("Coding", to: "Code"))
    }
}
