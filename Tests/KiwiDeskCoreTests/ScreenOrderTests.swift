import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The crossing between numbered and fingerprint pins (#3647): the
/// suggested numbering, the stored key's grammar and the two
/// projections.
@Suite("Screen order (#3647)")
struct ScreenOrderTests {
    private func display(
        _ id: UInt32,
        _ name: String,
        x: CGFloat,
        y: CGFloat = 0
    ) -> Display {
        Display(
            id: DisplayID(id),
            name: name,
            frame: CGRect(x: x, y: y, width: 100, height: 100)
        )
    }

    @Test("the suggestion runs left to right, ties top to bottom")
    func leftToRight() {
        let order = ScreenOrder.leftToRight([
            display(1, "Right", x: 200),
            display(2, "Low", x: 0, y: -100),
            display(3, "High", x: 0, y: 100),
        ])
        #expect(
            order.fingerprints
                == ["High:100x100", "Low:100x100", "Right:100x100"]
        )
    }

    @Test(
        "a stored key is C/N or C/N#area, nothing else",
        arguments: [
            "2", "2#1", "1/0", "1/01", "01/1", "1/2", "1/1#0", "1/1#",
            "1/#1", "/1", "a", "1/1#2#3", "1/-1", "1/1/1", "",
        ]
    )
    func refusesOtherKeys(raw: String) {
        #expect(ScreenSlotKey(parsing: raw) == nil)
    }

    @Test("a stored key round-trips its area")
    func parsesKeys() {
        #expect(
            ScreenSlotKey(parsing: "2/2")
                == ScreenSlotKey(count: 2, number: 2)
        )
        #expect(
            ScreenSlotKey(parsing: "3/3#4")
                == ScreenSlotKey(count: 3, number: 3, areaID: 4)
        )
        #expect(
            ScreenSlotKey(count: 3, number: 3, areaID: 4)?.description
                == "3/3#4"
        )
    }

    @Test("twins number by the lower, and both resolve")
    func twins() {
        let order = ScreenOrder(["A:1x1", "T:1x1", "T:1x1"])
        let key = ScreenAreaKey(fingerprint: "T:1x1")
        #expect(order.slot(of: key) == ScreenSlotKey(count: 3, number: 2))
        #expect(order.numbers(of: "T:1x1") == [2, 3])
        #expect(
            order.runtimeKey(of: ScreenSlotKey(count: 3, number: 3)!)?
                .description
                == "T:1x1"
        )
    }

    @Test("storing drops a screen outside the order, keeps a waiting number")
    func storing() {
        let order = ScreenOrder(["A:1x1"])
        let stored = order.storing(
            runtime: ["1": "A:1x1#2", "2": "Gone:1x1"],
            over: [
                "2": ScreenSlotKey(count: 1, number: 1)!,
                "3": ScreenSlotKey(count: 2, number: 2)!,
            ]
        )
        #expect(
            stored == [
                "1": ScreenSlotKey(count: 1, number: 1, areaID: 2)!,
                "3": ScreenSlotKey(count: 2, number: 2)!,
            ]
        )
        #expect(order.runtime(stored) == ["1": "A:1x1#2"])
    }

    /// A write at one count keeps every other count's pins (#3644),
    /// through the store's doors and the profile's.
    @Test("storing one count keeps the other counts' pins")
    func storingKeepsOtherCounts() throws {
        let one = try #require(ScreenSlotKey(count: 1, number: 1))
        let two = try #require(ScreenSlotKey(count: 2, number: 2))
        let first = try #require(ScreenSlotKey(count: 2, number: 1))
        let order = ScreenOrder(["A:1x1", "B:1x1"])
        let stored = ScreenPins(["1": one, "2": two])
        let written = order.storing(view: ["2": first], over: stored)
        #expect(written.view(count: 1) == ["1": one])
        #expect(written.view(count: 2) == ["2": first])
        var profile = Profile(
            name: "p",
            monitorSets: [MonitorSet(monitors: ["A:1x1", "B:1x1"])],
            spaceMonitorMap: stored,
            spaceModes: [:],
            settings: TilingSettings()
        )
        profile.takePins(["2": first], through: order)
        #expect(profile.spaceMonitorMap.view(count: 1) == ["1": one])
        profile.storePins(["2": "B:1x1"], through: order)
        #expect(profile.spaceMonitorMap.view(count: 1) == ["1": one])
        #expect(profile.spaceMonitorMap.view(count: 2) == ["2": two])
    }
}
