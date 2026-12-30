import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A change kept from outside while a rename is unsaved lands on the
/// renamed Space or lineup (#4477).
extension SpaceRenameReachTests {
    static let other = "com.example.other"

    /// The key moves to ⌃⌥8, and a rule and a titled rule arrive.
    private func keep(_ model: SettingsModel) throws {
        var files = try #require(model.core.guiConfigStore.load())
        files.layers[0].bindings[0].combo = "ctrl+alt+8"
        files.appRules[Self.other] = "5"
        files.titledAppRules["\(Self.other):Work"] = "5"
        try model.core.guiConfigStore.save(files)
        model.adoptRuleKeep()
    }

    @Test("a kept key and rules land on the renamed Space, saved")
    func outsideFollowsTheRename() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        try keep(model)
        let page = model.config
        #expect(page.layers[0].bindings.map(\.combo) == ["ctrl+alt+8"])
        #expect(page.layers[0].bindings.map(\.lua) == [Self.focus("Five")])
        #expect(page.appRules == [Self.app: "Five", Self.other: "Five"])
        #expect(
            page.titledAppRules
                == [Self.titled: "Five", "\(Self.other):Work": "Five"]
        )
        let clean = model.cleanConfig
        #expect(clean.layers[0].bindings.map(\.lua) == [Self.focus("5")])
        #expect(clean.appRules[Self.other] == "5")
        #expect(
            clean.layers[0].bindings.map(\.id)
                == page.layers[0].bindings.map(\.id)
        )
        let rows = SettingsDiffRowSource.rows(for: model)
        #expect(rows.map(\.key) == [.spaces(.spacesName)])
        model.updateActiveProfile()
        let work = try #require(model.layeredReach)
        #expect(
            work.keyLayers.rows(for: "Work").map(\.binding.lua)
                == [Self.focus("Five")]
        )
        #expect(work.appRules.resolved(Self.other, for: "Work") == "Five")
        #expect(work.appRules.resolved(Self.other, for: "Home") == "5")
    }

    @Test("a swap keeps every key on its own Space")
    func outsideUnderASwap() throws {
        let one = KeyBinding(
            combo: "ctrl+alt+1",
            lua: Self.focus("1"),
            kind: .navigation,
            label: ""
        )
        let model = try makeModel(beside: [one])
        model.renameSpace(from: "5", to: "spare")
        model.renameSpace(from: "1", to: "5")
        model.renameSpace(from: "spare", to: "1")
        try keep(model)
        let keys = model.config.layers[0].bindings.map {
            "\($0.combo) \($0.lua)"
        }
        #expect(
            Set(keys) == [
                "ctrl+alt+8 \(Self.focus("1"))",
                "ctrl+alt+1 \(Self.focus("5"))",
            ]
        )
        #expect(keys.count == 2)
        #expect(model.config.appRules[Self.other] == "1")
    }

    @Test("a kept key lands on the renamed lineup")
    func outsideUnderALineupRename() throws {
        let model = try makeModel(shown: LineupLuaArg.focus("Focus"))
        #expect(model.renameLineup(from: "Focus", to: "Deep"))
        try keep(model)
        let rows = model.config.layers[0].bindings
        #expect(rows.map(\.combo) == ["ctrl+alt+8"])
        #expect(rows.map(\.lua) == [LineupLuaArg.focus("Deep")])
        #expect(rows.map(\.label) == [LineupLuaArg.label("Deep")])
    }

    @Test("a kept rule beside landed ones goes by the names since")
    func outsideAfterALanding() throws {
        let model = try makeModel(editing: "Home")
        #expect(model.renameSpace(from: "5", to: "Five"))
        #expect(model.saveRuleReach() == .landed)
        model.adoptRuleHalf()
        #expect(model.renameSpace(from: "Five", to: "Six"))
        var files = try #require(model.core.guiConfigStore.load())
        files.appRules[Self.other] = "Five"
        try model.core.guiConfigStore.save(files)
        model.adoptRuleKeep()
        #expect(model.config.appRules[Self.other] == "Six")
        #expect(model.config.appRules[Self.app] == "Six")
    }

    @Test("a topped-up key lands on the renamed Space")
    func topUpFollowsTheRename() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let lua = "KiwiDesk.move_to_space(\"5\")"
        let row = KeyBinding(combo: "ctrl+alt+shift+5", lua: lua)
        var files = try #require(model.core.guiConfigStore.load())
        files.layers[0].bindings.append(row)
        try model.core.guiConfigStore.save(files)
        model.adoptShortcutAdd([row])
        #expect(
            model.config.layers[0].bindings.last?.lua
                == "KiwiDesk.move_to_space(\"Five\")"
        )
        #expect(model.cleanConfig.layers[0].bindings.last?.lua == lua)
    }

    private func outside(
        _ model: SettingsModel,
        _ edit: (inout GuiConfig) -> Void
    ) throws {
        var files = try #require(model.core.guiConfigStore.load())
        edit(&files)
        try model.core.guiConfigStore.save(files)
        model.adoptRuleKeep()
    }

    /// "5" is the renamed Space's here and the deleted one's in the files.
    @Test("a kept rule under a reused name is told apart both ways")
    func outsideUnderAReusedName() throws {
        let model = try makeModel(work: ["1", "5", "6"], home: ["1", "6"])
        model.config.removeSpace("5")
        #expect(model.renameSpace(from: "6", to: "5"))
        try outside(model) {
            $0.appRules[Self.app] = "6"
            $0.appRules[Self.other] = "5"
        }
        #expect(model.config.appRules == [Self.app: "5", Self.other: "5"])
        #expect(
            model.encodedReach?.appRules.resolved(Self.app, for: "Home")
                == "6"
        )
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.appRules == [Self.app: "6", Self.other: "5"])
    }

    /// Space 6 has the files' "5" for its name, whose Space is gone.
    @Test("a kept rule of a renamed, deleted Space stays off the new one")
    func outsideNamesADeletedSpace() throws {
        let model = try makeModel(work: ["1", "5", "6"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "6", to: "5"))
        try outside(model) { $0.appRules[Self.other] = "5" }
        #expect(model.config.appRules[Self.other] == "Five")
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.appRules[Self.other] == "5")
    }

    @Test(
        "an outside move or removal reaches a key the rename dropped",
        arguments: ["ctrl+alt+g", nil]
    )
    func outsideOnADroppedKey(chord: String?) throws {
        let (model, _) = try droppedModel()
        try outside(model) { files in
            let at = files.layers[0].bindings.firstIndex {
                $0.combo == Self.chordF
            }
            guard let at else { return }
            if let chord {
                files.layers[0].bindings[at].combo = chord
            } else {
                files.layers[0].bindings.remove(at: at)
            }
        }
        #expect(
            model.config.layers[0].bindings.map(\.combo) == [Self.chord]
        )
        let back = model.draftLog.renames.unrenaming(model.config)
        let keys = back.layers[0].bindings.map { "\($0.combo) \($0.lua)" }
        let moved = chord.map { ["\($0) \(Self.focus("Five"))"] } ?? []
        #expect(keys == ["\(Self.chord) \(Self.focus("5"))"] + moved)
    }

    @Test("a key only a removed one kept off the page comes back")
    func outsideRemovesTheKeeper() throws {
        let (model, gone) = try droppedModel()
        try outside(model) { files in
            files.layers[0].bindings.removeAll { $0.combo == Self.chord }
        }
        let rows = model.config.layers[0].bindings
        #expect(rows.map(\.id) == [gone.id])
        #expect(rows.map(\.combo) == [Self.chordF])
        #expect(rows.map(\.lua) == [Self.focus("Five")])
        #expect(!model.draftLog.renames.hasDropped)
        #expect(onF(model, "Work") == [Self.focus("Five")])
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.layers[0].bindings.map(\.lua) == [Self.focus("Five")])
    }

    @Test("a key added since the rename keeps the hidden one waiting")
    func outsideLeavesAnotherKeeper() throws {
        let (model, gone) = try droppedModel()
        model.config.layers[0].bindings.append(
            KeyBinding(
                combo: "ctrl+alt+7",
                lua: Self.focus("Five"),
                kind: .custom
            )
        )
        try outside(model) { files in
            files.layers[0].bindings.removeAll { $0.combo == Self.chord }
        }
        #expect(
            model.config.layers[0].bindings.map(\.combo) == ["ctrl+alt+7"]
        )
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.layers[0].bindings.contains { $0.id == gone.id })
    }

    /// The reload emptied the draft's own rename log.
    @Test("a kept rule after a refused Save still finds the new name")
    func outsideAfterARefusal() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        let half = model.heldRuleHalf
        model.reload()
        model.restoreRuleHalf(half)
        try keep(model)
        #expect(model.config.appRules[Self.other] == "Five")
        #expect(
            model.config.layers[0].bindings.map(\.lua)
                == [Self.focus("Five")]
        )
    }

    @Test("a sequence's end keys take the new name")
    func outsideSequence() throws {
        func sequence(_ step: String) -> KeyBinding {
            .sequence(
                combo: "alt+s",
                label: "S",
                steps: [KeyBinding(combo: step, lua: Self.focus("5"))]
            )
        }
        let model = try makeModel(beside: [sequence("h")])
        #expect(model.renameSpace(from: "5", to: "Five"))
        try outside(model) { $0.layers[0].bindings[1] = sequence("k") }
        let row = try #require(
            model.config.layers.flatMap(\.sequences).first
        )
        #expect(row.steps?.map(\.combo) == ["k"])
        #expect(row.steps?.map(\.lua) == [Self.focus("Five")])
    }

    private static let wheel = GestureKey(.wheel, [.control, .option])

    /// `keep_settings` stores gestures too (#4461). One changes, and a
    /// split arrives with a Space on each arm.
    @Test("kept gestures land on the renamed Space, saved")
    func outsideGesturesFollowTheRename() throws {
        func move(_ space: String) -> String {
            "KiwiDesk.move_to_space(\"\(space)\")"
        }
        func split(_ space: String) -> KiwiDeskCore.GestureEntry {
            .bound(
                .split([
                    .up: LuaAction(lua: Self.focus(space), kind: .custom),
                    .down: LuaAction(lua: move(space), kind: .custom),
                ])
            )
        }
        func run(_ space: String) -> KiwiDeskCore.GestureEntry {
            .bound(.run(LuaAction(lua: move(space), kind: .custom)))
        }
        let main = KeyLayer.defaultName
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        try outside(model) {
            $0.gesture[main][Self.click] = run("5")
            $0.gesture[main][Self.wheel] = split("5")
        }
        let page = model.config.gesture[main]
        #expect(page[Self.click] == run("Five"))
        #expect(page[Self.wheel] == split("Five"))
        let clean = model.cleanConfig.gesture[main]
        #expect(clean[Self.click] == run("5"))
        #expect(clean[Self.wheel] == split("5"))
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.gesture[main][Self.wheel] == split("5"))
        model.updateActiveProfile()
        let work = try #require(model.layeredReach).gestures
        let key = model.gestureReachKey(Self.click)
        #expect(work.resolved(key, for: "Work") == run("Five").action)
        #expect(work.resolved(key, for: "Home") == run("5").action)
    }

    /// A swap: the kept gesture's "5" is the page's "1".
    @Test("a kept gesture under a swap is told apart both ways")
    func outsideGestureUnderASwap() throws {
        let main = KeyLayer.defaultName
        func run(_ space: String) -> KiwiDeskCore.GestureEntry {
            .bound(.run(LuaAction(lua: Self.focus(space), kind: .custom)))
        }
        let model = try makeModel()
        model.renameSpace(from: "5", to: "spare")
        model.renameSpace(from: "1", to: "5")
        model.renameSpace(from: "spare", to: "1")
        try outside(model) { $0.gesture[main][Self.wheel] = run("1") }
        #expect(model.config.gesture[main][Self.wheel] == run("5"))
        #expect(model.config.gesture[main][Self.click] == run("1"))
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.gesture[main][Self.wheel] == run("1"))
        #expect(back.gesture[main][Self.click] == run("5"))
    }

    /// The page's names no longer lead back to the files' "5" here.
    @Test("a kept gesture of a renamed, deleted Space reads back")
    func outsideGestureNamesADeletedSpace() throws {
        let main = KeyLayer.defaultName
        func run(_ space: String) -> KiwiDeskCore.GestureEntry {
            .bound(.run(LuaAction(lua: Self.focus(space), kind: .custom)))
        }
        let model = try makeModel(work: ["1", "5", "6"])
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.config.removeSpace("Five")
        #expect(model.renameSpace(from: "6", to: "5"))
        try outside(model) { $0.gesture[main][Self.wheel] = run("5") }
        #expect(model.config.gesture[main][Self.wheel] == run("Five"))
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(back.gesture[main][Self.wheel] == run("5"))
    }
}
