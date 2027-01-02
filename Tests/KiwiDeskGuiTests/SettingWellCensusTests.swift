import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The wells as census data (#4152 ▸ lane 4): what a `wellParent`
/// may say, that its row sits right under that parent, and that each
/// file drawing a `DependentWell` reads the census or says why not.
@Suite("Setting well census (#4152)", .tags(.census))
@MainActor
struct SettingWellCensusTests {
    /// The ordered lists a page folds into wells. A lane that
    /// declares a `wellParent` registers its list here.
    private static let orders: [[SettingKey]] = [
        ColorsRowOrder.glassRows,
        MouseTrackpadRowOrder.trackpad,
        LayoutDefaultsRowOrder.rows(for: .stack),
        LayoutDefaultsRowOrder.rows(for: .grid),
    ]

    /// Well sites that draw without the census, each with its
    /// reason or the lane that converts it.
    private static let handDrawn: [String: String] = [
        "AutoGatedGroup.swift": "generic container; lane 6 rows",
        "GapGroupRows.swift":
            "the well stays live and its rows grey apart (#4608)",
        "KiwiVisionLensOtherAppsCard.swift":
            "a lens draft, one census row for the page",
        "FocusBorderEditor.swift": "a combination, no single parent",
        "LuaWell.swift": "a binding's editor under its own row (#4152)",
        "SyncAcrossMacsRow.swift":
            "the folder, switch and button are one census row",
    ]

    private static let declared = SettingKey.allCases.filter {
        $0.placement.wellParent != nil
    }

    @Test("a well parent is a plain row beside its dependent")
    func declarationShape() throws {
        #expect(!Self.declared.isEmpty)
        for key in Self.declared {
            let row = key.placement
            let parent = try #require(row.wellParent)
            let above = parent.placement
            #expect(parent != key, "\(key.id)")
            #expect(above.wellParent == nil, "\(key.id)")
            #expect(above.area != nil, "\(key.id)")
            #expect(row.area == above.area, "\(key.id)")
            #expect(row.tier == above.tier, "\(key.id)")
            // A drawer's content is one well already.
            #expect(row.tier != .showMore, "\(key.id)")
            if let owners = row.gate?.settings, !owners.isEmpty {
                #expect(owners.contains(parent), "\(key.id)")
            }
        }
    }

    @Test("each dependent row folds into its parent's well")
    func adjacency() {
        for key in Self.declared {
            let lists = Self.orders.filter { $0.contains(key) }
            #expect(lists.count == 1, "\(key.id) in one list")
            let homes = lists.flatMap { SettingWells.groups($0) }
                .filter { $0.well.contains(key) }
            #expect(
                homes.map(\.head) == [key.placement.wellParent],
                "\(key.id) is not under its parent"
            )
        }
    }

    @Test("Colors & glass folds into Fill, Glass and Sheen")
    func glassGroups() {
        #expect(
            SettingWells.groups(ColorsRowOrder.glassRows) == [
                SettingWellGroup(
                    head: .kiwishelf(.fillColor),
                    well: [.kiwishelf(.tintHubAndPlates)]
                ),
                SettingWellGroup(
                    head: .colours(.liquidGlassMaster),
                    well: [.kiwishelf(.fillFade)]
                ),
                SettingWellGroup(head: .colours(.borderSheen)),
            ]
        )
    }

    /// Below macOS 26 the switch and its fade are absent; a fade
    /// left alone would head its own group, never vanish.
    @Test("folding loses and repeats no row")
    func foldingIsTotal() {
        let before26 = ColorsRowOrder.glassRows.filter {
            $0.placement.gate != .runtime(.liquidGlassUnavailable)
        }
        #expect(before26.count == 3)
        let orphaned = ColorsRowOrder.glassRows.filter {
            $0 != .colours(.liquidGlassMaster)
        }
        for rows in Self.orders + [before26, orphaned, []] {
            let drawn = SettingWells.groups(rows).flatMap {
                [$0.head] + $0.well
            }
            #expect(drawn == rows)
        }
        #expect(
            SettingWells.groups(orphaned).contains(
                SettingWellGroup(head: .kiwishelf(.fillFade))
            )
        )
    }

    @Test("every well site reads the census or is registered")
    func wellSites() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        var census = 0
        var byHand: Set<String> = []
        for url in try SourceScan.censusSources(under: root) {
            let source = try SourceScan.strippedSource(at: url)
            guard source.contains("DependentWell(") else { continue }
            if source.contains("SettingWells.groups(") {
                census += 1
            } else {
                byHand.insert(url.lastPathComponent)
            }
        }
        #expect(census >= 1)
        #expect(byHand == Set(Self.handDrawn.keys))
    }
}
