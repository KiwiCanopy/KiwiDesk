import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Restore Defaults gives a tenth Space's key to the temporary Spaces
/// (#4530), and its dialog names that Space.
@Suite("Restore Defaults and a tenth Space (#4530)", .serialized)
@MainActor
struct RestoreTenthSpaceTests {
    private let step = DefaultKeybindings.temporarySpaceRow()

    /// `count` Spaces on `base` as an older KiwiDesk seeded them, with
    /// `extra` after them.
    private func model(
        _ count: Int,
        base: ShortcutBase = .standard,
        extra: [KeyBinding] = []
    ) -> SettingsModel {
        let model = makeTestModel()
        model.config.shortcutBase = base
        model.config.spaces = (1...count).map { SpaceID($0) }
        model.config.layers = [
            KeyLayer(name: KeyLayer.defaultName, bindings: [])
        ]
        model.resetShortcutsToDefaults(reach: .here)
        model.config.layers[0].bindings.removeAll { $0.lua == step.lua }
        model.config.layers[0].bindings +=
            DefaultKeybindings.tenthSpaceRows(
                model.config.spaces,
                base: base
            ) + extra
        return model
    }

    @Test(
        "Its key moves, and the line names it",
        arguments: ShortcutBase.allCases
    )
    func tenSpaces(base: ShortcutBase) {
        let model = model(10, base: base)
        let losing = model.spaceLosingItsKey
        let key = base.rebased(step).combo
        #expect(losing?.space == "10")
        #expect(losing?.combo == key)
        #expect(DefaultShortcutsRow.tenthSpaceLine(losing).contains("10"))
        model.resetShortcutsToDefaults(reach: .here)
        let rows = model.config.layers[0].bindings
        #expect(rows.filter { $0.combo == key }.map(\.lua) == [step.lua])
        #expect(model.spaceLosingItsKey == nil)
    }

    @Test("With no tenth Space, or another action on the key, it says nothing")
    func nothingLost() {
        let other = KeyBinding(
            combo: step.combo,
            lua: "KiwiDesk.toggle_floating()",
            kind: .navigation
        )
        let deleted = model(10)
        deleted.config.spaces.removeLast()
        for model in [model(9), model(9, extra: [other]), deleted] {
            #expect(model.spaceLosingItsKey == nil)
        }
        #expect(DefaultShortcutsRow.tenthSpaceLine(nil).isEmpty)
    }
}
