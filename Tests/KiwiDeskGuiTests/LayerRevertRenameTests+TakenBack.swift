import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A switch trashed and added again ahead of its layer's delete here.
extension LayerRevertRenameTests {
    /// The row added again is the files' row, so nobody loses it, with
    /// the layer added again too or without it.
    @Test(
        "a switch added again after its trash stays with the others",
        arguments: Trashed.allCases,
        [RuleRemoval.everywhere, .here]
    )
    func trashTakenBack(what: Trashed, answer: RuleRemoval) throws {
        for addsLayer in [false, true] {
            let model = try makeTrashModel()
            let whole = try home(model)
            let page = model.config
            try trash(what, answer, in: model)
            addAgain(page, in: model)
            model.deleteLayer("Other", .here)
            guard addsLayer else {
                let saved = try savedHome(model)
                #expect(saved.rows == whole.rows)
                #expect(saved.gestures == whole.gestures)
                continue
            }
            model.addLayer("Other")
            #expect(rows(model.config.layers) == rows(page.layers))
            #expect(model.config.gesture == page.gesture)
            #expect(model.encodedReach?.isEdited == false)
        }
    }

    /// A rename since the trash says nothing of whose row it is.
    @Test("a sequence added again under a new Space name is the same")
    func trashTakenBackRenamed() throws {
        func edited(trashes: Bool) throws -> [String] {
            let model = try makeTrashModel()
            let at = try #require(
                model.config.layers.firstIndex { $0.name == "Coding" }
            )
            let index = try #require(
                model.config.layers[at].bindings.firstIndex {
                    $0.isSequence
                }
            )
            var files = try #require(model.core.guiConfigStore.load())
            files.layers[at].bindings[index].steps?.append(
                KeyBinding(combo: "s", lua: space("1"))
            )
            try model.core.guiConfigStore.save(files)
            model.reload()
            model.renameSpace(from: "1", to: "Web")
            let page = model.config
            if trashes {
                try trash(.sequence, .everywhere, in: model)
                addAgain(page, in: model)
            }
            model.deleteLayer("Other", .here)
            return try savedHome(model).rows
        }
        let saved = try edited(trashes: true)
        let want = try edited(trashes: false)
        #expect(saved == want)
    }

    /// Another row of the files on the trashed one's chord is not it.
    @Test("a trash stands where another switch takes its chord")
    func trashedChordTaken() throws {
        func edited(deletes: Bool) throws -> [String] {
            let model = try makeTrashModel()
            let at = try #require(
                model.config.layers.firstIndex { $0.name == "Coding" }
            )
            var files = try #require(model.core.guiConfigStore.load())
            for key in ["x", "y"] {
                files.layers[at].bindings.append(
                    KeyBinding(
                        combo: "ctrl+alt+\(key)",
                        lua: KeyLayerEdits.switchLua("Other"),
                        kind: .custom
                    )
                )
            }
            try model.core.guiConfigStore.save(files)
            model.reload()
            let last = model.config.layers[at].bindings.count - 1
            let gone = model.config.layers[at].bindings.remove(at: last - 1)
            model.reachEdits.removal = [
                .key: [gone.id.uuidString: .everywhere]
            ]
            model.config.layers[at].bindings[last - 1].combo = gone.combo
            if deletes { model.deleteLayer("Other", .here) }
            return try savedHome(model).rows.filter { $0.contains("option+x") }
        }
        // The move of the other key is the edit of a row that went.
        let alone = try edited(deletes: false)
        let beside = try edited(deletes: true)
        #expect(alone.count == 1)
        #expect(beside.isEmpty)
    }

    /// A gesture moved onto the trashed one's key is not it, though both
    /// switch to one layer.
    @Test(
        "a gesture's trash stands where another one moves onto its key",
        arguments: [false, true]
    )
    func trashedGestureReplaced(addsLayer: Bool) throws {
        let model = try makeTrashModel()
        let gone = LayerGestureKey("Coding", standard).spelling
        let moved = LayerGestureKey("Coding", hyper).spelling
        let whole = try home(model)
        try #require(whole.gestures[gone] != nil)
        try trash(.gesture, .everywhere, in: model)
        model.config.gesture["Coding"][standard] =
            model.config.gesture["Coding"][hyper]
        model.config.gesture["Coding"][hyper] = nil
        model.reachEdits.origins[
            ReachSubject(family: .gesture, key: gone)
        ] = .some(ReachSubject(family: .gesture, key: moved))
        model.reachEdits.reach[.gesture, default: [:]][gone] =
            ReachPick(reach: .listed(["Work"]))
        model.deleteLayer("Other", .here)
        if addsLayer { model.addLayer("Other") }
        let saved = try savedHome(model)
        #expect(saved.gestures[gone] == nil)
    }

    /// The rows of `page` the draft took off, each a new row.
    private func addAgain(_ page: GuiConfig, in model: SettingsModel) {
        let left = Set(model.config.layers.flatMap(\.bindings).map(\.id))
        model.config = page
        for at in model.config.layers.indices {
            for row in model.config.layers[at].bindings.indices {
                let old = model.config.layers[at].bindings[row]
                guard !left.contains(old.id) else { continue }
                func fresh(_ binding: KeyBinding) -> KeyBinding {
                    var binding = binding
                    binding.id = UUID()
                    binding.steps = binding.steps?.map(fresh)
                    return binding
                }
                model.config.layers[at].bindings[row] = fresh(old)
            }
        }
    }
}
