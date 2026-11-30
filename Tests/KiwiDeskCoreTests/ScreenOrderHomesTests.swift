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
}
