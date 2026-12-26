import Foundation
import Testing

@testable import KiwiDeskCore

/// Which of KiwiHub's sides are on and in which order: the value and
/// its stored form (#4166). The verbs and the doors are
/// `KiwiHubSideDoorTests`'.
@Suite("KiwiHub's sides (#4166)")
struct KiwiHubSidesTests {
    private func sides(
        _ order: [String] = [],
        _ enabled: [String: Bool] = [:]
    ) -> KiwiHubSides {
        KiwiHubSides(order: order, enabled: enabled)
    }

    @Test("nothing stored shows every side as listed")
    func defaults() {
        #expect(
            KiwiHubSides().shown
                == KiwiHubSide.allCases.filter { $0 != .clipboard }
        )
        #expect(sides([]).ordered == KiwiHubSide.allCases)
    }

    @Test("a side the order leaves out follows, and is on")
    func partialOrder() {
        #expect(
            sides(["view"]).shown == [.view, .windows, .shortcuts, .desktops]
        )
    }

    @Test("a repeated name counts once and an unknown one is skipped")
    func oddNames() {
        #expect(
            sides(
                ["desktops", "later", "view", "desktops"],
                ["later": false, "windows": false]
            ).shown == [.desktops, .view, .shortcuts]
        )
    }

    @Test("a file that turns every side off shows the first one")
    func floor() {
        let off = Dictionary(
            uniqueKeysWithValues: KiwiHubSide.allCases.map {
                ($0.rawValue, false)
            }
        )
        var none = sides(["view"], off)
        #expect(none.shown == [.view])
        // The side shown stays once another joins it.
        let turned = none.set(.desktops, on: true)
        #expect(turned && none.shown == [.view, .desktops])
    }

    @Test("the last side cannot be turned off")
    func lastSide() {
        var value = KiwiHubSides()
        for side in [KiwiHubSide.windows, .shortcuts, .desktops] {
            let turned = value.set(side, on: false)
            #expect(turned)
        }
        #expect(value.isLast(.view) && !value.isLast(.windows))
        let turned = value.set(.view, on: false)
        #expect(!turned)
        #expect(value.shown == [.view])
    }

    @Test("back at the default nothing is stored")
    func sparse() {
        var value = KiwiHubSides()
        _ = value.set(.view, on: false)
        value.reorder([.desktops])
        #expect(value != KiwiHubSides())
        _ = value.set(.view, on: true)
        value.reorder([])
        #expect(value == KiwiHubSides())
    }

    @Test("a new order keeps the names of a later release")
    func reorderKeepsUnknown() {
        var value = sides(["later", "view"])
        value.reorder([.desktops, .view])
        #expect(
            value.order
                == [
                    "desktops", "view", "windows", "shortcuts", "clipboard",
                    "later",
                ]
        )
        value.reorder([])
        #expect(value.order == ["later"])
    }

    // MARK: - gui.json

    private func decoded(
        _ kiwihub: Any?
    ) throws -> KiwiHubSides {
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        var root = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
        root["kiwihub"] = kiwihub
        let back = try JSONDecoder().decode(
            GuiConfig.self,
            from: JSONSerialization.data(withJSONObject: root)
        )
        return try #require(back.appWide).kiwiHubSides
    }

    @Test("the stored keys round-trip, unknown names included")
    func roundTrip() throws {
        let value = sides(
            ["view", "later"],
            ["shortcuts": false, "later": false]
        )
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        config.appWide?.kiwiHubSides = value
        let data = try JSONEncoder().encode(config)
        let root = try #require(
            JSONSerialization.jsonObject(with: data) as? [String: Any]
        )
        let group = try #require(root["kiwihub"] as? [String: Any])
        #expect(group["side_order"] as? [String] == ["view", "later"])
        #expect(
            group["side"] as? [String: Bool]
                == ["shortcuts": false, "later": false]
        )
        #expect(try decoded(group) == value)
    }

    @Test("the default writes neither key")
    func absentByDefault() throws {
        var config = GuiConfig()
        config.appWide = AppWideSettings()
        let root = try #require(
            JSONSerialization.jsonObject(
                with: JSONEncoder().encode(config)
            ) as? [String: Any]
        )
        let group = root["kiwihub"] as? [String: Any]
        #expect(group?["side_order"] == nil && group?["side"] == nil)
        #expect(try decoded(nil) == KiwiHubSides())
    }

    @Test("a value of the wrong type fails the file")
    func strict() throws {
        #expect(throws: DecodingError.self) {
            try decoded(["side": ["view": "no"]])
        }
        #expect(throws: DecodingError.self) {
            try decoded(["side_order": "view"])
        }
    }
}
