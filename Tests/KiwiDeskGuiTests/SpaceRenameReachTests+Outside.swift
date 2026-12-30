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
}
