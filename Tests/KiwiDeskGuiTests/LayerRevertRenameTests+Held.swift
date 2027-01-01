import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The chords a base switch holds: what the profile left out, and what
/// the draft took off in this profile alone (#4579).
extension LayerRevertRenameTests {
    /// Home still has the switch. Work's shared focus stays beside it, so
    /// an edit of it, on either side of the switch, is one for everyone.
    @Test(
        "a layer deleted here in an earlier Save keeps its chords",
        arguments: After.allCases,
        [true, false]
    )
    func savedDeleteThenSwitch(after: After, switchFirst: Bool) throws {
        let kept = try makeModel()
        try after.prepare(kept)
        try after.apply(kept, switchFirst: switchFirst)
        let model = try makeModel()
        try after.prepare(model)
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        try after.apply(model, switchFirst: switchFirst)
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    @Test("a base switch there and back changes nothing a profile left out")
    func savedDeleteThereAndBack() throws {
        let model = try makeModel()
        // The user's own on `✦`, which the way back moves (#4594).
        model.config.gesture["Coding"][GestureKey(.tap5, [.hyper])] = nil
        model.deleteLayer("Other", .here)
        try #require(model.saveRuleReach() == .landed)
        model.reload()
        let page = model.config
        model.setShortcutBase(.hyper)
        let rows = SettingsDiffRowSource.rows(for: model)
        #expect(rows.map(\.key) == [.shortcuts(.shortcutBase)])
        model.setShortcutBase(.standard)
        #expect(self.rows(model.config.layers) == self.rows(page.layers))
        #expect(model.config.gesture == page.gesture)
    }

    /// A held chord decides nothing about an action's one key.
    @Test("a Space's new chord outlives a base switch beside its held digit")
    func heldDigitDropsNoRow() throws {
        let model = try makeModel()
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let index = try #require(
            model.config.layers[at].bindings.firstIndex {
                $0.lua == space("1")
            }
        )
        let digit = model.config.layers[at].bindings.remove(at: index)
        model.reachEdits.removal = [.key: [digit.id.uuidString: .here]]
        model.config.layers[at].bindings.append(row("p", space("1")))
        model.setShortcutBase(.hyper)
        #expect(
            model.config.layers[at].bindings.contains {
                $0.lua == space("1") && $0.combo.hasSuffix("+p")
            }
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

    /// Home has the switch on its old chord, so which came first, the
    /// move or the base, makes no difference to it.
    @Test(
        "a holder moved in this profile alone leaves its chord held",
        arguments: [true, false]
    )
    func holderMovedHere(switchFirst: Bool) throws {
        let kept = try makeModel()
        kept.setShortcutBase(.hyper)
        let model = try makeModel()
        if switchFirst { model.setShortcutBase(.hyper) }
        let at = try #require(
            model.config.layers.firstIndex { $0.name == "Coding" }
        )
        let id = model.config.layers[at].bindings[0].id
        model.config.layers[at].bindings[0].combo = "hyper+p"
        let to = GestureKey(.tap3)
        let entry = model.config.gesture["Coding"][hyper]
        model.config.gesture["Coding"][hyper] = nil
        model.config.gesture["Coding"][to] = entry
        func subject(_ key: GestureKey) -> ReachSubject {
            ReachSubject(
                family: .gesture,
                key: LayerGestureKey("Coding", key).spelling
            )
        }
        var edits = model.reachEdits
        edits.reach[.key, default: [:]][id.uuidString] = ReachPick(
            reach: .listed(["Work"])
        )
        edits.origins[subject(to)] = .some(subject(hyper))
        edits.reach[.gesture, default: [:]][subject(to).key] = ReachPick(
            reach: .listed(["Work"])
        )
        model.reachEdits = edits
        if !switchFirst { model.setShortcutBase(.hyper) }
        #expect(try state(model)[1] == state(kept)[1])
        #expect(try state(model)[3] == state(kept)[3])
        #expect(
            model.encodedReach?.gestures.resolved(for: "Home")
                == kept.encodedReach?.gestures.resolved(for: "Home")
        )
    }

    /// The page has no entry for it, which is no gesture left out.
    @Test("a shipped gesture kept here outlives the shared one's change")
    func shippedGestureStays() throws {
        let model = try makeModel()
        let core = model.core
        let tap4 = GestureKey(.tap4)
        let seed = try #require(GestureSeeds.seeds(on: .standard)[tap4])
        var config = try #require(core.guiConfigStore.load())
        config.gesture[KeyLayer.defaultName][tap4] = .bound(
            .run(LuaAction(lua: left, kind: .navigation))
        )
        try core.guiConfigStore.save(config)
        var work = try core.profiles.read(name: "Work")
        work.gesture = LayerGestures(
            defaultLayer: GestureMap([tap4: .bound(seed)])
        )
        try core.profiles.write(work)
        model.reload()
        func shown() -> GestureAction? {
            GestureSeeds.resolved(
                base: model.config.gesture[KeyLayer.defaultName],
                profile: nil,
                shortcutBase: model.config.shortcutBase,
                layer: KeyLayer.defaultName
            )[tap4]
        }
        try #require(model.config.gesture[KeyLayer.defaultName][tap4] == nil)
        try #require(shown() == seed)
        model.setShortcutBase(.hyper)
        #expect(shown() == seed)
        let saved = model.encodedReach?.gestures
        #expect(saved?.resolved(for: "Work")[tap4.spelling] == seed)
        #expect(saved?.resolved(for: "Home")[tap4.spelling] != seed)
    }

    /// One beside a shared gesture on its key, and one alone there.
    @Test("a profile's own gestures stay its own through a base switch")
    func ownGesturesStayOwn() throws {
        let model = try makeModel()
        let core = model.core
        let beside = GestureKey(.tap3, [.control, .option])
        let alone = GestureKey(.tap2, [.control, .option])
        func run(_ lua: String) -> KiwiDeskCore.GestureEntry {
            .bound(.run(LuaAction(lua: lua, kind: .navigation)))
        }
        var config = try #require(core.guiConfigStore.load())
        config.gesture["Coding"][beside] = run(left)
        try core.guiConfigStore.save(config)
        model.reload()
        let kept = makeTestModel(core: core)
        kept.reload()
        kept.setShortcutBase(.hyper)
        let home = kept.encodedReach?.gestures.resolved(for: "Home")
        var work = try core.profiles.read(name: "Work")
        work.gesture = LayerGestures([
            "Coding": GestureMap([
                beside: run(space("1")), alone: run(space("1")),
            ])
        ])
        try core.profiles.write(work)
        model.reload()
        model.setShortcutBase(.hyper)
        let saved = model.encodedReach?.gestures
        #expect(home != nil && saved?.resolved(for: "Home") == home)
        for input in [GestureInput.tap3, .tap2] {
            let row = LayerGestureKey("Coding", GestureKey(input, [.hyper]))
            #expect(
                saved?.resolved(for: "Work")[row.spelling]
                    == run(space("1")).action
            )
        }
    }
}
