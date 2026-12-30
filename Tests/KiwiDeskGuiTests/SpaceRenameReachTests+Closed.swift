import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A temporary Space closed while a rename onto its name is unsaved
/// takes its own shortcuts and gestures alone (#4486).
extension SpaceRenameReachTests {
    private static let move = "ctrl+alt+shift+6"
    private static let sixClick = GestureKey(.rightClick, [.option])

    private static func moving(_ space: String) -> String {
        "KiwiDesk.move_to_space(\"\(space)\")"
    }

    /// The files have the fixture's shortcut and gesture for 5, and 6's
    /// own; the page renamed 6 to 5.
    private func closedModel() throws -> SettingsModel {
        let row = KeyBinding(combo: Self.move, lua: Self.moving("6"))
        let model = try makeModel(work: ["1", "6"], beside: [row]) {
            $0.gesture[KeyLayer.defaultName][Self.sixClick] = .bound(
                .run(LuaAction(lua: Self.moving("6"), kind: .custom))
            )
        }
        #expect(model.renameSpace(from: "6", to: "5"))
        return model
    }

    private func gestures(_ config: GuiConfig) -> [String] {
        config.gesture[KeyLayer.defaultName].entries.values
            .flatMap { entry -> [String] in
                guard case .bound(let action) = entry else { return [] }
                return action.luaBodies
            }
    }

    @Test("a closed Space leaves the one renamed onto its name")
    func closedUnderARename() throws {
        let model = try closedModel()
        model.adoptShortcutDrop(["5"])
        #expect(
            model.config.layers[0].bindings.map(\.lua) == [Self.moving("5")]
        )
        #expect(gestures(model.config) == [Self.moving("5")])
        #expect(
            model.cleanConfig.layers[0].bindings.map(\.lua)
                == [Self.moving("6")]
        )
        #expect(gestures(model.cleanConfig) == [Self.moving("6")])
    }

    @Test("a closed Space takes what the page has under its new name")
    func closedAfterItsRename() throws {
        let model = try makeModel()
        #expect(model.renameSpace(from: "5", to: "Five"))
        model.adoptShortcutDrop(["5"])
        #expect(model.config.layers[0].bindings.isEmpty)
        #expect(gestures(model.config).isEmpty)
    }

    @Test("a gesture bound anew on a closed Space's key is the new one's")
    func boundAfterAClose() throws {
        let model = try closedModel()
        model.adoptShortcutDrop(["5"])
        model.config.gesture[KeyLayer.defaultName][Self.click] = .bound(
            .run(LuaAction(lua: Self.focus("5"), kind: .custom))
        )
        let back = model.draftLog.renames.unrenaming(model.config)
        #expect(Set(gestures(back)) == [Self.focus("6"), Self.moving("6")])
        model.adoptShortcutDrop(["5"])
        #expect(
            Set(gestures(model.config)) == [Self.focus("5"), Self.moving("5")]
        )
    }

    @Test("the key a closed Space's own hid comes back")
    func closedKeeper() throws {
        let six = KeyBinding(
            combo: "ctrl+alt+6",
            lua: Self.focus("6"),
            kind: .navigation
        )
        let model = try makeModel(work: ["1", "6"], beside: [six])
        #expect(model.renameSpace(from: "6", to: "5"))
        try #require(
            model.config.layers[0].bindings.map(\.combo) == [Self.chord]
        )
        model.adoptShortcutDrop(["5"])
        let rows = model.config.layers[0].bindings
        #expect(rows.map(\.combo) == ["ctrl+alt+6"])
        #expect(rows.map(\.lua) == [Self.focus("5")])
    }

    @Test("a sequence loses the closed Space's end key alone")
    func closedInASequence() throws {
        let sequence = KeyBinding.sequence(
            combo: "alt+s",
            label: "S",
            steps: [
                KeyBinding(combo: "h", lua: Self.moving("5")),
                KeyBinding(combo: "k", lua: Self.moving("6")),
            ]
        )
        let model = try makeModel(work: ["1", "6"], beside: [sequence])
        #expect(model.renameSpace(from: "6", to: "5"))
        model.adoptShortcutDrop(["5"])
        let row = try #require(
            model.config.layers.flatMap(\.sequences).first
        )
        #expect(row.steps?.map(\.combo) == ["k"])
        #expect(row.steps?.map(\.lua) == [Self.moving("5")])
    }
}
