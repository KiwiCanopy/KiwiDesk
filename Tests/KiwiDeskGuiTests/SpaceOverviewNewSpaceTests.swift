import AppKit
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// ⌘N in the Space overview (#4528).
@Suite("New Space in the Space overview (#4528)")
@MainActor
struct SpaceOverviewNewSpaceTests {
    private func rig() -> SpaceOverviewRig {
        let rig = SpaceOverviewRig([
            [
                .init(id: "1", windows: [1], isShown: true),
                .init(id: "2", windows: [2]),
            ],
            [.init(id: "3", windows: [3], isShown: true)],
        ])
        rig.open()
        rig.rest()
        return rig
    }

    @Test("it stands below the selected Space and takes the selection")
    func below() {
        let rig = rig()
        #expect(rig.space == "1")
        rig.model.press(.newSpace)
        let column = rig.model.columns[0]
        #expect(column.spaces.map(\.id) == ["1", "T1", "2"])
        #expect(rig.space == "T1")
        #expect(column.spaces[1].grow.x == 0)
        rig.rest()
        #expect(abs(column.spaces[1].grow.x - 1) < 0.01)
        #expect(column.middle == 1)
        #expect(rig.picks.isEmpty)
        #expect(rig.closes == 0)
    }

    @Test("a held key, a search or a refusal makes none")
    func none() {
        let rig = rig()
        rig.model.press(.newSpace, repeated: true)
        #expect(rig.deadKeys == 0)
        rig.model.search("Window")
        rig.model.press(.newSpace)
        #expect(rig.deadKeys == 1)
        rig.model.search("")
        rig.makesSpaces = false
        rig.model.press(.newSpace)
        #expect(rig.deadKeys == 2)
        #expect(rig.model.columns[0].spaces.map(\.id) == ["1", "2"])
    }

    @Test("the line marks it temporary only where it would be")
    func marked() {
        let rig = rig()
        let mark = ShelfChipView.Part.symbol("hourglass")
        #expect(!SpaceOverviewLine.parts(rig.model).contains(mark))
        rig.newSpaceSymbol = "hourglass"
        #expect(SpaceOverviewLine.parts(rig.model).contains(mark))
    }

    @Test("N is the layout's own")
    func key() {
        func key(
            _ code: UInt16,
            _ character: String,
            _ flags: NSEvent.ModifierFlags = .command
        ) -> SpaceOverviewKey? {
            .of(
                keyCode: code,
                character: character,
                fresh: flags,
                searching: false
            )
        }
        #expect(key(45, "n") == .newSpace)
        // Dvorak: N is on the L key, and the N key types B.
        #expect(key(37, "n") == .newSpace)
        #expect(key(45, "b") == nil)
        // A Cyrillic layout types no Latin letter.
        #expect(key(45, "\u{0442}") == .newSpace)
        #expect(key(45, "n", []) == nil)
        #expect(key(45, "n", [.command, .shift]) == nil)
    }
}
