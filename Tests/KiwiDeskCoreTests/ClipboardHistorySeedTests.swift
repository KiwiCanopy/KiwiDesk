import Foundation
import Testing

@testable import KiwiDeskCore

/// ⌃⌥B opens the clipboard history (#4167), seeded on
/// "Show clipboard history" and reaching an existing install as
/// generation 17, only where it is unbound and the chord
/// free.
@Suite("Clipboard history seed (#4167)")
struct ClipboardHistorySeedTests {
    private let row = DefaultKeybindings.clipboardHistoryRow()

    @Test("the row is ⌃⌥B and opens the clipboard history")
    func rowShape() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(combo == KeyCombo.parse("ctrl+alt+b"))
        #expect(row.lua == KiwiHubSide.clipboard.lua)
        #expect(row.lua == "kiwihub.show(\"clipboard\")")
        #expect(row.label == "Show clipboard history")
        #expect(row.kind == .navigation)
    }

    @Test("a fresh seed carries the row on each base")
    func seeded() {
        for base in ShortcutBase.allCases {
            let rows = DefaultKeybindings.bindings(
                spaces: [],
                resizeStep: 50,
                base: base
            )
            #expect(rows.filter { $0.lua == row.lua } == [base.rebased(row)])
        }
    }

    @Test("generation 17 is the row alone")
    func generation() {
        #expect(DefaultKeybindings.rows(ofGeneration: 17) == [row])
        #expect(DefaultKeybindings.newestGeneration >= 17)
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [],
                above: 16,
                base: .standard
            ).first == row
        )
    }

    @Test("a history bound elsewhere is not offered again")
    func boundElsewhere() {
        let mine = KeyBinding(
            combo: "control+option+p",
            lua: KiwiHubSide.clipboard.lua,
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 16,
                base: .standard
            ) == DefaultKeybindings.rows(ofGeneration: 18)
                + DefaultKeybindings.rows(ofGeneration: 19)
        )
    }

    @Test("a taken ⌃⌥B is not offered")
    func takenChord() {
        let mine = KeyBinding(
            combo: "control+option+b",
            lua: "KiwiDesk.toggle_floating()",
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 16,
                base: .standard
            ) == DefaultKeybindings.rows(ofGeneration: 18)
                + DefaultKeybindings.rows(ofGeneration: 19)
        )
    }

    @Test("macOS reserves nothing on ⌃⌥B")
    func freeOfTheSystem() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(SystemShortcuts.map[combo] == nil)
    }
}
