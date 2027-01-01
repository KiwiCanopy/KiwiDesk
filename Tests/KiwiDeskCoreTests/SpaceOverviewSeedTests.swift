import Foundation
import Testing

@testable import KiwiDeskCore

/// ⌃⌥⌘↑ opens the Space overview (#4528), seeded on
/// "Show Space overview" and reaching an existing install as
/// generation 19, only where it is unbound and the chord
/// free.
@Suite("Space overview seed (#4528)")
struct SpaceOverviewSeedTests {
    private let row = DefaultKeybindings.spaceOverviewRow()

    @Test("the row is ⌃⌥⌘↑ and opens the Space overview")
    func rowShape() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(combo == KeyCombo.parse("ctrl+alt+cmd+up"))
        #expect(row.lua == KiwiCore.spaceOverviewLua)
        #expect(row.lua == "space_overview.show()")
        #expect(row.label == "Show Space overview")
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

    @Test("generation 19 is the row alone")
    func generation() {
        #expect(DefaultKeybindings.rows(ofGeneration: 19) == [row])
        #expect(DefaultKeybindings.newestGeneration >= 19)
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [],
                above: 18,
                base: .standard
            ).first == row
        )
    }

    /// An update can skip a release (#4530's 18 comes before this).
    @Test("from generation 17 one update brings 18 and 19 alike")
    func skippedRelease() {
        let added = DefaultKeybindings.generationTopUp(
            existing: [],
            above: 17,
            base: .standard
        )
        #expect(
            added == DefaultKeybindings.rows(ofGeneration: 18) + [row]
        )
    }

    @Test("an overview bound elsewhere is not offered again")
    func boundElsewhere() {
        let mine = KeyBinding(
            combo: "control+option+p",
            lua: KiwiCore.spaceOverviewLua,
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 18,
                base: .standard
            ).isEmpty
        )
    }

    @Test("a taken ⌃⌥⌘↑ is not offered")
    func takenChord() {
        let mine = KeyBinding(
            combo: "control+option+command+up",
            lua: "KiwiDesk.toggle_floating()",
            kind: .navigation
        )
        #expect(
            DefaultKeybindings.generationTopUp(
                existing: [mine],
                above: 18,
                base: .standard
            ).isEmpty
        )
    }

    @Test("macOS reserves nothing on ⌃⌥⌘↑")
    func freeOfTheSystem() throws {
        let combo = try #require(KeyCombo.parse(row.combo))
        #expect(SystemShortcuts.map[combo] == nil)
    }

    @Test("the ⌃⌥ swipe up opens it, and down KiwiHub's Spaces side")
    func swipes() {
        for base in ShortcutBase.allCases {
            let keys: ScrollChord =
                base == .hyper ? [.hyper] : [.control, .option]
            let seed = GestureSeeds.seeds(on: base)[GestureKey(.swipe3, keys)]
            func lua(_ way: GestureDirection) -> String? {
                guard case .lua(let run) = seed?.step(toward: way)
                else { return nil }
                return run.lua
            }
            #expect(lua(.up) == KiwiCore.spaceOverviewLua)
            #expect(lua(.down) == KiwiHubSide.spaces.lua)
            #expect(seed?.step(toward: .left) == .family(.space))
        }
    }
}
