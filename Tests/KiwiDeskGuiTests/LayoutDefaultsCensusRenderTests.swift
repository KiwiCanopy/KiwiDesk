import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The Layout Defaults area renders FROM the census (#678 Phase
/// 3, turn 10): the census owns placement, `LayoutDefaultsRowOrder`
/// owns display order. These pin the two together — every
/// `.layoutDefaults`-area census key appears in exactly the order
/// list its placement names, so a census row added, retiered or
/// moved without a renderer update is a red test, not a silently
/// missing control.
@Suite("Layout Defaults render ↔ census parity", .tags(.census))
struct LayoutDefaultsCensusRenderTests {
    private func censusRows(
        _ container: SettingsContainer,
        _ tier: SettingTier = .atRest
    ) -> Set<SettingKey> {
        Set(
            SettingKey.allCases.filter {
                $0.placement.area == .layoutDefaults
                    && $0.placement.container == container
                    && $0.placement.tier == tier
            }
        )
    }

    /// Membership and freedom-from-duplicates for every list at
    /// once, driven by the mode → container map rather than by a
    /// hand-written case per layout: a seventh tuned layout is
    /// then covered by existing code, and one that forgot its
    /// order list reds here instead of rendering an empty card.
    @Test("each layout's rows are that container's census rows")
    func everyLayoutMatchesItsContainer() throws {
        for mode in LayoutMode.placementTabs {
            let container = try #require(
                LayoutDefaultsRowOrder.container(for: mode),
                "\(mode) is a placement tab with no container"
            )
            let rendered = LayoutDefaultsRowOrder.rows(for: mode)
            #expect(
                Set(rendered) == censusRows(container),
                Comment(
                    rawValue:
                        "\(mode) renders \(rendered.count) rows, "
                        + "census says "
                        + "\(censusRows(container).count)"
                )
            )
            #expect(rendered.count == Set(rendered).count)
        }
    }

    /// The row under "Every layout" — shared by all seven layouts, so
    /// it sits in its own container and not inside one of them.
    @Test("the shared row is the general container's census row")
    func generalRow() {
        // The master at rest, its per-layout followers in its
        // drawer (#2237).
        #expect(
            Set(LayoutDefaultsRowOrder.general)
                == censusRows(.general).union(
                    censusRows(.general, .showMore)
                )
        )
    }

    /// The area's render knows exactly these containers; one more
    /// would mount nowhere, so it must fail loud here rather than
    /// ship an unreachable row. Derived from the mode map plus
    /// the shared container, so adding a layout to
    /// `placementTabs` and to `container(for:)` is enough.
    @Test("the area holds only the containers it renders")
    func onlyRenderedContainers() {
        let declared = Set(
            SettingKey.allCases
                .filter { $0.placement.area == .layoutDefaults }
                .compactMap { $0.placement.container }
        )
        let rendered = Set(
            LayoutMode.placementTabs.compactMap {
                LayoutDefaultsRowOrder.container(for: $0)
            }
        )
        #expect(declared == rendered.union([.general, .maximize]))
    }

    /// The Maximize card beside it (#3062): every census row of
    /// the container, at rest, the table's columns first and the
    /// rows the card walks below them after (#3280).
    @Test("the Maximize card draws its container's census rows")
    func maximizeRows() {
        let all = LayoutDefaultsRowOrder.maximize
        let columns = LayoutDefaultsRowOrder.maximizeColumns
        #expect(Set(all) == censusRows(.maximize))
        #expect(all.count == Set(all).count)
        #expect(Array(all.prefix(columns.count)) == columns)
        #expect(
            MaximizeCard.rowsBelowTable
                == [
                    .behaviour(.maximizeFollowFocus),
                    .kiwishelf(.maximizedVisibility),
                ]
        )
    }

    /// Tier ↔ chrome. A set-equality guard is blind to chrome: it
    /// would stay green with rows tiered `.showMore` and drawn at
    /// rest, because both sides are the same set either way. The
    /// area draws no disclosure at all, so a `.showMore` row here
    /// would render at rest while claiming to be hidden — pin the
    /// tier, and pin that no disclosure appears in the area's
    /// views to render one with.
    @Test("nothing in this area is behind a disclosure")
    func noRowIsBehindADisclosure() throws {
        // EVERY tier past `.atRest`, and the area filter is
        // what makes that right: the surfaceless tiers reach
        // this area only through `.row(.layoutDefaults, …,
        // .luaOnly)`, which is expressible and is a
        // self-contradiction — an area and a container carrying
        // a tier that means "no surface". Narrowing to
        // `.showMore`/`.immediate` to "allow" a Lua-only layout
        // knob buys nothing (`SettingPlacement.luaOnly` carries
        // `area: nil`, so a real one never lands here) and drops
        // the only reading that catches the contradictory one.
        // The one ruled exception: the minimum window size's
        // per-layout followers sit in the master's own drawer
        // (#2237), drawn by `MinWindowSizeRows`.
        let drawer = Set(
            MinSizeText.followers.map(SettingKey.behaviour)
        )
        let deeper = SettingKey.allCases.filter {
            $0.placement.area == .layoutDefaults
                && $0.placement.tier != .atRest
                && !drawer.contains($0)
        }
        #expect(drawer.allSatisfy { $0.placement.tier == .showMore })
        #expect(
            deeper.isEmpty,
            Comment(
                rawValue:
                    "tiered as hidden with no chrome to draw "
                    + "them: \(deeper.map(\.id))"
            )
        )
        let files = try areaSources()
        for file in files {
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            // The second ruled drawer: the Maximize card's screen
            // shapes not connected (#3062 amendment, 2026-11-08).
            // It holds shape ROWS of the three census columns, no
            // census row of its own, so the tier pin holds.
            if file.lastPathComponent == "MaximizeCard.swift" {
                #expect(
                    source.components(separatedBy: "SettingsDisclosure(")
                        .count == 2
                )
                #expect(
                    source.contains(
                        "SettingsCatalog.layoutDefaults.maximizeOtherShapes"
                    )
                )
                continue
            }
            // The third: the live preview, which holds a picture and
            // no census row (owner, 2026-12-25, #4152 ▸ lane 7).
            if file.lastPathComponent == "LayoutPreviewPanel.swift" {
                #expect(
                    source.components(separatedBy: "SettingsDisclosure(")
                        .count == 2
                )
                #expect(
                    source.contains(
                        "SettingsCatalog.layoutDefaults.livePreview"
                    )
                )
                continue
            }
            // The one ruled drawer: the minimum window size's
            // per layout rows (#2237), a catalog drawer.
            guard file.lastPathComponent != "MinWindowSizeRows.swift"
            else {
                #expect(
                    source.components(separatedBy: "SettingsDisclosure(")
                        .count == 2
                )
                #expect(
                    source.contains(
                        "SettingsCatalog.layoutDefaults.minSizePerLayout"
                    )
                )
                continue
            }
            #expect(
                !source.contains("SettingsDisclosure("),
                Comment(
                    rawValue:
                        "\(file.lastPathComponent) draws a "
                        + "disclosure — the tier pin above stops "
                        + "meaning anything the moment one exists"
                )
            )
        }
        // A floor, because files moved out of the area's
        // directory would leave this half passing having scanned
        // nothing (guard-prover, 2026-08-03; a missing directory
        // throws since #4006). The number is the
        // schematics plus the row/gate/render files; it only has
        // to be high enough that an empty scan cannot reach it.
        #expect(
            files.count >= 13,
            Comment(
                rawValue:
                    "scanned \(files.count) files — the area's "
                    + "directory has moved and this guard is "
                    + "looking at nothing"
            )
        )
    }

    /// Ruling 5: a guard over a literal restated against a
    /// literal documents, it does not detect. So the "every
    /// layout is reachable" claim is read off the TREE — the
    /// strip's own `ForEach` over `LayoutMode.placementTabs` —
    /// rather than off a copy of the list. Paired with
    /// `SettingsCatalogArgumentTests`, which pins that the card
    /// is mounted once and parameterized, this is what makes the
    /// six per-layout search anchors reachable.
    @Test("the strip walks every layout")
    func stripWalksEveryLayout() throws {
        let strip = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Layouts/"
                    + "LayoutStrip.swift"
            )
        let source = SourceScan.stripComments(
            try String(contentsOf: strip, encoding: .utf8)
        )
        // The `ForEach`'s OWN first argument, not two independent
        // `contains` over the file: with the loop walking
        // `allCases` and `placementTabs` merely mentioned
        // elsewhere in the same file, a substring pair goes green
        // over a strip that mounts a Floating tile whose card has
        // no container (guard-prover, 2026-08-03).
        let sources = SourceScan.firstArguments(
            of: "ForEach(",
            in: source
        )
        #expect(
            sources.contains("LayoutMode.placementTabs"),
            Comment(
                rawValue:
                    "LayoutStrip's ForEach walks \(sources) — not "
                    + "the curated layout list, so the tiles and "
                    + "the search index no longer agree"
            )
        )
        // And the list itself is the six tuned layouts —
        // Floating has nothing to tune, so a tile for it would
        // open an empty card.
        #expect(
            Set(LayoutMode.placementTabs)
                == Set(LayoutMode.allCases).subtracting([
                    .floating
                ])
        )
    }

    /// Every file that could draw this area's chrome — the
    /// components directory AND the section that composes them.
    /// The section is the area's own `body` and the likeliest
    /// place a disclosure would land, so scanning only the
    /// components directory watched everywhere but the door.
    private func areaSources() throws -> [URL] {
        let root = SourceScan.repoRoot(from: #filePath)
        return try SourceScan.censusSources(
            under: root.appendingPathComponent(
                "Sources/KiwiDesk/Settings/Components/Layouts"
            )
        )
            + [
                root.appendingPathComponent(
                    "Sources/KiwiDesk/Settings/Sections/"
                        + "LayoutDefaultsSection.swift"
                )
            ]
    }
}
