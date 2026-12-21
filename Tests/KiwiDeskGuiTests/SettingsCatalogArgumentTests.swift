import Foundation
import Testing

@testable import KiwiDesk

/// The render-site half of the catalog guards (#277 part 2),
/// direction two: every `SettingsSection(` / `SettingsDisclosure(`
/// first argument is a catalog declaration. Direction one (every
/// declaration is rendered somewhere) is
/// `SettingsCatalogSiteTests`; the self-anchoring shape's
/// equivalent — one matching, non-literal id fed to both raw
/// halves — is `SettingsAnchorPrimitiveTests`.
@Suite("Settings catalog anchor arguments", .tags(.census))
struct SettingsCatalogArgumentTests {
    private var settingsDir: URL {
        SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk/Settings")
    }

    /// Anchor-primitive sites whose first argument is a local
    /// variable the scan cannot resolve, each with the reason it
    /// is safe. Fail-shut: a new indirect site must be listed
    /// here consciously or the scan fails loud.
    private let indirectSites: Set<String> = [
        // Aliases of `SettingsCatalog.gapsAndBorders.gapsPerEdge` /
        // `.gapsPerAxis` — the same values, hoisted so the six
        // `GapRow`s can reach the children tersely.
        "GapsEditor.swift: perEdge",
        "GapsEditor.swift: perAxis",
        // The two role groups share one card view (#1857), which
        // takes its control from `ColorRole.control` — the
        // `accentGroup` / `secondAccentGroup` declarations, which
        // the dotted-reference sweep still covers.
        "RoleColorCards.swift: role.control",
        "ColorsAndGlassRow.swift: anchor",  // #2389's children
        // The collapsible card forwards its drawer's declaration
        // to the one `SettingsSection` it is (#1741); its mount
        // takes the drawer outright, counted by the needle above.
        "SettingsCollapsibleSection.swift: control",
        // One branch per segment; the collapsible one is counted.
        "LayersCard.swift: SettingsCatalog.shortcuts.layersCard.control",
        // No card titles the Mouse & Trackpad part (#3184).
        "GesturesPart.swift: SettingsCatalog.shortcuts.gestures.control",
        // The self-anchoring control hands its descriptor to a
        // private row helper, so the argument at the
        // `.searchAnchored` site is the parameter, not a dotted
        // path. Covered by the dotted-reference sweep in
        // `SettingsCatalogSiteTests`; the count net above bites
        // future DIRECT mounts, which is where a duplicate id
        // would actually come from.
        "GapsEditor.swift: control",
        // #2237's axis fields: `MinSizeText.control`'s children
        // (`MinWindowSizeMasterTests` ▸ `anchorsAreOneToOne`).
        "MinSizeFields.swift: optional: anchor(.width)",
        "MinSizeFields.swift: optional: anchor(.height)",
        // The Track offer takes its drawer as a parameter
        // (#1440); its one mount's `keys:` / `drawer:` pair is
        // pinned by `ShortcutsTrackOfferTests`, since the sibling
        // sweep in `SettingsCatalogSiteTests` only asks for one
        // reference apiece.
        "TrackShortcutsOffer.swift: drawer",
        // The Mac Checklist's two row views take their
        // declaration as a parameter, handed down by the
        // section's `ForEach` over the census order list through
        // ONE `control(for:)` switch (#1365) — every row, one
        // mount, which `MacChecklistCensusRenderTests` pins
        // beside the dotted-reference sweep.
        "MacSettingRow.swift: control",
        "MacHabitRow.swift: control",
        // The AI page's ready-made prompt rows take the same
        // shape through `AISection.control(for:)` (#1685),
        // pinned by `AICensusRenderTests`.
        "AIPromptRow.swift: control",
        // A lens's own cards (#2103), UNANCHORED: a search lands on
        // the plain card, never on a lens's draft.
        "KiwiVisionLensOverrides.swift: "
            + "SettingsCatalog.kiwiVision.levelsCard.text",
        "KiwiVisionLensOverrides.swift: "
            + "SettingsCatalog.kiwiVision.clearCard.text",
        "KiwiVisionLensOverrides.swift: "
            + "SettingsCatalog.kiwiVision.fillCard.text",
        "KiwiVisionLensOverrides.swift: "
            + "SettingsCatalog.kiwiVision.appearanceCard.text",
        "KiwiVisionLensAppsCard.swift: KiwiVisionLensWords.appsTitle",
        "KiwiVisionLensOtherAppsCard.swift: KiwiVisionLensWords.otherTitle",
        // Simple's cards, UNANCHORED: it has no search (#2737).
        "SimpleCard.swift: title",
        "GestureListCard.swift: control",  // its Natural row's, #3183
    ]

    /// Sanctioned literal-`L()` `SettingsSection` titles — currently
    /// none: the last one (the per-layout `"%1$@ bar"` heading) died
    /// with the per-layout bar override GUI (GUI_REMOVED_2026-08).
    /// The set stays, fail-shut, for the next computed heading.
    private let literalTitleSites: Set<String> = []

    /// Direct catalog references legitimately mounted at two
    /// sites. **Mutual exclusion is the only admissible
    /// reason** — the sites must never co-render, or the shared
    /// id is ambiguous.
    private let alternatelyMounted: [String: Int] = [:]

    /// Every `SettingsSection(` / `SettingsDisclosure(` first
    /// argument is a catalog declaration (counted, so a
    /// co-mounted double reference trips), an allow-listed
    /// indirect parameter, or the one sanctioned computed title.
    /// A literal `L()` header fails: declaring it in the catalog
    /// is what makes it findable.
    @Test("anchor primitives take catalog declarations")
    func anchorPrimitivesTakeCatalogDeclarations() throws {
        var direct: [String: Int] = [:]
        var modeTabs: [String] = []
        var problems: [String] = []

        for file in try SourceScan.censusSources(under: settingsDir)
        where !SourceScan.isCatalogFile(
            file.lastPathComponent
        ) {
            let name = file.lastPathComponent
            let source = SourceScan.stripComments(
                try String(contentsOf: file, encoding: .utf8)
            )
            for needle in [
                "SettingsSection(", "SettingsDisclosure(",
                // #1741's collapsible section card mounts a
                // drawer declaration the same way.
                "SettingsCollapsibleSection(",
                // The leaf shape counts too (#573 re-review): a
                // stray `.searchAnchored(SettingsCatalog.x.y)`
                // mounts a second view carrying an id the real
                // section already owns, and `scrollTo` then picks
                // arbitrarily. The container shapes were guarded
                // against that from the start; promoting the leaf
                // to the canonical door without counting it left
                // the same harm open on the more-used side.
                ".searchAnchored(",
            ] {
                for argument in SourceScan.firstArguments(
                    of: needle,
                    in: source
                ) {
                    classify(
                        argument,
                        file: name,
                        direct: &direct,
                        modeTabs: &modeTabs,
                        problems: &problems
                    )
                }
            }
        }

        #expect(
            problems.isEmpty,
            Comment(
                rawValue: problems.joined(separator: " | ")
            )
        )
        // Exact totals, so a needle that silently stops matching
        // cannot pass vacuously (part-1: a guard that cannot fire
        // is worse than none). 46 = the 49 section/disclosure-
        // mounted top-level declarations − 4 indirect (gaps and
        // drag, ×2 each) + 1 double-mounted (monitors); the
        // Show-it-in toggles self-anchor, outside this count.
        // #678 Phase 3 is +5 net: eight new colour declarations
        // plus Size & float's disclosure in, the two interim
        // colour cards and their two Advanced-colors drawers out.
        // 48 since turn 10: Layout Defaults' preview, spaces cards.
        // 47 since turn 14b merged General's two cards.
        // 49 since turn 13a: Profiles' "Which profile loads"
        // card and its "For other setups" preset drawer, each
        // mounted once.
        // 48 since turn 13b: Monitors' second mount of
        // `spacePlacement` is gone — the picture and the
        // not-connected banner are gated rows inside one card
        // rather than two cards sharing an anchor id.
        // 49 since #754: the Borders card, mounted once.
        // 50 since #793, 51 since #794: two panel-mounted scenes.
        // 51 since #875: deleted the install inventory card.
        // 52 since #1019: Guide link; 53 since #1307: Liquid Glass.
        // 61 since #1250: General ▸ Files & Reset's eight rows
        // self-anchor as the drawer's CHILDREN, each mounted
        // once — the first direct child mounts (the gap rows
        // reach theirs through an indirect parameter).
        // 64 since #1365: the Mac Checklist's three section
        // cards, each mounted once; its eleven rows reach their
        // anchors through the indirect parameter above.
        // 91 since #277: the two bars' Style drawers' 27 rows
        // self-anchor as the drawers' children, each once.
        // 98 since #277: Gaps & Borders' seven at-rest rows —
        // the glow group, the unfocused toggle, the fit-gaps
        // spacing and the two sticky toggles.
        // 103 since #277: the Animations drawer's five rows.
        // 105 since #277: Shortcuts ▸ General's two rows.
        // 98 since #1473: Gaps & Borders' seven rows are at rest
        // in the census too, so their anchors go.
        // 97 since #1536: the General ▸ About card's anchor left.
        // 101 since #1516: the four margin rows' anchors.
        // 102 since #1608: App Rules' second card.
        // 101 since #1393: the Profile shortcuts banner's anchor.
        // 90 since #1517: the bars' shared rows' anchors are one
        // set on the KiwiShelf card, not one per bar.
        // 78 since the #1517 redesign: the bar cards' Style
        // drawers and their nine anchored rows left.
        // 79 since #1680: the highlight width row's anchor.
        // 81 since #1679: the border and border width rows'.
        // 83 since #1681: the font family and weight anchors.
        // 85 since #1713: the glyph size toggle and slider's.
        // 86 since #1684: the look shelf's.
        // 88 since #1726: the Mouse & trackpad drawer's two row
        // anchors (the drawer mounts as the Mouse card did).
        // 91 since #1731: the Each bar drawer and its two rows.
        // 89 since #1741: Behavior's two cards left.
        // 94 since #1656: the drawer's five scroll-gesture rows.
        // 95 since #1519: the Space step's recorder.
        // 96 since #1752: the Shared look card's.
        // 98 since #1838: the shelf toggle's and duration's.
        // 99 since #1931: the Space switch duration's.
        // 98 since #1520: Shortcuts ▸ General's drawer mount
        // left; its two rows anchor under Open applications.
        // 100 since #1948: the two Per screen drawers'.
        // 101 since #2142: the Desktop switch cue row's.
        // 102 since #453: Shortcuts' Layout group's.
        // 104 with #2144: the cycle and plate rows (#453); 102 once
        // #2143's picker and the slide's duration left the drawer.
        // 103 with #2173: the Automatic floating card's. 101 since
        // #1857: the Border, Drag and More colors mounts left,
        // Window marks came, and the two role groups mount through
        // the indirect parameter above. 102 since #2228: KiwiShelf's
        // Show the Space switch. 106 since #1685: the AI page's
        // three cards and its setup row. 107: #2265's KiwiHub group.
        // 112-118 #2103, #1870, #2103 v2; 119 #1869, 120 #2258, 121 #2312, 122
        // #2103, 123 #2379, 125 #2417, 126 #2237, 129 #761, 130 Show & hide,
        // 131 #2389, 132 #2497, 134 #2524, 141 #2507, 144 #2601. 142 #2593.
        // 144 #2655 macOS Desktops, 148 #2654 Hyper key and layers,
        // 149 #2676 Animate float, 152 #2680 the Pocket card, its
        // Edge and Position rows, 153 #2678 its Holds row, 154
        // #2941 its add row, 155 #2971 the scroll step's row, 161
        // #3062's Maximize card and rows, 162 its drawer, 164 #2447,
        // 165 #3088, 166 #1871, 167 #3064, 170 #3184, 166 #3199, 163 #3294,
        #expect(direct.values.reduce(0, +) == 184)  // 178 #3821, 184 #4152
        // One parameterized layout-mode mount, not six literal
        // ones: turn 10's strip mounts the SELECTED layout's card
        // and nothing else, so the six anchor ids come from
        // `LayoutMode.placementTabs` at run time. That the strip
        // really walks that list — and so that every layout is
        // reachable — is
        // `LayoutDefaultsCensusRenderTests.stripWalksEveryLayout`;
        // this half only pins that no SECOND mount reintroduces a
        // duplicate id.
        #expect(modeTabs == ["*"])
        for (path, count) in direct.sorted(by: { $0.key < $1.key }) {
            let allowed = alternatelyMounted[path] ?? 1
            #expect(
                count == allowed,
                Comment(
                    rawValue:
                        "\(path) is mounted at \(count) sites, "
                        + "expected \(allowed). Co-mounted twins "
                        + "share one id, making scrollTo "
                        + "undefined — use per-instance "
                        + "declarations, or record the mutual "
                        + "exclusion in alternatelyMounted."
                )
            )
        }
        for path in alternatelyMounted.keys {
            #expect(
                direct[path] != nil,
                Comment(
                    rawValue:
                        "stale alternatelyMounted entry: \(path)"
                )
            )
        }
    }

    // MARK: - Classification

    private func classify(
        _ argument: String,
        file: String,
        direct: inout [String: Int],
        modeTabs: inout [String],
        problems: inout [String]
    ) {
        if let path = catalogPath(argument) {
            direct[path, default: 0] += 1
            return
        }
        if let mode = layoutModeArgument(argument) {
            modeTabs.append(mode)
            return
        }
        if argument.hasPrefix("L(") {
            let key =
                SourceScan.firstMatch(
                    in: argument,
                    pattern: #"L\(\s*"([a-z0-9_.]+)""#
                ) ?? "?"
            if literalTitleSites.contains("\(file): \(key)") {
                return
            }
            problems.append(
                "\(file): literal L(\"\(key)\") header — "
                    + "declare it in SettingsCatalog instead"
            )
            return
        }
        if indirectSites.contains("\(file): \(argument)") {
            return
        }
        problems.append(
            "\(file): unresolvable anchor argument "
                + "'\(argument)' — pass a catalog declaration "
                + "or allow-list it with a reason"
        )
    }

    /// A top-level declaration, or a drawer's child through its
    /// `.children` (#1250) — a child is a catalog declaration
    /// too, so a double mount of one trips the count the same
    /// way. A child path the formatter wrapped at its dot arrives
    /// joined: `firstArgument` normalizes ` .` away.
    private func catalogPath(_ argument: String) -> String? {
        SourceScan.firstMatch(
            in: argument,
            pattern:
                #"^SettingsCatalog\.(\w+\.\w+(?:\.children\.\w+)?)$"#
        )
    }

    /// A layout-mode mount, literal (`.bsp`) or parameterized
    /// (`mode`). Since #678 turn 10 there is exactly one card and
    /// it takes the selected layout, so the parameterized form is
    /// the shipping shape and reports as `*`; the literal form
    /// stays recognised because a second, per-layout mount would
    /// otherwise read as an unresolvable argument rather than as
    /// what it is.
    private func layoutModeArgument(
        _ argument: String
    ) -> String? {
        SourceScan.firstMatch(
            in: argument,
            pattern:
                #"^SettingsCatalog\.layoutMode\(\.?(\w+)\)$"#
        )
        .map { $0 == "mode" ? "*" : $0 }
    }
}
