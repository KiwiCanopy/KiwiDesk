import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The #3805 crossing at an owed count (`PlanDebt.crossing`): a Space
/// the frozen plan put on another screen is pinned there, one it put
/// on main stays unpinned and follows main, a Main-list Space is
/// unpinned, and a pinned one keeps its pin. Pure.
@Suite("Plan crossing (#3805)")
struct PlanCrossingTests {
    private let main = Display(
        id: DisplayID(1),
        name: "MAC",
        frame: CGRect(x: 0, y: 0, width: 1000, height: 800)
    )
    private let side = Display(
        id: DisplayID(2),
        name: "LG",
        frame: CGRect(x: 1000, y: 0, width: 1000, height: 800)
    )

    private var order: ScreenOrder {
        ScreenOrder([main.fingerprint, side.fingerprint])
    }

    private func key(_ number: Int) -> ScreenSlotKey {
        ScreenSlotKey(count: 2, number: number)!
    }

    private func debt(
        owed: Set<Int> = [2],
        mains: Set<SpaceID> = []
    ) -> PlanDebt {
        PlanDebt(
            owed: owed,
            mains: mains,
            spaces: ["1", "2", "5", "6"]
        )
    }

    private func crossed(
        _ view: [SpaceID: ScreenSlotKey],
        _ debt: PlanDebt
    ) -> [SpaceID: ScreenSlotKey] {
        debt.crossing(
            view,
            in: order,
            displays: [main, side],
            mainID: main.id
        )
    }

    @Test("the plan's second screen pins; its main stays unpinned")
    func planIsPinned() {
        // Two screens: 1–4 on main, 5–8 on the second (the plan).
        let out = crossed([:], debt())
        #expect(out == ["5": key(2), "6": key(2)])
    }

    @Test("a pinned Space keeps its pin")
    func pinIsKept() {
        let out = crossed(["5": key(1)], debt())
        #expect(out == ["5": key(1), "6": key(2)])
    }

    @Test("a Main-list Space follows main, wherever the plan put it")
    func mainListFollowsMain() {
        let out = crossed([:], debt(mains: ["6", "5"]))
        #expect(out.isEmpty)
    }

    /// The old resolve ranked a pin above the Main role, so a Space
    /// carrying both kept its screen and keeps it across.
    @Test("a pinned Main-list Space keeps its pin")
    func mainListPinIsKept() {
        let out = crossed(["6": key(1)], debt(mains: ["6", "5"]))
        #expect(out == ["6": key(1)])
    }

    /// The resolve no longer reads the plan, which put 5 on `side`.
    @Test("an unpinned Space resolves to main, past the plan")
    func resolveFollowsMain() {
        let out = SpacePlacement.resolve(
            space: "5",
            pins: [:],
            displays: [main, side],
            mainID: main.id
        )
        #expect(out == .main(main))
    }

    @Test("a count not owed is read as stored")
    func unowedIsUntouched() {
        let view: [SpaceID: ScreenSlotKey] = ["1": key(2)]
        #expect(crossed(view, debt(owed: [3])) == view)
        #expect(crossed(view, .none) == view)
    }

    @Test("the plan follows which screen is main")
    func mainMoves() {
        let out = debt().crossing(
            [:],
            in: order,
            displays: [main, side],
            mainID: side.id
        )
        // With the second screen main, the plan's first block is on
        // it and 5–8 land on the other one: Screen 1.
        #expect(out == ["5": key(1), "6": key(1)])
    }

    /// The byte step that ends the crossing next release writes
    /// `positionalScreenIndex`; it must name the screen the plan did.
    @Test("the positional index is the plan, without geometry")
    func indexIsThePlan() {
        for count in 1...6 {
            let displays = (0..<count).map { index in
                Display(
                    id: DisplayID(UInt32(index + 1)),
                    name: "S\(index)",
                    frame: CGRect(
                        x: CGFloat(index) * 1000,
                        y: 0,
                        width: 1000,
                        height: 800
                    )
                )
            }
            let plan = SpacePlacement.numberedPlan(
                displays: displays,
                mainID: displays[0].id
            )
            for number in 1...16 {
                let space = SpaceID(number)
                let index = SpacePlacement.positionalScreenIndex(
                    space: space,
                    count: count
                )
                #expect(
                    index.map { displays[$0 - 1].id } == plan[space],
                    "space \(number) at \(count) screens"
                )
            }
        }
    }
}
