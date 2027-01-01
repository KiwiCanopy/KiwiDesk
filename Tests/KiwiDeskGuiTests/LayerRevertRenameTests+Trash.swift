import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A switch trashed ahead of its layer's delete here. The delete takes
/// it from this profile alone; the trash's answer still holds for the
/// others.
extension LayerRevertRenameTests {
    /// What the trash is on: a switch, or a sequence with one in it.
    enum Trashed: CaseIterable {
        case gesture, key, sequence
    }

    nonisolated static let answers: [RuleRemoval] = [
        .everywhere, .shared(joining: []), .from(["Work", "Home"]), .here,
    ]

    private var sequence: KeyBinding {
        KeyBinding.sequence(
            combo: "ctrl+alt+j",
            label: "Jump",
            steps: [
                KeyBinding(combo: "o", lua: KeyLayerEdits.switchLua("Other")),
                KeyBinding(combo: "l", lua: left),
            ]
        )
    }

    /// `makeModel` with a sequence and a gesture on `⌃⌥` beside the rest.
    private func makeTrashModel() throws -> SettingsModel {
        let model = try makeModel()
        var config = try #require(model.core.guiConfigStore.load())
        let at = try #require(
            config.layers.firstIndex { $0.name == "Coding" }
        )
        config.layers[at].bindings.append(sequence)
        config.gesture["Coding"][standard] = config.gesture["Coding"][hyper]
        try model.core.guiConfigStore.save(config)
        model.reload()
        return model
    }

    private var standard: GestureKey {
        GestureKey(.tap3, [.control, .option])
    }

    private func trash(
        _ what: Trashed,
        _ answer: RuleRemoval,
        in model: SettingsModel
    ) throws {
        guard what != .gesture else {
            try #require(model.config.gesture["Coding"][standard] != nil)
            model.config.gesture["Coding"][standard] = nil
            let row = LayerGestureKey("Coding", standard).spelling
            model.reachEdits.removal = [.gesture: [row: answer]]
            return
        }
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let index = try #require(
            model.config.layers[at].bindings.firstIndex {
                what == .sequence
                    ? $0.isSequence
                    : $0.lua == KeyLayerEdits.switchLua("Other")
            }
        )
        let row = model.config.layers[at].bindings.remove(at: index)
        model.reachEdits.removal = [.key: [row.id.uuidString: answer]]
    }

    /// What Home has once the draft is saved and read back.
    private func savedHome(_ model: SettingsModel) throws
        -> (rows: [String], gestures: [String: GestureAction])
    {
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        return try home(model)
    }

    private func home(_ model: SettingsModel) throws
        -> (rows: [String], gestures: [String: GestureAction])
    {
        let files = try #require(model.encodedReach)
        return (
            try state(model)[3], files.gestures.resolved(for: "Home")
        )
    }

    @Test(
        "a switch's trash reaches whom it named beside its layer's delete",
        arguments: Trashed.allCases,
        answers
    )
    func trashThenDelete(what: Trashed, answer: RuleRemoval) throws {
        let untouched = try home(makeTrashModel())
        let alone = try makeTrashModel()
        try trash(what, answer, in: alone)
        let want = try savedHome(alone)
        let model = try makeTrashModel()
        try trash(what, answer, in: model)
        model.deleteLayer("Other", .here)
        let saved = try savedHome(model)
        #expect(saved.rows == want.rows)
        #expect(saved.gestures == want.gestures)
        let isKept =
            saved.rows == untouched.rows
            && saved.gestures == untouched.gestures
        #expect(isKept == (answer == .here))
    }

    /// The draft's other names and base say nothing of who loses it.
    @Test(
        "a trashed switch is found under the draft's names and base",
        arguments: Trashed.allCases,
        [false, true]
    )
    func trashThenDeleteRenamed(what: Trashed, back: Bool) throws {
        func edited(trashes: Bool, deletes: Bool) throws
            -> (rows: [String], gestures: [String: GestureAction])
        {
            let model = try makeTrashModel()
            if trashes { try trash(what, .everywhere, in: model) }
            if deletes { model.deleteLayer("Other", .here) }
            model.renameLayer("Coding", to: "Code")
            model.setShortcutBase(.hyper)
            if back { model.setShortcutBase(.standard) }
            return try savedHome(model)
        }
        let saved = try edited(trashes: true, deletes: true)
        let want = try edited(trashes: true, deletes: false)
        let whole = try edited(trashes: false, deletes: false)
        #expect(saved.rows == want.rows)
        #expect(saved.gestures == want.gestures)
        #expect(want.rows != whole.rows || want.gestures != whole.gestures)
    }

    /// The row added again is the files' row, so nobody loses it.
    @Test(
        "a switch added again after its trash stays with the others",
        arguments: Trashed.allCases
    )
    func trashTakenBack(what: Trashed) throws {
        let model = try makeTrashModel()
        let whole = try home(model)
        let page = model.config
        try trash(what, .everywhere, in: model)
        let left = Set(model.config.layers.flatMap(\.bindings).map(\.id))
        model.config = page
        for at in model.config.layers.indices {
            for row in model.config.layers[at].bindings.indices
            where !left.contains(model.config.layers[at].bindings[row].id) {
                model.config.layers[at].bindings[row].id = UUID()
            }
        }
        model.deleteLayer("Other", .here)
        let saved = try savedHome(model)
        #expect(saved.rows == whole.rows)
        #expect(saved.gestures == whole.gestures)
    }

    /// The edit is for everyone, with the delete or without it.
    @Test(
        "a switch given another action reaches whom it would alone",
        arguments: [Trashed.gesture, .key]
    )
    func changeThenDelete(what: Trashed) throws {
        func edited(deletes: Bool) throws
            -> (rows: [String], gestures: [String: GestureAction])
        {
            let model = try makeTrashModel()
            let right = "KiwiDesk.focus(\"right\")"
            if what == .gesture {
                model.config.gesture["Coding"][standard] = .bound(
                    .run(LuaAction(lua: right, kind: .navigation))
                )
            } else {
                let at = try #require(
                    model.config.layers.firstIndex { $0.name == "Coding" }
                )
                let index = try #require(
                    model.config.layers[at].bindings.firstIndex {
                        $0.lua == KeyLayerEdits.switchLua("Other")
                    }
                )
                model.config.layers[at].bindings[index].lua = right
            }
            if deletes { model.deleteLayer("Other", .here) }
            return try savedHome(model)
        }
        let saved = try edited(deletes: true)
        let want = try edited(deletes: false)
        #expect(saved.rows == want.rows)
        #expect(saved.gestures == want.gestures)
    }

    /// The delete took the switches off the page, so what is left to
    /// trash after it runs something else.
    @Test(
        "a trash after the delete does what it does before it",
        arguments: [true, false]
    )
    func deleteThenTrash(deleteFirst: Bool) throws {
        let model = try makeTrashModel()
        if deleteFirst {
            model.deleteLayer("Other", .here)
            #expect(model.config.gesture["Coding"][hyper] == nil)
        }
        model.recordRemoval(
            .gesture,
            LayerGestureKey("Coding", held).spelling,
            .everywhere
        )
        model.config.gesture["Coding"][held] = nil
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let index = try #require(
            model.config.layers[at].bindings.firstIndex {
                $0.lua == space("1")
            }
        )
        model.recordKeyRemoval(
            model.config.layers[at].bindings[index],
            .everywhere
        )
        model.config.layers[at].bindings.remove(at: index)
        if !deleteFirst { model.deleteLayer("Other", .here) }
        let saved = try savedHome(model)
        #expect(
            saved.gestures[LayerGestureKey("Coding", held).spelling] == nil
        )
        #expect(
            saved.gestures[LayerGestureKey("Coding", hyper).spelling] != nil
        )
        let switchLua = KeyLayerEdits.switchLua("Other")
        #expect(saved.rows.contains { $0.contains(switchLua) })
        let files = try #require(model.encodedReach)
        let coding = files.storedKeyLayers(for: "Home")
            .first { $0.name == "Coding" }
        #expect(coding?.bindings.contains { $0.lua == space("1") } == false)
    }

    /// As the page records it, where a built-in row's × is a trash too.
    @Test(
        "a switch the page trashes for everyone leaves the others",
        arguments: Trashed.allCases
    )
    func trashedOnThePage(what: Trashed) throws {
        let model = try makeTrashModel()
        let before = try home(model)
        let page = model.config
        let row = LayerGestureKey("Coding", standard).spelling
        switch what {
        case .gesture:
            model.recordRemoval(.gesture, row, .everywhere)
            model.config.gesture["Coding"][standard] = nil
        case .key, .sequence:
            try trash(what, .everywhere, in: model)
            let left = Set(model.config.layers.flatMap(\.bindings).map(\.id))
            let gone = try #require(
                page.layers.flatMap(\.bindings).first {
                    !left.contains($0.id)
                }
            )
            model.reachEdits = RuleReachEdits()
            model.config.layers = page.layers
            model.recordKeyRemoval(gone, .everywhere)
            for at in model.config.layers.indices {
                model.config.layers[at].bindings.removeAll {
                    $0.id == gone.id
                }
            }
        }
        model.deleteLayer("Other", .here)
        let saved = try savedHome(model)
        let isGesture = what == .gesture
        #expect((saved.gestures[row] == nil) == isGesture)
        #expect(saved.rows.count == before.rows.count - (isGesture ? 0 : 1))
    }

    /// No profile has the switch any more, whichever answer took it, so
    /// its layer's way back returns nothing to the chord.
    @Test(
        "a gesture trashed for everyone frees its chord beside a delete",
        arguments: [RuleRemoval.everywhere, .shared(joining: [])]
    )
    func sharedTrashFreesTheChord(removal: RuleRemoval) throws {
        let model = try makeModel()
        let moving = try #require(model.config.gesture["Coding"][held])
        model.config.gesture["Coding"][hyper] = nil
        model.reachEdits.removal = [
            .gesture: [LayerGestureKey("Coding", hyper).spelling: removal]
        ]
        model.deleteLayer("Other", .here)
        model.setShortcutBase(.hyper)
        #expect(model.config.gesture["Coding"][hyper] == moving)
        #expect(model.config.gesture["Coding"][held] == nil)
    }
}
