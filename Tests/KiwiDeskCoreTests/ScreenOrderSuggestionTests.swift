import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The suggested arrangement of a profile at a screen count it does
/// not know (#3644 ▸ data-model rulings 1 and 2): a Space keeps a
/// connected screen, a missing screen's Spaces land on Screen 1, an
/// extra screen takes nothing, and a smaller setup is numbered with
/// its survivors first (`ScreenOrder.shrinking`). Pure.
@Suite("Unknown-setup suggestion (#3644)")
struct ScreenOrderSuggestionTests {
    private func display(
        _ id: UInt32,
        _ name: String,
        x: CGFloat
    ) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: x, y: 0, width: 1000, height: 800)
        )
    }

    private func key(_ raw: String) -> ScreenSlotKey {
        ScreenSlotKey(parsing: raw)!
    }

    private let a = SpaceID("A")
    private let b = SpaceID("B")
    private let c = SpaceID("C")
    private let d = SpaceID("D")

    @Test("a missing screen's Spaces land on Screen 1, the rest stay")
    func missingLandsOnOne() {
        let pins = ScreenPins([
            a: key("2/1"), b: key("2/2"), c: key("2/2"),
        ])
        let sets = [MonitorSet(monitors: ["LG", "MAC"])]
        // Only the laptop, which was Screen 2 at two screens.
        let view = ScreenOrder(["MAC"]).suggesting(
            pins,
            sets: sets,
            counts: [2]
        )
        #expect(view == [a: key("1/1"), b: key("1/1"), c: key("1/1")])
    }

    @Test("a survivor keeps its Spaces under its new number")
    func survivorKeepsItsSpaces() {
        let pins = ScreenPins([
            a: key("3/1"), b: key("3/2"), c: key("3/3"),
        ])
        let sets = [MonitorSet(monitors: ["L", "M", "R"])]
        // M left: R and L remain, numbered in the set's own order.
        let order = ScreenOrder(["L", "R"])
        let view = order.suggesting(pins, sets: sets, counts: [3])
        #expect(view == [a: key("2/1"), b: key("2/1"), c: key("2/2")])
    }

    @Test("an unpinned Space stays unpinned")
    func unpinnedStays() {
        let pins = ScreenPins([a: key("2/2")])
        let view = ScreenOrder(["MAC"]).suggesting(
            pins,
            sets: [MonitorSet(monitors: ["LG", "MAC"])],
            counts: [2]
        )
        #expect(view[b] == nil)
        #expect(view == [a: key("1/1")])
    }

    @Test("an extra screen takes nothing; the known keep their numbers")
    func extraScreenTakesNothing() {
        let pins = ScreenPins([a: key("1/1"), b: key("1/1")])
        let order = ScreenOrder(["MAC", "LG"])
        let view = order.suggesting(
            pins,
            sets: [MonitorSet(monitors: ["MAC"])],
            counts: [1]
        )
        #expect(view == [a: key("2/1"), b: key("2/1")])
    }

    @Test("with no screen shared, a number stays where it is held")
    func numberForNumberWithNoSurvivor() {
        let pins = ScreenPins([
            a: key("3/1"), b: key("3/2"), c: key("3/3"),
        ])
        let view = ScreenOrder(["X", "Y"]).suggesting(
            pins,
            sets: [MonitorSet(monitors: ["L", "M", "R"])],
            counts: [3]
        )
        #expect(view == [a: key("2/1"), b: key("2/2"), c: key("2/1")])
    }

    @Test("a dormant count with no set is read number for number")
    func dormantCountReadsByNumber() {
        let pins = ScreenPins([a: key("2/2"), b: key("3/3")])
        let view = ScreenOrder(["X"]).suggesting(
            pins,
            sets: [],
            counts: [2, 3]
        )
        // The nearer count, 2: its Screen 2 is not held at one.
        #expect(view == [a: key("1/1")])
    }

    @Test("the set sharing the most screens is the source")
    func mostSharedIsTheSource() {
        let pins = ScreenPins([a: key("2/2"), b: key("3/3")])
        // The most-shared set first, so "the last stored wins" fails.
        let sets = [
            MonitorSet(monitors: ["L", "M", "MAC"]),
            MonitorSet(monitors: ["X", "Y"]),
        ]
        let view = ScreenOrder(["MAC"]).suggesting(
            pins,
            sets: sets,
            counts: [2, 3]
        )
        #expect(view == [b: key("1/1")])
    }

    @Test("on a tie the nearer count is the source")
    func tieTakesTheNearerCount() {
        let pins = ScreenPins([a: key("2/2"), b: key("4/4")])
        let sets = [
            MonitorSet(monitors: ["P", "Q", "R", "MAC"]),
            MonitorSet(monitors: ["LG", "MAC"]),
        ]
        let view = ScreenOrder(["MAC"]).suggesting(
            pins,
            sets: sets,
            counts: [2, 4]
        )
        #expect(view == [a: key("1/1")])
    }

    @Test("a second twin takes the second connected twin")
    func secondTwinTakesTheSecond() {
        let pins = ScreenPins([a: key("3/2")])
        let view = ScreenOrder(["T", "T"]).suggesting(
            pins,
            sets: [MonitorSet(monitors: ["T", "T", "T"])],
            counts: [3]
        )
        #expect(view == [a: key("2/2")])
    }

    @Test("twins carry in stored order, each screen once")
    func twinsCarryOnce() {
        let pins = ScreenPins([a: key("3/1"), b: key("3/2"), d: key("3/3")])
        let sets = [MonitorSet(monitors: ["T", "T", "MAC"])]
        let view = ScreenOrder(["T", "MAC"]).suggesting(
            pins,
            sets: sets,
            counts: [3]
        )
        #expect(view == [a: key("2/1"), b: key("2/1"), d: key("2/2")])
    }

    @Test("a smaller setup is numbered survivors first, then the new")
    func shrinkingNumbersSurvivorsFirst() {
        let l = display(1, "L", x: 0)
        let r = display(3, "R", x: 2000)
        let newcomer = display(4, "N", x: -1000)
        let set = MonitorSet(monitors: [r.fingerprint, "M", l.fingerprint])
        let order = ScreenOrder.continuing(
            [set],
            displays: [l, r]
        )
        #expect(order?.fingerprints == [r.fingerprint, l.fingerprint])
        let mixed = ScreenOrder.continuing(
            [MonitorSet(monitors: [set.monitors[0], "A", "B"])],
            displays: [newcomer, r]
        )
        #expect(mixed?.fingerprints == [r.fingerprint, newcomer.fingerprint])
    }

    @Test("a set of the connected count outranks a larger one")
    func sameCountOutranksShrinking() {
        let l = display(1, "L", x: 0)
        let r = display(3, "R", x: 2000)
        let big = MonitorSet(monitors: [r.fingerprint, "M", l.fingerprint])
        let standIn = MonitorSet(monitors: ["P", "Q"])
        // The stand-in shares nothing, so today's left to right holds.
        #expect(
            ScreenOrder.continuing([big, standIn], displays: [l, r]) == nil
        )
        #expect(ScreenOrder.continuing([big], displays: [l, r]) != nil)
    }
}
