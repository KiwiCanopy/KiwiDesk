import Foundation
import Testing

@testable import KiwiDeskCore

/// ⌃⌥0 goes through the temporary Spaces (#4530): a fresh setup's
/// `0`, and an existing one's as generation 18 where it is free.
@Suite("Temporary Space key seed (#4530)")
struct TemporarySpaceSeedTests {
    private let row = DefaultKeybindings.temporarySpaceRow()

    private func offered(to existing: [KeyBinding]) -> [KeyBinding] {
        DefaultKeybindings.generationTopUp(
            existing: existing,
            above: 17,
            base: .standard
        )
    }

    @Test("The row is ⌃⌥0, and macOS reserves nothing on it")
    func rowShape() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(combo == KeyCombo.parse("ctrl+alt+0"))
        #expect(SystemShortcuts.map[combo] == nil)
        #expect(DefaultKeybindings.rows(ofGeneration: 18) == [row])
    }

    @Test("A fresh seed of ten Spaces gives it every base's 0")
    func seeded() {
        let spaces = (1...10).map { SpaceID($0) }
        for base in ShortcutBase.allCases {
            let rows = DefaultKeybindings.bindings(
                spaces: spaces,
                resizeStep: 50,
                base: base
            )
            #expect(rows.filter { $0.lua == row.lua } == [base.rebased(row)])
            #expect(!rows.contains { $0.lua.contains("(\"10\")") })
        }
    }

    @Test("An existing setup gets it where ⌃⌥0 is free")
    func offeredWhereFree() {
        #expect(offered(to: []).first == row)
    }

    @Test("A tenth Space keeps its 0 there")
    func tenthSpaceKeepsIts() {
        let old = DefaultKeybindings.tenthSpaceRows(
            (1...10).map { SpaceID($0) },
            base: .standard
        )
        #expect(
            old.map(\.combo) == [
                "control+option+0", "control+option+shift+0",
                "control+option+command+0",
            ]
        )
        #expect(old.first?.lua == "KiwiDesk.focus_space(\"10\")")
        #expect(!offered(to: old).contains(row))
    }
}
