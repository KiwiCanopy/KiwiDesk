import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A layer deleted here and added again before the Save is the layer as
/// it was: the add takes the delete back (#4582).
extension LayerRevertRenameTests {
    @Test(
        "a layer added back is as if it was never deleted",
        arguments: Edit.allCases,
        [false, true]
    )
    func addEqualsNoDelete(edit: Edit, editedFirst: Bool) throws {
        let kept = try makeModel()
        edit.apply(kept)
        let model = try makeModel()
        if editedFirst { edit.apply(model) }
        model.deleteLayer("Coding", .here)
        if !editedFirst { edit.apply(model) }
        #expect(model.addLayer("Coding"))
        #expect(try state(model) == state(kept))
        #expect(model.config.gesture == kept.config.gesture)
        let (now, want) = (model.encodedReach, kept.encodedReach)
        for name in ["Work", "Home"] {
            #expect(
                now?.gestures.resolved(for: name)
                    == want?.gestures.resolved(for: name)
            )
        }
        #expect(model.reachEdits == kept.reachEdits)
    }

    @Test("the profile's own changes to the layer return with it")
    func ownChangesReturn() throws {
        let model = try makeModel()
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let mine = KeyBinding(combo: "ctrl+alt+m", lua: "mine()")
        model.config.layers[at].bindings.append(mine)
        model.config.gesture["Coding"][tap] = .bound(
            .run(LuaAction(lua: "mine()"))
        )
        let gesture = LayerGestureKey("Coding", tap).spelling
        let here = ReachPick(reach: .listed(["Work"]))
        model.reachEdits.reach[.key] = [
            mine.id.uuidString: .listed(["Work"])
        ]
        model.reachEdits.reach[.gesture] = [gesture: here]
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let was = try state(model)
        let gestures = model.config.gesture
        try #require(was[0].contains { $0.contains("mine()") })
        model.deleteLayer("Coding", .here)
        #expect(model.addLayer("Coding"))
        #expect(try state(model) == was)
        #expect(model.config.gesture == gestures)
        #expect(model.reachEdits.isEmpty)
    }

    /// The saved page has no such layer any more.
    @Test("after a Save the add gives the shared layer")
    func addAfterASaveJoins() throws {
        let model = try makeModel()
        model.deleteLayer("Coding", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        #expect(model.addLayer("Coding"))
        #expect(model.reachEdits.layers["Coding"]?.stored == "Coding")
        #expect(
            !model.config.layers[0].bindings.contains { $0.lua == coding }
        )
    }

    /// A layer no other profile shares has no shared copy to join.
    @Test("a layer only this profile had returns with its rows")
    func ownLayerReturns() throws {
        let model = try makeModel()
        model.setLayerProfile("Coding", "Home", false)
        model.setLayerAllProfiles("Coding", false)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let was = try state(model)
        model.deleteLayer("Coding", .here)
        #expect(!model.layerAddRejoins("Coding"))
        #expect(model.addLayer("Coding"))
        #expect(try state(model) == was)
    }

    /// The newer shortcut and gesture keep what they took, and Home
    /// keeps its switch on both.
    @Test("a chord taken since the delete stays with the newer shortcut")
    func takenChordStays() throws {
        let model = try makeModel()
        let home = try state(model)[3]
        model.deleteLayer("Coding", .here)
        let mine = KeyBinding(combo: "ctrl+alt+c", lua: "mine()")
        model.config.layers[0].bindings.append(mine)
        model.reachEdits.reach[.key] = [
            mine.id.uuidString: .listed(["Work"])
        ]
        #expect(model.addLayer("Coding"))
        let rows = model.config.layers[0].bindings
        #expect(rows.contains { $0.id == mine.id })
        #expect(!rows.contains { $0.lua == coding })
        #expect(try state(model)[3] == home)
        #expect(try state(model)[2] == state(model)[0])
        // Home's switch does not hang on what covers it here.
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.id == mine.id }
        )
        model.config.layers[0].bindings[at].combo = "ctrl+alt+j"
        #expect(try state(model)[3] == home)
        #expect(try state(model)[2] == state(model)[0])
    }

    @Test(
        "a gesture that took a switch's place stays, here alone",
        arguments: [false, true]
    )
    func takenGestureStays(added: Bool) throws {
        let model = try makeModel()
        let held = GestureKey(.tap4, [.hyper])
        let row = LayerGestureKey("Coding", held).spelling
        let home = try #require(model.encodedReach?.gestures)
            .resolved(for: "Home")
        model.deleteLayer("Other", .here)
        let mine = GestureAction.run(LuaAction(lua: "mine()"))
        model.config.gesture["Coding"][held] = .bound(mine)
        if added {
            #expect(model.addLayer("Other"))
        } else {
            model.revertLayer(stored: "Other", page: nil)
        }
        #expect(model.config.gesture["Coding"][held]?.action == mine)
        let files = try #require(model.encodedReach?.gestures)
        #expect(files.resolved(row, for: "Work") == mine)
        #expect(files.resolved(for: "Home") == home)
    }

    /// Home still has the switch on the sequence's key.
    @Test(
        "a sequence's key taken since the delete stays, here alone",
        arguments: [false, true]
    )
    func takenEndKeyStays(added: Bool) throws {
        let model = try makeModel()
        let home = try state(model)[3]
        model.deleteLayer("Coding", .here)
        let at = try #require(
            model.config.layers[0].bindings.firstIndex { $0.isSequence }
        )
        model.config.layers[0].bindings[at].steps?.append(
            KeyBinding(combo: "c", lua: "mine()")
        )
        if added {
            #expect(model.addLayer("Coding"))
        } else {
            model.revertLayer(stored: "Coding", page: nil)
        }
        let now = try state(model)
        #expect(now[0].contains { $0.contains("mine()") })
        #expect(now[2] == now[0])
        #expect(now[3] == home)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let saved = try state(model)
        #expect(saved[0] == now[0])
        #expect(saved[3] == home)
    }
}
