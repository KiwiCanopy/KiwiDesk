import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A link lands on what its sentence names (#4388), driven through the
/// one reveal consumer, `SettingsView.apply`.
@Suite("Cross-reference landings (#4388)")
@MainActor
struct CrossReferenceLandingTests {
    /// Follows `link` from a window whose Layout Defaults last showed
    /// BSP, a layout none of these links names.
    private func follow(
        _ link: CrossReferenceRow
    ) throws -> SettingsModel {
        let model = makeTestModel()
        model.nav.layoutModeTab = .bsp
        SettingsView(model: model).apply(try #require(link.landing))
        return model
    }

    @Test("the Animations card's Scrolling link picks Scrolling")
    func scrollingLink() throws {
        let model = try follow(MotionCard.scrollingXref)
        #expect(model.destination == .layoutDefaults)
        #expect(model.nav.layoutModeTab == .scrolling)
        #expect(
            model.nav.pendingScroll
                == SettingsCatalog.layoutMode(.scrolling).id
        )
    }

    @Test("the Monocle maximizes note's link picks Monocle")
    func monocleMaximizesLink() throws {
        let model = try follow(ShelfShowRow.monocleMaximizesLink)
        #expect(model.destination == .layoutDefaults)
        #expect(model.nav.layoutModeTab == .monocle)
        #expect(
            model.nav.pendingScroll
                == SettingsCatalog.layoutMode(.monocle).id
        )
    }

    /// Each hosting layout's own Show row, in the card the breadcrumb
    /// ends in; the hosts come from Core's `appBarHost(for:)`.
    @Test("a layout's App Bar link lands on that layout's Show row")
    func appBarLinks() throws {
        let rows: [LayoutMode: SettingsControl] = [
            .monocle: SettingsCatalog.bars.monocleShowIn,
            .scrolling: SettingsCatalog.bars.scrollingShowIn,
        ]
        let hosts = LayoutMode.allCases.filter {
            TilingSettings().appBarHost(for: $0) != nil
        }
        #expect(Set(hosts) == Set(rows.keys))
        for mode in hosts {
            for on in [true, false] {
                let link = try #require(
                    LayoutCard.appBarLink(mode, on: on)
                )
                let model = try follow(link)
                #expect(model.destination == .bars)
                #expect(model.nav.pendingScroll == rows[mode]?.id)
                #expect(
                    link.linkTitle.hasSuffix(
                        SettingsCatalog.bars.kiwishelfEach.text
                    )
                )
            }
        }
    }
}
