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
        last.record(
            from: [left: "1", right: "2"],
            to: [left: "1", right: "3"],
            focused: "1",
            lineup: "Project",
            remains: remains
        )
        return last
    }

    /// Records `now` over the switched record, with a focus and a
    /// lineup it must not take where the act is no switch.
    private func acted(
        to now: [PlacementID: SpaceID]
    ) -> LastSwitch {
        var last = switched()
        last.record(
            from: [left: "1", right: "3"],
            to: now,
            focused: "3",
            lineup: nil
        ) { _, _ in true }
        return last
    }

    @Test("a change records its area alone, and the focus before")
    func records() {
        let last = switched()
        #expect(last.before == [right: "2"])
        #expect(last.focusBefore == "1")
        #expect(last.lineupBefore == "Project")
    }

    @Test("an act that changes no area keeps the record")
    func keeps() {
        #expect(acted(to: [left: "1", right: "3"]) == switched())
    }

    @Test("a Space deleted or moved away was not switched from")
    func goneSpace() {
        #expect(switched(remains: { _, _ in false }) == LastSwitch())
    }

    @Test("an area that goes was not switched")
    func areaGoes() {
        #expect(acted(to: [left: "1"]) == switched())
    }

    @Test("a dropped Space leaves the record")
    func forgets() {
        var last = switched()
        last.forget("2")
        #expect(last.before.isEmpty)
        #expect(last.focusBefore == "1")
        last.forget("1")
        #expect(last.focusBefore == nil)
    }

    @Test("a renumbered Space keeps its place in the record")
    func rekeys() {
        var last = switched()
        for (old, new) in [("1", "7"), ("2", "8")] {
            last.rekey(SpaceID(old), to: SpaceID(new))
        }
        #expect(last.before == [right: "8"])
        #expect(last.focusBefore == "7")
    }
}
