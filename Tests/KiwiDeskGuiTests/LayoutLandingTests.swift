import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A landing on Layout Defaults shows the layout it names (#4152 ▸ lane
/// 7), through the one reveal consumer, `SettingsView.apply`.
@Suite("Layout landings (#4152)")
@MainActor
struct LayoutLandingTests {
    /// The bar menu's row and a search hit on a row at rest name the
    /// layout and no anchor. With the layout picked already nothing
    /// else would move, so the landing is the card.
    @Test("a landing without an anchor scrolls to the layout's card")
    func anchorless() {
        let model = makeTestModel()
        model.nav.layoutModeTab = .track
        SettingsView(model: model).apply(
            SettingsAnchor(landing: .layoutDefaults(.track))
        )
        let card = SettingsCatalog.layoutMode(.track).id
        #expect(model.destination == .layoutDefaults)
        #expect(model.nav.layoutModeTab == .track)
        #expect(model.nav.pendingScroll == card)
        #expect(model.nav.revealTarget == card)
    }

    @Test("a landing with an anchor keeps it")
    func anchored() {
        let model = makeTestModel()
        let anchor = "some/row"
        SettingsView(model: model).apply(
            SettingsAnchor(
                destination: .layoutDefaults,
                surface: .layoutMode(.grid),
                anchor: anchor
            )
        )
        #expect(model.nav.layoutModeTab == .grid)
        #expect(model.nav.pendingScroll == anchor)
    }

    /// A page left before the flash drops its own target, so nothing
    /// opens on it later, and never a later hit's.
    @Test("a reveal cut short drops its own target alone")
    func dropsItsTarget() throws {
        var nav = SettingsNavigation()
        nav.setRevealTarget("later")
        nav.dropRevealTarget("first")
        #expect(nav.revealTarget == "later")
        nav.dropRevealTarget("later")
        #expect(nav.revealTarget == nil)
        let detail = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/Settings/SettingsView+Detail.swift"
                )
        ).filter { !$0.isWhitespace }
        #expect(
            detail.contains(
                "guardmodel.destination==destinationelse{"
                    + "model.nav.dropRevealTarget(anchor)return}"
            )
        )
    }
}
