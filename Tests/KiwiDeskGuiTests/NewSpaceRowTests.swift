import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The row making a new Space (#4530): always drawn after the Space
/// steps, whatever the screens show.
@MainActor
@Suite("New Space shortcut row (#4530)", .serialized)
struct NewSpaceRowTests {
    private let lua = "KiwiDesk.new_space()"

    @Test("drawn after the Space steps, and offered to a sequence")
    func drawn() throws {
        let rows = ShortcutsFamilyRows.ofDraft(
            LineupFixture.model(split: false),
            layer: KeyLayer.defaultName
        )
        let drawn = rows.renderedRows(for: .shortcuts(.newSpace))
        #expect(drawn.map(\.lua) == [lua])
        #expect(drawn.map(\.unavailable) == [nil])
        #expect(
            SequenceActionCatalog(expander: rows).command(running: lua) != nil
        )
        let order = ShortcutsRowOrder.focusAtRest
        let at = try #require(order.firstIndex(of: .shortcuts(.newSpace)))
        #expect(order[at - 1] == .shortcuts(.spaceStep))
        #expect(order[at + 1] == .shortcuts(.temporarySpace))
        #expect(order[at + 2] == .shortcuts(.lineupStep))
    }

    @Test("an imported call files as the row")
    func importClassifies() {
        var config = GuiConfig()
        config.layers = [
            KeyLayer(
                name: KeyLayer.defaultName,
                bindings: [KeyBinding(combo: "n", lua: lua, kind: .custom)]
            )
        ]
        KeybindingImportClassifier.classify(&config)
        #expect(config.layers[0].bindings.map(\.kind) == [.navigation])
    }
}
