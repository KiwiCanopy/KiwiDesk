import Foundation
import Testing

@testable import KiwiDeskCore

/// ⌃⌥O opens the Spaces side (#3167, replacing #1229's ⌘⌘): a
/// plain chord seeded on the "Show Spaces in KiwiHub" row, reaching
/// an existing install as generation 13 and staying put on either
/// shortcut base.
@Suite("Spaces side seed (#1229)")
struct DesktopOverviewSeedTests {
    private let row = DefaultKeybindings.desktopOverviewRow()

    private func seeded(_ base: ShortcutBase) -> [KeyBinding] {
        DefaultKeybindings.bindings(
            spaces: [],
            resizeStep: 50,
            base: base
        )
    }

    @Test("the row is ⌃⌥O, no tap, and opens the Spaces side")
    func rowShape() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(combo == KeyCombo.parse("ctrl+alt+o"))
        #expect(!combo.isTap)
        #expect(row.lua == KiwiHubSide.spaces.lua)
        #expect(row.label == "Show Desktop overview")
        #expect(row.kind == .navigation)
    }

    @Test("each base seeds the row on its own modifiers")
    func seededOnEitherBase() {
        for base in ShortcutBase.allCases {
            #expect(
                seeded(base).filter { $0.lua == row.lua }
                    == [base.rebased(row)]
            )
        }
        #expect(ShortcutBase.standard.rebased(row) == row)
    }

    @Test("generation 13 is the row alone")
    func joinsTheGeneration() {
        #expect(DefaultKeybindings.rows(ofGeneration: 13) == [row])
        #expect(DefaultKeybindings.newestGeneration >= 13)
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [],
                above: 12,
                base: .hyper
            )
                == [ShortcutBase.hyper.rebased(row)]
                + DefaultKeybindings.rows(ofGeneration: 14)
                + DefaultKeybindings.rows(ofGeneration: 15)
                .map(ShortcutBase.hyper.rebased)
                + DefaultKeybindings.rows(ofGeneration: 16)
                .map(ShortcutBase.hyper.rebased)
                + DefaultKeybindings.rows(ofGeneration: 17)
                .map(ShortcutBase.hyper.rebased)
                + DefaultKeybindings.rows(ofGeneration: 18)
                .map(ShortcutBase.hyper.rebased)
                + DefaultKeybindings.rows(ofGeneration: 19)
                .map(ShortcutBase.hyper.rebased)
        )
    }

    /// A user who put the overview on a chord of their own keeps it.
    @Test("an overview bound elsewhere is not offered again")
    func boundOverviewIsSkipped() {
        let mine = KeyBinding(
            combo: "control+option+d",
            lua: KiwiHubSide.spaces.lua,
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 12,
                base: .standard
            )
                == DefaultKeybindings.rows(ofGeneration: 14)
                + DefaultKeybindings.rows(ofGeneration: 15)
                + DefaultKeybindings.rows(ofGeneration: 16)
                + DefaultKeybindings.rows(ofGeneration: 17)
                + DefaultKeybindings.rows(ofGeneration: 18)
                + DefaultKeybindings.rows(ofGeneration: 19)
        )
    }

    /// A ⌃⌥O the user already spent on something else stays theirs.
    @Test("a taken ⌃⌥O is not offered")
    func takenChordIsSkipped() {
        let mine = KeyBinding(
            combo: "control+option+o",
            lua: "KiwiDesk.toggle_floating()",
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 12,
                base: .standard
            )
                == DefaultKeybindings.rows(ofGeneration: 14)
                + DefaultKeybindings.rows(ofGeneration: 15)
                + DefaultKeybindings.rows(ofGeneration: 16)
                + DefaultKeybindings.rows(ofGeneration: 17)
                + DefaultKeybindings.rows(ofGeneration: 18)
                + DefaultKeybindings.rows(ofGeneration: 19)
        )
    }
}
