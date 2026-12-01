import Foundation
import Testing

@testable import KiwiDeskCore

/// Where each Space of a suggestion comes from (#3644 ▸ previews
/// item 1): the number its screen holds now where that screen is
/// connected, else its number at the source count. The New Screen
/// Setup window captions a Space shown off that number. Pure.
@Suite("Suggestion homes (#3644)")
struct ScreenOrderHomesTests {
    private func key(_ raw: String) -> ScreenSlotKey {
        ScreenSlotKey(parsing: raw)!
    }

    private let a = SpaceID("A")
    private let b = SpaceID("B")
    private let c = SpaceID("C")

    @Test("a gone screen's Spaces keep its number as their home")
    func goneScreenKeepsItsNumber() {
        let pins = ScreenPins([
            a: key("3/1"), b: key("3/2"), c: key("3/3"),
        ])
        let sets = [MonitorSet(monitors: ["L", "M", "R"])]
        // R left: L and M keep 1 and 2, R's Space came from 3.
        let order = ScreenOrder(["L", "M"])
        let homes = order.homes(pins, sets: sets, counts: [3])
        #expect(homes == [a: .screen(1), b: .screen(2), c: .gone(3)])
        // Its suggestion shows C on Screen 1: off its home.
        let view = order.suggesting(pins, sets: sets, counts: [3])
        #expect(view[c] == key("2/1"))
    }

    /// Gone M and surviving R were Screens 2 and 3; R is Screen 2
    /// now, so the same integer names two screens, in two cases.
    @Test("a survivor's Spaces take the number it holds now")
    func survivorTakesItsNewNumber() {
        let pins = ScreenPins([
            a: key("3/1"), b: key("3/2"), c: key("3/3"),
        ])
        let sets = [MonitorSet(monitors: ["L", "M", "R"])]
        // M left: R is Screen 2 now, so C is home there.
        let order = ScreenOrder(["L", "R"])
        let homes = order.homes(pins, sets: sets, counts: [3])
        #expect(homes == [a: .screen(1), b: .gone(2), c: .screen(2)])
    }

    @Test("with no screen shared, a number held here stays a screen")
    func noSurvivorKeepsNumbers() {
        let pins = ScreenPins([a: key("2/1"), b: key("2/2")])
        let homes = ScreenOrder(["X"]).homes(
            pins,
            sets: [MonitorSet(monitors: ["L", "M"])],
            counts: [2]
        )
        #expect(homes == [a: .screen(1), b: .gone(2)])
    }

    @Test("with no source, no Space has a home")
    func noSourceNoHomes() {
        let pins = ScreenPins([a: key("1/1")])
        let homes = ScreenOrder(["X"]).homes(pins, sets: [], counts: [])
        #expect(homes.isEmpty)
    }

    @Test("fewer screens names the gone numbers")
    func changeNamesGoneNumbers() {
        let sets = [MonitorSet(monitors: ["L", "M", "R"])]
        #expect(
            ScreenOrder(["L", "M"]).change(sets: sets, counts: [3])
                == ScreenOrder.Change(gone: [3])
        )
        #expect(
            ScreenOrder(["M"]).change(sets: sets, counts: [3])
                == ScreenOrder.Change(gone: [1, 3])
        )
        // No screen shared: the numbers past this order are gone.
        #expect(
            ScreenOrder(["X"]).change(sets: sets, counts: [3])
                == ScreenOrder.Change(gone: [2, 3])
        )
    }

    @Test("more screens names the new numbers")
    func changeNamesAddedNumbers() {
        let sets = [MonitorSet(monitors: ["L", "M"])]
        #expect(
            ScreenOrder(["L", "M", "R"]).change(sets: sets, counts: [2])
                == ScreenOrder.Change(added: [3])
        )
        // L survives as Screen 2; Screen 1 is the new one.
        #expect(
            ScreenOrder(["R", "L"]).change(
                sets: [MonitorSet(monitors: ["L"])],
                counts: [1]
            ) == ScreenOrder.Change(added: [1])
        )
        #expect(ScreenOrder(["X"]).change(sets: [], counts: []) == nil)
    }

    /// A laptop and a home monitor H, now at the office with A and
    /// B: H is gone and two screens are new, both at once.
    @Test("a swap beside a count change names both")
    func changeNamesASwapToo() {
        let sets = [MonitorSet(monitors: ["L", "H"])]
        #expect(
            ScreenOrder(["L", "A", "B"]).change(sets: sets, counts: [2])
                == ScreenOrder.Change(gone: [2], added: [2, 3])
        )
        #expect(
            ScreenOrder(["L", "X"]).change(
                sets: [MonitorSet(monitors: ["L", "M", "R"])],
                counts: [3]
            ) == ScreenOrder.Change(gone: [2, 3], added: [2])
        )
    }

    /// No screen reported yet: an empty order reads a suggestion's
    /// source without trapping on an empty range.
    @Test("an empty order suggests, homes and changes without a trap")
    func emptyOrderIsSafe() {
        let pins = ScreenPins([a: key("2/1")])
        let sets = [MonitorSet(monitors: ["L", "M"])]
        let order = ScreenOrder([])
        #expect(order.suggesting(pins, sets: sets, counts: [2]).isEmpty)
        #expect(order.homes(pins, sets: sets, counts: [2]) == [a: .gone(1)])
        #expect(
            order.change(sets: sets, counts: [2])
                == ScreenOrder.Change(gone: [1, 2])
        )
    }
}
