import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Why a KiwiShelf master selects nothing (#4152 ▸ lane 6), and the
/// sentences built on that one answer.
@MainActor
@Suite("Bar master split (#4152)")
struct BarMasterSplitTests {
    @Test("a master links to the card that sets what differs")
    func masterSplits() {
        let model = FollowStatusFixture.model()
        #expect(model.showMasterSplit == nil)
        #expect(model.edgeMasterSplit == nil)
        model.config.settings.kiwishelf.pocketVisibility = .auto
        #expect(model.showMasterSplit == .pocket)
        model.screenShowBinding(.spaceBar, on: "1/1").wrappedValue = .hidden
        #expect(model.showMasterSplit == .perScreen)
        model.barVisibilityMaster.wrappedValue = .always
        model.config.settings.spaceBarStyle.visibility = .hidden
        #expect(model.showMasterSplit == .bars)
        model.screenEdge(\.kiwishelf.pocketEdges, on: "1/1").wrappedValue =
            .left
        #expect(model.edgeMasterSplit == .perScreen)
        model.barEdgeMaster.wrappedValue = .top
        model.barEdge(\.kiwishelf.pocketEdges).wrappedValue = .left
        #expect(model.edgeMasterSplit == .bars)
    }

    /// Values stored for two screens, read on one: no card here can
    /// show them, so the note names no link (#3644).
    @Test("another setup's values are named as such")
    func otherSetupSplits() {
        let model = FollowStatusFixture.model()
        model.config.settings.spaceBarStyle.setVisibility(
            .hidden,
            on: "2/2"
        )
        model.config.settings.appBarStyle.edgeOverride["2/1"] = .left
        #expect(model.showMasterSplit == .otherSetup)
        #expect(model.edgeMasterSplit == .otherSetup)
    }

    /// Another setup's values, and the bars' own values differing: the
    /// page can set the second, so that is what the masters say.
    @Test("a difference this page shows comes first")
    func barsBeforeOtherSetup() {
        let model = FollowStatusFixture.model()
        model.config.settings.appBarStyle.edgeOverride["2/1"] = .left
        model.barEdge(\.spaceBarStyle).wrappedValue = .bottom
        #expect(model.edgeMasterSplit == .bars)
    }

    /// A master stays live over a difference (gui-census.md).
    @Test("neither master takes a census gate")
    func mastersTakeNoGate() {
        for key in [SettingKey.kiwishelf(.edge), .kiwishelf(.visibility)] {
            #expect(key.placement.gate == nil, "\(key.id)")
        }
    }

    @Test("a master's ? says what its split says")
    func helpFollowsTheSplit() {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        let card = KiwiShelfCard(model: model)
        model.config.settings.spaceBarStyle.setVisibility(
            .hidden,
            on: "2/2"
        )
        model.config.settings.appBarStyle.edgeOverride["2/1"] = .left
        #expect(card.edgeMasterHelp == BarsGateHelp.otherSetupDiffers)
        #expect(card.visibilityMasterHelp == BarsGateHelp.otherSetupDiffers)
        model.barEdge(\.spaceBarStyle).wrappedValue = .bottom
        #expect(card.edgeMasterHelp == BarsGateHelp.edgesDiffer)
        model.config.settings.kiwishelf.pocketVisibility = .auto
        #expect(card.visibilityMasterHelp == BarsGateHelp.visibilityDiffers)
        model.screenEdge(\.kiwishelf.pocketEdges, on: "1/1").wrappedValue =
            .left
        model.screenShowBinding(.spaceBar, on: "1/1").wrappedValue = .hidden
        #expect(card.edgeMasterHelp == BarsGateHelp.edgesDifferPerScreen)
        #expect(
            card.visibilityMasterHelp
                == BarsGateHelp.visibilityDiffersPerScreen
        )
    }

    /// The picker lists only this setup's screens, so a row never
    /// sends a reader there for another's (#3644).
    @Test("a row names another setup's values as such")
    func rowsNameTheOtherSetup() throws {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        func edge() -> String? {
            model.screenEdgesHelp(
                model.config.settings.kiwishelf.pocketEdges,
                differ: "differ"
            )
        }
        #expect(edge() == nil)
        #expect(model.screenShowsHelp(.appBar(.monocle)) == nil)
        model.config.settings.kiwishelf.pocketEdges.edgeOverride["2/1"] =
            .left
        let path = try #require(TilingSettings.appBarPath(for: .monocle))
        model.config.settings[keyPath: path].visibilityOverride["2/1"] =
            .hidden
        #expect(edge() == BarsGateHelp.otherSetupDiffers)
        #expect(
            model.screenShowsHelp(.appBar(.monocle))
                == BarsGateHelp.otherSetupDiffers
        )
        model.config.settings.kiwishelf.pocketEdges.edgeOverride["1/1"] =
            .left
        model.screenShowBinding(.appBar(.monocle), on: "1/1").wrappedValue =
            .hidden
        #expect(edge() == "differ")
        #expect(
            model.screenShowsHelp(.appBar(.monocle))
                == BarsGateHelp.screenShowsDiffer
        )
    }

    /// The Pocket's caption: its own edge while only another setup
    /// differs.
    @Test("the Pocket names the edge this setup draws")
    func pocketEdgeWords() {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        let card = PocketCard(model: model)
        model.config.settings.kiwishelf.pocketEdges.edgeOverride["2/1"] =
            .left
        #expect(card.edgeWords == "Top")
        model.config.settings.kiwishelf.pocketEdges.edgeOverride["1/1"] =
            .left
        #expect(card.edgeWords != "Top")
    }
}
