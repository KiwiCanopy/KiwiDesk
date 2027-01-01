import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// "Shortcuts use" beside a layer's delete: Coding's switch to Other
/// holds the `✦` chord and gesture that its focus row would take.
extension LayerRevertRenameTests {
    /// Home has the switch, so its row and its gesture stay (#4579).
    @Test(
        "a delete here and a base switch leave another profile its rows",
        arguments: [false, true]
    )
    func deleteHereAndSwitchStaysHere(deletedFirst: Bool) throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        if deletedFirst { model.deleteLayer("Other", .here) }
        model.setShortcutBase(.hyper)
        if !deletedFirst { model.deleteLayer("Other", .here) }
        let (now, want) = try (state(model), state(kept))
        #expect(now[1] == want[1], "the shared rows")
        #expect(now[3] == want[3], "Home's rows")
        #expect(now[2] == now[0], "Work saves its page")
        let files = try #require(model.encodedReach)
        let other = try #require(kept.encodedReach)
        #expect(
            files.gestures.resolved(for: "Home")
                == other.gestures.resolved(for: "Home")
        )
        let page = RuleReachTable<GestureAction>.gestureSeedsUnder(
            model.config.gesture,
            shortcutBase: model.config.shortcutBase
        )
        #expect(files.gestures.resolved(for: "Work") == page)
    }

    /// Before the draft, so the page never had the switch.
    @Test("the same where the profile left the layer out long ago")
    func savedDeleteThenSwitch() throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        model.setShortcutBase(.hyper)
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    @Test(
        "the base's ↺ gives untouched gestures back as saved",
        arguments: [RuleRemoval.here, .everywhere],
        [false, true]
    )
    func baseRevertKeepsGestures(
        removal: RuleRemoval,
        deletedFirst: Bool
    ) throws {
        let kept = try makeModel()
        kept.deleteLayer("Other", removal)
        let model = try makeModel()
        if deletedFirst { model.deleteLayer("Other", removal) }
        model.setShortcutBase(.hyper)
        if !deletedFirst { model.deleteLayer("Other", removal) }
        model.takeTheirs(.shortcuts(.shortcutBase))
        #expect(model.config.gesture == kept.config.gesture)
    }

    @Test(
        "a delete after the base switch reads as the delete alone",
        arguments: [RuleRemoval.here, .everywhere]
    )
    func deleteAfterTheBase(removal: RuleRemoval) throws {
        let model = try makeModel()
        model.setShortcutBase(.hyper)
        model.deleteLayer("Other", removal)
        #expect(model.savedGestures() == model.config.gesture)
        let was = try state(model)
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let row = try #require(
            model.config.layers[at].bindings.firstIndex { $0.lua == left }
        )
        model.config.layers[at].bindings[row].combo = "ctrl+alt+p"
        model.revertBinding(layer: "Coding", lua: left)
        #expect(try state(model) == was)
    }

    /// Home's row stays shared, so its way back is the shared one (#4579).
    @Test("a base switch there and back leaves another profile its rows")
    func thereAndBackKeepsHome() throws {
        let model = try makeModel()
        model.setLayerProfile("Other", "Home", false)
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let was = try state(model)
        let home = try #require(model.encodedReach).gestures
            .resolved(for: "Home")
        for base in [ShortcutBase.hyper, .standard] {
            model.setShortcutBase(base)
            try #require(model.saveRuleReach() == .landed)
            model.reload()
        }
        #expect(try state(model)[3] == was[3])
        #expect(model.encodedReach?.gestures.resolved(for: "Home") == home)
    }

    /// The chords of the deleted layer's switches are held, so the base
    /// moves nothing onto them that the way back would have to undo.
    @Test(
        "a layer's ↺ after a base switch is the base switch alone",
        arguments: After.allCases,
        [RuleRemoval.here, .everywhere]
    )
    func revertAfterTheBase(after: After, removal: RuleRemoval) throws {
        let kept = try makeModel()
        try after.prepare(kept)
        try after.apply(kept)
        let model = try makeModel()
        try after.prepare(model)
        model.deleteLayer("Other", removal)
        try after.apply(model)
        model.revertLayer(stored: "Other", page: nil)
        try expectSame(model, kept)
    }

    /// What the user does with a row and a gesture the base left beside a
    /// held chord is as if the switch were there.
    enum After: CaseIterable {
        case base, renamed, thereAndBack, moved, trashed, edited, sequence
        case lens

        /// The switch on `⌃⌥` and the focus on `✦`, or a sequence that
        /// holds the switch.
        @MainActor func prepare(_ model: SettingsModel) throws {
            guard self == .thereAndBack || self == .sequence else { return }
            let coding = try #require(
                model.config.layers.firstIndex { $0.name == "Coding" }
            )
            if self == .thereAndBack {
                model.config.layers[coding].bindings[0].combo = "ctrl+alt+o"
                model.config.layers[coding].bindings[1].combo = "hyper+o"
                let std = GestureKey(.tap4, [.control, .option])
                let hyper = GestureKey(.tap4, [.hyper])
                let map = model.config.gesture["Coding"]
                model.config.gesture["Coding"][std] = map[hyper]
                model.config.gesture["Coding"][hyper] = map[std]
            } else {
                model.config.layers[coding].bindings[0] =
                    KeyBinding.sequence(
                        combo: "hyper+o",
                        label: "Go",
                        steps: [
                            KeyBinding(
                                combo: "o",
                                lua: KeyLayerEdits.switchLua("Other")
                            )
                        ]
                    )
            }
            try #require(model.saveRuleReach() == .landed)
            model.reload()
        }

        @MainActor func apply(_ model: SettingsModel) throws {
            model.setShortcutBase(.hyper)
            let at = GestureKey(.tap4, [.control, .option])
            let left = "KiwiDesk.focus(\"left\")"
            switch self {
            case .base, .sequence: break
            case .lens: model.deleteLens("Writing")
            case .thereAndBack: model.setShortcutBase(.standard)
            case .renamed: model.renameLayer("Coding", to: "Code")
            case .moved, .edited, .trashed:
                let coding = try #require(
                    model.config.layers.firstIndex { $0.name == "Coding" }
                )
                let row = try #require(
                    model.config.layers[coding].bindings.firstIndex {
                        $0.lua == left
                    }
                )
                let entry = try #require(model.config.gesture["Coding"][at])
                if self == .moved {
                    model.config.layers[coding].bindings[row].combo =
                        "hyper+p"
                    model.config.gesture["Coding"][at] = nil
                    model.config.gesture["Coding"][GestureKey(.tap3)] = entry
                } else if self == .edited {
                    model.config.layers[coding].bindings[row].lua = "mine()"
                    model.config.gesture["Coding"][at] =
                        .bound(.run(LuaAction(lua: "mine()")))
                } else {
                    let id = model.config.layers[coding].bindings[row].id
                    model.config.layers[coding].bindings.remove(at: row)
                    model.config.gesture["Coding"][at] = nil
                    model.reachEdits.removal = [
                        .key: [id.uuidString: .here],
                        .gesture: [
                            LayerGestureKey("Coding", at).spelling: .here
                        ],
                    ]
                }
            }
        }
    }

    /// The same without the way back: Home keeps what it had.
    @Test(
        "an edit after a delete and a base switch leaves the switch alone",
        arguments: After.allCases
    )
    func editsAfterTheBaseStayApart(after: After) throws {
        let kept = try makeModel()
        try after.prepare(kept)
        try after.apply(kept)
        let model = try makeModel()
        try after.prepare(model)
        model.deleteLayer("Other", .here)
        try after.apply(model)
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    /// Home has the switch after a trash here as after a delete.
    @Test("a switch trashed here keeps its chord in another profile")
    func trashHereThenSwitch() throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let row = model.config.layers[at].bindings.remove(at: 0)
        try #require(row.lua == KeyLayerEdits.switchLua("Other"))
        model.config.gesture["Coding"][hyper] = nil
        model.reachEdits.removal = [
            .key: [row.id.uuidString: .here],
            .gesture: [LayerGestureKey("Coding", hyper).spelling: .here],
        ]
        model.setShortcutBase(.hyper)
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    /// Neither row was the user's choice, and neither is from before.
    @Test("what a held chord keeps on ⌃⌥ names the deleted layer's row")
    func leftRowsNameTheHolder() throws {
        let model = try makeModel()
        model.deleteLayer("Other", .here)
        model.setShortcutBase(.hyper)
        let row = try #require(
            model.rowsLeftOnStandard.first {
                $0.row.lua == left && !$0.row.isSequence
            }
        )
        guard case .taken(_, let holder) = row.reason else {
            Issue.record("\(row.reason)")
            return
        }
        #expect(holder.lua == KeyLayerEdits.switchLua("Other"))
        let gesture = try #require(
            model.gestureRowsLeftOnStandard.first { $0.key == held }
        )
        guard case .taken(let target, let action) = gesture.reason else {
            Issue.record("\(gesture.reason)")
            return
        }
        #expect(target == hyper)
        #expect(action.layerSwitches == ["Other"])
    }

    /// The user took no chord, so the add keeps nothing off it (#4582).
    @Test(
        "a layer added back after a base switch is the base switch alone",
        arguments: After.allCases
    )
    func addAfterTheBase(after: After) throws {
        let kept = try makeModel()
        try after.prepare(kept)
        try after.apply(kept)
        let model = try makeModel()
        try after.prepare(model)
        model.deleteLayer("Other", .here)
        try after.apply(model)
        #expect(model.addLayer("Other"))
        try expectSame(model, kept)
    }

    func expectSame(_ model: SettingsModel, _ kept: SettingsModel) throws {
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
}
