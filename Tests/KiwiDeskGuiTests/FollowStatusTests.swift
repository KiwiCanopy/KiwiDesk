import CoreGraphics
import Foundation
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A draft for one wide screen split side by side, its left area
/// picked in Each bar and Pocket.
@MainActor
enum FollowStatusFixture {
    static let wide = Display(
        id: DisplayID(900_713),
        name: "Wide",
        frame: CGRect(x: 0, y: 0, width: 3440, height: 1440)
    )

    static func model(scope: String? = "1/1") -> SettingsModel {
        let model = makeTestModel()
        let core = model.core
        for display in core.state.workspaces.allDisplays {
            core.state.workspaces.removeDisplay(display.id)
        }
        core.state.workspaces.upsertDisplay(wide)
        model.profiles.summaries = [
            ProfileSummary(
                name: "Desk",
                profileID: .legacy(name: "Desk"),
                counts: [1],
                sets: [[wide.fingerprint]],
                defaultCounts: [],
                matchesLive: false,
                matchesConnectedCount: false,
                spaceCount: 0,
                shortcutOverrideCount: 0,
                isBuiltIn: false
            )
        ]
        model.target = .storedProfile("Desk")
        model.config.settings.setEveryBarVisibility(.always)
        model.barEdgeMaster.wrappedValue = .top
        model.config.settings.displayAreas = [
            "1/1": ScreenShares(areas: [
                ScreenArea(id: 0, x: 0, y: 0, w: 500, h: 1000, name: nil),
                ScreenArea(id: 1, x: 500, y: 0, w: 500, h: 1000, name: nil),
            ])
        ]
        model.nav.barsScope = scope
        return model
    }
}

/// What a row in Each bar and Pocket follows (#4152 ▸ lane 6): one
/// predicate, a stored entry, behind its words, its ↺ and what the ↺
/// drops, for every value a screen can hold.
@MainActor
@Suite("Follow status (#4152)")
struct FollowStatusTests {
    /// Gives `value` an entry of its own on `key`, not the bar's.
    private func give(
        _ value: ScopedBarValue,
        to key: String,
        in model: SettingsModel
    ) {
        switch value {
        case .spaceBarShow:
            model.screenShowBinding(.spaceBar, on: key).wrappedValue = .hidden
        case .appBarShow(let mode):
            model.screenShowBinding(.appBar(mode), on: key).wrappedValue =
                .hidden
        case .spaceBarEdge:
            model.screenEdge(\.spaceBarStyle, on: key).wrappedValue = .left
        case .appBarEdge:
            model.screenEdge(\.appBarStyle, on: key).wrappedValue = .left
        case .pocketEdge:
            model.screenEdge(\.kiwishelf.pocketEdges, on: key)
                .wrappedValue = .left
        }
    }

    @Test("each value owns, and clears, its own entry alone")
    func eachValueOnItsOwn() {
        #expect(ScopedBarValue.all.count == Set(ScopedBarValue.all).count)
        for value in ScopedBarValue.all {
            let model = FollowStatusFixture.model()
            #expect(
                ScopedBarValue.all.allSatisfy {
                    !model.hasOwn($0, on: "1/1")
                }
            )
            give(value, to: "1/1", in: model)
            #expect(
                ScopedBarValue.all.filter { model.hasOwn($0, on: "1/1") }
                    == [value],
                "\(value)"
            )
            #expect(
                ScopedBarValue.all.allSatisfy {
                    !model.hasOwn($0, on: "1/1#1")
                }
            )
        }
    }

    /// Each clear drops the entry `screenKeys` reads, and the list has
    /// one value per `[screen]` key of the census. A map Core learns
    /// with no census key passes here; the census suites hold that.
    @Test("the values are the census's per-screen keys")
    func valuesMatchTheCensus() {
        for value in ScopedBarValue.all {
            let model = FollowStatusFixture.model()
            give(value, to: "1/1", in: model)
            #expect(model.config.settings.screenKeys == ["1/1"], "\(value)")
            model.clearOwn(value, on: "1/1")
            #expect(model.config.settings.screenKeys.isEmpty, "\(value)")
        }
        #expect(
            Set(
                BarsRowOrder.eachBar.filter {
                    guard case .kiwishelf(let k) = $0 else { return false }
                    return k.rawValue.hasSuffix("[screen]")
                }
            ).count == ScopedBarValue.all.count
        )
    }

    /// A look leaves such pins (`setEdgeKeepingScreens`): "own" is
    /// the entry, so an equal one still says so and can be dropped.
    @Test("a pin equal to All screens' value is still its own")
    func equalPins() throws {
        LocalizationManager.shared.select("en")
        for value in ScopedBarValue.all {
            let model = FollowStatusFixture.model()
            switch value {
            case .spaceBarShow:
                model.config.settings.spaceBarStyle
                    .visibilityOverride["1/1"] = .always
            case .appBarShow(let mode):
                let path = try #require(TilingSettings.appBarPath(for: mode))
                model.config.settings[keyPath: path]
                    .visibilityOverride["1/1"] = .always
            case .spaceBarEdge:
                model.config.settings.spaceBarStyle.edgeOverride["1/1"] = .top
            case .appBarEdge:
                model.config.settings.appBarStyle.edgeOverride["1/1"] = .top
            case .pocketEdge:
                model.config.settings.kiwishelf.pocketEdges
                    .edgeOverride["1/1"] = .top
            }
            #expect(model.hasOwn(value, on: "1/1"), "\(value)")
            let status = model.followStatus(value, row: "")
            if case .appBarShow = value {
                #expect(status.words.isEmpty)
                #expect(status.reset == nil)
                continue
            }
            #expect(status.words == "Own value", "\(value)")
            try #require(status.reset).action()
            #expect(!model.hasOwn(value, on: "1/1"), "\(value)")
        }
    }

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

    @Test("a row follows All screens until it holds its own value")
    func wordsFollowTheEntry() throws {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        let follows = model.followStatus(.pocketEdge, row: "Pocket, Position")
        #expect(follows.words == "Follows \u{201C}All screens\u{201D}")
        #expect(follows.reset == nil)
        give(.pocketEdge, to: "1/1", in: model)
        let own = model.followStatus(.pocketEdge, row: "Pocket, Position")
        #expect(own.words == "Own value")
        let reset = try #require(own.reset)
        #expect(
            reset.spoken
                == "Pocket, Position: follow \u{201C}All screens\u{201D} again"
        )
        reset.action()
        #expect(!model.hasOwn(.pocketEdge, on: "1/1"))
    }

    @Test("a layout's Show says what Inherit comes to, and takes no ↺")
    func inheritSaysItsValue() {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        model.barShowBinding(.appBar(.monocle)).wrappedValue = .auto
        let inherits = model.followStatus(.appBarShow(.monocle), row: "")
        #expect(inherits.words == "\u{201C}All screens\u{201D}: Auto")
        #expect(inherits.reset == nil)
        give(.appBarShow(.monocle), to: "1/1", in: model)
        let own = model.followStatus(.appBarShow(.monocle), row: "")
        #expect(own.words.isEmpty)
        #expect(own.reset == nil)
    }

    @Test("nothing follows under All screens, or a pick that has gone")
    func noStatusUnderAllScreens() {
        for scope in [nil, "1/1#7"] {
            let model = FollowStatusFixture.model(scope: scope)
            #expect(model.activeBarsScope == nil)
            #expect(model.followStatus(.spaceBarShow, row: "").words.isEmpty)
        }
        #expect(FollowStatusFixture.model().activeBarsScope == "1/1")
    }

    @Test("the unsaved changes say what a screen went back to")
    func diffNamesTheFollow() throws {
        LocalizationManager.shared.select("en")
        let model = FollowStatusFixture.model()
        let old = model.config
        give(.pocketEdge, to: "1/1", in: model)
        give(.spaceBarShow, to: "1/1", in: model)
        let edge = try #require(
            SettingsValueReadout.kiwishelfRows(
                .pocketScreenEdge,
                old: old,
                new: model.config
            ).first
        )
        #expect(edge.oldValue == "Follows \u{201C}All screens\u{201D}")
        #expect(edge.newValue == "Left")
        let show = try #require(
            SettingsValueReadout.kiwishelfRows(
                .spaceBarScreenVisibility,
                old: model.config,
                new: old
            ).first
        )
        #expect(show.oldValue == "Hidden")
        #expect(show.newValue == "Follows \u{201C}All screens\u{201D}")
        // All screens moving is All screens' row, not each screen's.
        var moved = old
        moved.settings.kiwishelf.pocketEdges.setEdge(.right)
        #expect(
            SettingsValueReadout.kiwishelfRows(
                .pocketScreenEdge,
                old: old,
                new: moved
            ).isEmpty
        )
    }

    @Test("every linked caption keeps its slot")
    func linkedCaptions() {
        defer { LocalizationManager.shared.select("en") }
        for code in LocaleCatalog.availableLocales() + ["en"] {
            LocalizationManager.shared.select(code)
            for prose in [
                BarMasterNote.differProse, BarMasterNote.pocketDiffersProse,
                PocketCard.edgeProse("Left"),
                PocketCard.colorProse, PocketCard.keysProse,
            ] {
                #expect(
                    prose.components(separatedBy: CrossReferenceRow.linkSlot)
                        .count == 2,
                    "\(code): \(prose)"
                )
            }
        }
    }
}
