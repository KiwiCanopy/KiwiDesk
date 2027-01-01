import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// What the user had changed before a layer's delete is as they left it
/// once the delete is taken back (#4582).
extension LayerRevertRenameTests {
    enum Change: CaseIterable {
        case ownSwitch, endKey, branch, twoKeys, gesture, renamed

        @MainActor func prepare(_ model: SettingsModel) throws {
            switch self {
            case .ownSwitch, .twoKeys:
                let row = KeyBinding(
                    combo: "ctrl+alt+x",
                    lua: KeyLayerEdits.switchLua("Coding")
                )
                model.config.layers[0].bindings.append(row)
                if self == .ownSwitch {
                    model.reachEdits.reach[.key] = [
                        row.id.uuidString: .listed(["Work"])
                    ]
                }
                try #require(model.saveRuleReach() == .landed)
                model.reload()
            default: break
            }
        }

        @MainActor func apply(_ model: SettingsModel) throws {
            switch self {
            case .ownSwitch:
                model.config.layers[0].bindings.removeAll {
                    $0.combo == "ctrl+alt+x"
                }
            case .endKey, .branch:
                let at = try #require(
                    model.config.layers[0].bindings.firstIndex {
                        $0.isSequence
                    }
                )
                let gone = self == .endKey ? "c" : "n"
                model.config.layers[0].bindings[at].steps?.removeAll {
                    $0.combo == gone
                }
            case .twoKeys: break
            case .gesture:
                model.config.gesture["Coding"][GestureKey(.tap4, [.hyper])] =
                    .bound(.run(LuaAction(lua: "mine()")))
            case .renamed: model.renameLayer("Coding", to: "Code")
            }
        }
    }

    @Test(
        "a change made before the delete is still there after the add",
        arguments: Change.allCases,
        [Edit.none, .base]
    )
    func changeBeforeStays(change: Change, then: Edit) throws {
        let name = change == .gesture ? "Other" : "Coding"
        let kept = try makeModel()
        try change.prepare(kept)
        try change.apply(kept)
        then.apply(kept)
        let model = try makeModel()
        try change.prepare(model)
        try change.apply(model)
        let page = change == .renamed ? "Code" : name
        model.deleteLayer(page, .here)
        then.apply(model)
        #expect(model.addLayer(page))
        try expectSame(model, kept)
    }

    @Test("a rename's ↺ leaves a gesture's change for every profile")
    func renameRevertKeepsTheReach() throws {
        let kept = try makeModel()
        try Change.gesture.apply(kept)
        let model = try makeModel()
        try Change.gesture.apply(model)
        model.renameLayer("Other", to: "Misc")
        model.revertLayer(stored: "Other", page: "Misc")
        try expectSame(model, kept)
    }

    @Test("a lens's ↺ brings back a sequence's key for it")
    func lensRevertBringsEndKeys() throws {
        let model = try makeModel()
        model.deleteLens("Writing")
        model.revertLens(stored: "Writing", page: nil)
        #expect(try state(model) == state(makeModel()))
    }

    /// Coding's switch to Other leaves with Coding, not before Other.
    @Test(
        "two deleted layers come back whole in either order",
        arguments: [["Coding", "Other"], ["Other", "Coding"]],
        [["Coding", "Other"], ["Other", "Coding"]]
    )
    func twoDeletes(deleted: [String], added: [String]) throws {
        let model = try makeModel()
        for name in deleted { model.deleteLayer(name, .here) }
        for name in added { #expect(model.addLayer(name)) }
        try expectSame(model, makeModel())
    }

    @Test("the name of two deleted layers brings back the later one")
    func laterDeleteHasTheName() throws {
        let model = try makeModel()
        model.renameLayer("Other", to: "Misc")
        model.deleteLayer("Misc", .here)
        model.renameLayer("Third", to: "Misc")
        model.deleteLayer("Misc", .here)
        #expect(model.addLayer("Misc"))
        #expect(model.reachEdits.layers["Misc"]?.stored == "Third")
    }

    /// The record names the gesture as the files do.
    @Test("a gesture changed before a delete keeps its reach over a rename")
    func changedGestureFollowsARename() throws {
        let kept = try makeModel()
        try Change.gesture.apply(kept)
        kept.renameLayer("Coding", to: "Code")
        let model = try makeModel()
        try Change.gesture.apply(model)
        model.deleteLayer("Other", .here)
        model.renameLayer("Coding", to: "Code")
        #expect(model.addLayer("Other"))
        try expectSame(model, kept)
    }

    /// The add leaves the switch off the page, and Home has it still.
    @Test("a switch trashed before its layer's delete keeps its chord")
    func trashedBeforeTheDelete() throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let row = model.config.layers[at].bindings.remove(at: 0)
        try #require(row.lua == KeyLayerEdits.switchLua("Other"))
        model.reachEdits.removal = [.key: [row.id.uuidString: .here]]
        model.deleteLayer("Other", .here)
        model.setShortcutBase(.hyper)
        #expect(model.addLayer("Other"))
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
    }
}
