import Testing

@testable import KiwiDeskCore

/// `LastSwitch` (#3821 ruling 24): which change counts as a switch,
/// and how the record follows a renumbered Space.
@Suite("Last switch record (#3821)")
struct LastSwitchTests {
    private let left = PlacementID(display: DisplayID(1), area: 1)
    private let right = PlacementID(display: DisplayID(1), area: 2)

    private func switched(
        remains: (SpaceID, PlacementID) -> Bool = { _, _ in true }
    ) -> LastSwitch {
        var last = LastSwitch()
        last.note(shown: [left: "1", right: "2"], focused: "1", lineup: nil) {
            _,
            _ in
            true
        }
        last.note(
            shown: [left: "1", right: "3"],
            focused: "3",
            lineup: "Project",
            remains: remains
        )
        return last
    }

    @Test("the first reading is no switch")
    func firstReading() {
        var last = LastSwitch()
        last.note(shown: [left: "1"], focused: "1", lineup: nil) { _, _ in
            true
        }
        #expect(last.before.isEmpty && last.focusBefore == nil)
    }

    @Test("a change records its area alone, and the focus before")
    func records() {
        let last = switched()
        #expect(last.before == [right: "2"])
        #expect(last.focusBefore == "1")
        #expect(last.lineupBefore == "Project")
    }

    @Test("a re-read and a focus move keep the record")
    func keeps() {
        var last = switched()
        last.note(shown: [left: "1", right: "3"], focused: "1", lineup: nil) {
            _,
            _ in
            true
        }
        #expect(last.before == [right: "2"])
        #expect(last.focusBefore == "1")
    }

    @Test("a Space deleted or moved away was not switched from")
    func goneSpace() {
        #expect(switched(remains: { _, _ in false }).before.isEmpty)
    }

    @Test("an area that comes or goes with its screen changes nothing")
    func areaComesAndGoes() {
        var last = switched()
        last.note(shown: [left: "1"], focused: "1", lineup: nil) { _, _ in
            true
        }
        last.note(shown: [left: "1", right: "4"], focused: "1", lineup: nil) {
            _,
            _ in
            true
        }
        #expect(last.before == [right: "2"])
    }

    /// The right screen goes while its Space has the focus: the
    /// Space lands on the left one, and goes home with its screen.
    @Test("a Space placed anew by a screen change is no switch")
    func survivorChanges() {
        var last = switched()
        last.note(shown: [left: "3"], focused: "3", lineup: nil) { _, _ in
            true
        }
        last.note(
            shown: [left: "1", right: "3"],
            focused: "3",
            lineup: nil
        ) { _, _ in true }
        #expect(last.before == [right: "2"])
        #expect(last.focusBefore == "1")
    }

    @Test("a focus that jumps as its Space is dropped is no switch")
    func droppedFocus() {
        var last = switched()
        last.forget("3")
        last.note(
            shown: [left: "4", right: "2"],
            focused: "4",
            lineup: nil
        ) { _, _ in true }
        #expect(last.before == [right: "2"])
    }

    @Test("a dropped Space leaves the record")
    func forgets() {
        var last = switched()
        last.forget("2")
        #expect(last.before.isEmpty)
        last.forget("1")
        #expect(last.focusBefore == nil)
    }

    @Test("a renumbered Space keeps its place in the record")
    func rekeys() {
        var last = switched()
        for (old, new) in [("1", "7"), ("2", "8"), ("3", "9")] {
            last.rekey(SpaceID(old), to: SpaceID(new))
        }
        #expect(last.before == [right: "8"])
        #expect(last.focusBefore == "7")
        #expect(last.shown == [left: "7", right: "9"])
        #expect(last.focused == "9")
    }
}
