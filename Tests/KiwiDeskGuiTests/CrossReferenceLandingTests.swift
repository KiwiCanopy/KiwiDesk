import Foundation
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// A link lands on what its sentence names (#4388), and a changed row
/// on its layout (#4399), driven through the one reveal consumer,
/// `SettingsView.apply`.
@Suite("Cross-reference landings (#4388)", .tags(.census))
@MainActor
struct CrossReferenceLandingTests {
    /// Follows `link` from a window whose Layout Defaults last showed
    /// BSP, a layout none of these links names.
    private func follow(
        _ link: CrossReferenceRow
    ) throws -> SettingsModel {
        let model = makeTestModel()
        model.nav.layoutModeTab = .bsp
        let landing: SettingsAnchor = try #require(link.landing)
        SettingsView(model: model).apply(landing)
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

    /// A Space's greyed override rows name a Layout Defaults switch of
    /// the Space's own layout.
    @Test("an override row's remote link picks the Space's layout")
    func remoteGateLinks() throws {
        #expect(!SpacesGateHelp.remote.isEmpty)
        for reason in SpacesGateHelp.remote {
            let link = try #require(
                SpaceOverrideRows.remoteGateLink(reason, in: .grid)
            )
            let model = try follow(link)
            #expect(model.destination == .layoutDefaults)
            #expect(model.nav.layoutModeTab == .grid)
        }
    }

    /// A changed row pressed in the unsaved changes list opens the
    /// layout card that draws it (#4399), over the cards' own lists.
    @Test("a changed layout row picks its own layout")
    func changedLayoutRows() throws {
        for mode in LayoutMode.placementTabs {
            let keys = LayoutDefaultsRowOrder.rows(for: mode)
            #expect(!keys.isEmpty, "\(mode) draws no row")
            for key in keys {
                let model = makeTestModel()
                model.nav.layoutModeTab = mode == .bsp ? .stack : .bsp
                let row = SettingsDiffRow.change(
                    key,
                    label: key.id,
                    old: nil,
                    new: nil
                )
                let anchor = try #require(SettingsDiffJump.anchor(for: row))
                SettingsView(model: model).apply(anchor)
                #expect(model.destination == .layoutDefaults)
                #expect(model.nav.layoutModeTab == mode, "\(key.id)")
                #expect(
                    model.nav.pendingScroll
                        == SettingsCatalog.layoutMode(mode).id
                )
            }
        }
    }

    /// Layout Defaults opens on the most-used layout, so a link there
    /// without a row shows another layout's card. Reads the literal
    /// `destination: .layoutDefaults`; one passed through a variable
    /// is outside it.
    @Test("every link to Layout Defaults names its row")
    func layoutLinksNameARow() throws {
        let tree = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        let needle = Array("CrossReferenceRow(")
        var found = 0
        for file in try SourceScan.censusSources(under: tree) {
            let text = Array(
                try SourceScan.strippedSource(at: file)
                    .filter { !$0.isWhitespace }
            )
            var at = 0
            while at + needle.count <= text.count {
                guard text[at..<(at + needle.count)].elementsEqual(needle)
                else {
                    at += 1
                    continue
                }
                at += needle.count - 1
                let call =
                    SourceScan.balanced(
                        text,
                        from: &at,
                        open: "(",
                        close: ")"
                    ) ?? ""
                let parts = SourceScan.topLevelArguments(of: call)
                guard parts.contains("destination:.layoutDefaults")
                else { continue }
                found += 1
                #expect(
                    parts.contains { $0.hasPrefix("row:") },
                    "\(file.lastPathComponent) links to no layout"
                )
            }
        }
        #expect(found >= 6)
    }
}
