import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A shared layer deleted here and added again before the Save: Work has
/// the shared gestures of it, and Home loses nothing (#4575).
extension LayerSwitchGestureDraftTests {
    private func rejoin(_ model: SettingsModel, _ names: String...) {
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

    @Test("a layer added back leaves the profile's own gestures gone")
    func rejoinedLayerDropsOwn() throws {
        let mine = GestureAction.run(LuaAction(lua: "y()"))
        let gestures = onTap(other, layer: "Coding")
        let model = try model(gestures, own: onTap(mine, layer: "Coding"))
        #expect(page(model, "Coding") == mine)
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        #expect(page(model, "Coding") == other)
        try expectQuiet(model, gestures)
        model.revertLayer(stored: "Coding", page: nil)
        #expect(page(model, "Coding") == mine)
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
        for name in back { #expect(page(model, name) == nil) }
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
        #expect(page(model, "Coding") == other)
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
        let kept = other == nil ? switchTo("Other") : nil
        #expect(page(model, "Coding") == kept)
        #expect(model.savedGestures() == model.config.gesture)
        try expectQuiet(model, gestures)
        model.renameLayer("Coding", to: "Code")
        #expect(page(model, "Code") == kept)
        #expect(model.savedGestures() == model.config.gesture)
        try expectQuiet(model, gestures.renaming("Coding", to: "Code"))
    }

    /// Home still has a Space "1".
    @Test(
        "a layer added back follows a Space renamed in the same draft",
        arguments: [false, true]
    )
    func rejoinedLayerFollowsASpaceRename(renamedFirst: Bool) throws {
        func focus(_ space: String) -> LuaAction {
            LuaAction(
                lua: "KiwiDesk.focus_space(\"\(space)\")",
                kind: .navigation
            )
        }
        let gestures = onTap(.run(focus("1")), layer: "Coding")
        let model = try model(gestures)
        if renamedFirst { #expect(model.renameSpace(from: "1", to: "Web")) }
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        if !renamedFirst { #expect(model.renameSpace(from: "1", to: "Web")) }
        #expect(page(model, "Coding") == .run(focus("Web")))
        #expect(model.savedGestures() == model.config.gesture)
        #expect(try stored(model, "Work", "Coding") == .run(focus("Web")))
        #expect(try stored(model, "Home", "Coding") == .run(focus("1")))
    }

    @Test("a layer added back has its shortcuts on a renamed Space")
    func rejoinedShortcutsFollowASpaceRename() throws {
        func lua(_ space: String) -> String {
            "KiwiDesk.focus_space(\"\(space)\")"
        }
        let model = try model(LayerGestures())
        var config = try #require(model.core.guiConfigStore.load())
        let at = try #require(
            config.layers.firstIndex { $0.name == "Coding" }
        )
        config.layers[at].bindings = [
            KeyBinding(combo: "ctrl+alt+1", lua: lua("1"), kind: .navigation)
        ]
        try model.core.guiConfigStore.save(config)
        model.reload()
        #expect(model.renameSpace(from: "1", to: "Web"))
        model.deleteLayer("Coding", .here)
        rejoin(model, "Coding")
        let files = try #require(model.encodedReach)
        func row(_ layers: [KeyLayer]) -> [String]? {
            layers.first { $0.name == "Coding" }?.bindings.map(\.lua)
        }
        #expect(row(model.config.layers) == [lua("Web")])
        #expect(row(files.keyBase) == [lua("1")])
    }
}
