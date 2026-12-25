import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// The Screen or area pick after a write drops the last value that
/// listed it (#4152 ▸ lane 6).
@MainActor
@Suite("Kept bars scope (#4152)")
struct BarsScopeKeptTests {
    /// Picking an area only its own value lists, then pressing ↺: the
    /// row under the focus must not turn into every screen's.
    @Test("a pick outlives the ↺ that unlists it")
    func resetKeepsThePick() throws {
        let model = FollowStatusFixture.model(scope: nil)
        model.config.settings.spaceBarStyle.edgeOverride["1/1#7"] = .left
        model.nav.barsScope = "1/1#7"
        #expect(model.activeBarsScope == "1/1#7")
        try #require(
            model.followStatus(.spaceBarEdge, row: "").reset
        ).action()
        #expect(model.config.settings.screenKeys.isEmpty)
        #expect(model.activeBarsScope == "1/1#7")
        model.nav.barsScope = nil
        #expect(!model.screenScopes.contains { $0.id == "1/1#7" })
        model.nav.barsScope = "1/1#7"
        #expect(model.activeBarsScope == nil)
    }

    /// Inherit, and a pick of the bar's own value, drop an entry as
    /// the ↺ does.
    @Test("a pick outlives every write that unlists it")
    func writesKeepThePick() throws {
        let path = try #require(TilingSettings.appBarPath(for: .monocle))
        let writes: [(SettingsModel) -> Void] = [
            {
                $0.config.settings[keyPath: path]
                    .visibilityOverride["1/1"] = .hidden
                $0.nav.barsScope = "1/1"
                $0.screenShowBinding(.appBar(.monocle), on: "1/1")
                    .wrappedValue = nil
            },
            {
                $0.config.settings.spaceBarStyle
                    .visibilityOverride["1/1"] = .hidden
                $0.nav.barsScope = "1/1"
                $0.screenShowBinding(.spaceBar, on: "1/1").wrappedValue =
                    .always
            },
            {
                $0.config.settings.appBarStyle.edgeOverride["1/1"] = .left
                $0.nav.barsScope = "1/1"
                $0.screenEdge(\.appBarStyle, on: "1/1").wrappedValue = .top
            },
        ]
        for (index, write) in writes.enumerated() {
            let model = FollowStatusFixture.model(scope: nil)
            model.config.settings.displayAreas = [:]
            write(model)
            #expect(model.config.settings.screenKeys.isEmpty, "\(index)")
            #expect(model.activeBarsScope == "1/1", "\(index)")
        }
    }

    /// Another screen count: the kept pick names no screen of it.
    @Test("a kept pick ends with its screen count")
    func keptPickEndsWithItsCount() throws {
        let model = FollowStatusFixture.model(scope: nil)
        model.config.settings.spaceBarStyle.edgeOverride["1/1#7"] = .left
        model.nav.barsScope = "1/1#7"
        try #require(
            model.followStatus(.spaceBarEdge, row: "").reset
        ).action()
        #expect(model.activeBarsScope == "1/1#7")
        model.nav.barsScope = "2/1#7"
        model.nav.barsScopeKept = true
        #expect(model.activeBarsScope == nil)
    }

    /// A new draft may be a profile without that area.
    @Test("a kept pick ends with its draft")
    func keptPickEndsWithItsDraft() {
        let model = makeTestModel()
        model.nav.barsScope = "1/1#7"
        model.nav.barsScopeKept = true
        model.reload()
        #expect(!model.nav.barsScopeKept)
    }

    /// One unsplit screen lists nothing to pick but its own value.
    @Test("one screen's pin is offered, and stays through its ↺")
    func oneScreenPin() throws {
        let model = FollowStatusFixture.model(scope: nil)
        model.config.settings.displayAreas = [:]
        #expect(!model.offersScreenScopes)
        model.config.settings.spaceBarStyle.edgeOverride["1/1"] = .top
        #expect(model.offersScreenScopes)
        model.nav.barsScope = "1/1"
        try #require(
            model.followStatus(.spaceBarEdge, row: "").reset
        ).action()
        #expect(model.activeBarsScope == "1/1")
        model.nav.barsScope = nil
        #expect(!model.offersScreenScopes)
    }
}
