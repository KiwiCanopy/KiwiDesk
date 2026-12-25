import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The catalog's structural invariants (#277 part 2): ids are
/// unique, surfaces fit their destinations, and the drawer
/// containment that drives auto-expand is real. Pure data tests
/// over `SettingsCatalog.entries(of:)` — the source-scanning
/// guards live in `SettingsCatalogSiteTests` (every declaration
/// is rendered), `SettingsCatalogArgumentTests` (every anchor
/// primitive is fed a declaration) and
/// `SettingsAnchorPrimitiveTests` (the raw halves stay confined
/// and paired).
@Suite("Settings catalog")
struct SettingsCatalogTests {
    private var allEntries: [(SettingsDestination, SettingsIndexEntry)] {
        SettingsDestination.allCases.flatMap { destination in
            SettingsCatalog.entries(of: destination).map {
                (destination, $0)
            }
        }
    }

    /// Ids are the anchor identity, so a duplicate inside one
    /// destination is `scrollTo`-undefined the moment both
    /// mounts render. The one legitimate shared id —
    /// `bars.advanced_colors` on the two mutually-exclusive bar
    /// editors — is a single declaration, so it enumerates once
    /// and passes trivially; a second *declaration* reusing an
    /// id fails here.
    @Test("anchor ids are unique per destination")
    func idsAreUniquePerDestination() {
        for destination in SettingsDestination.allCases {
            let ids = SettingsCatalog.entries(of: destination)
                .map(\.control.id)
            #expect(!ids.isEmpty)
            #expect(
                ids.count == Set(ids).count,
                Comment(
                    rawValue:
                        "\(destination) declares a duplicate "
                        + "anchor id: "
                        + ids.sorted().joined(separator: ", ")
                )
            )
        }
    }

    /// Pinned totals, so a shrunken enumeration cannot make the
    /// sweeps above vacuous while still passing. 55 declared
    /// tuples (incl. the two bar cards, the two colour
    /// destinations, and Size & float's disclosure — the one
    /// declaration #678 Phase 3's Shortcuts area adds, its
    /// drawer now holding the census's `.showMore` row), plus
    /// turn 10's live-preview and spaces-using cards = 57, + 6
    /// computed mode tabs. Update deliberately as the catalog
    /// fills.
    @Test("the enumeration count is pinned")
    func entryCountIsPinned() {
        // 64 since turn 13a: Profiles adds the "Which profile
        // loads" card — the resolution sentence the old GUI
        // never wrote down — and the "For other setups" drawer
        // that folds away the presets the live hardware cannot
        // apply.
        // 65 since #754: Gaps & Borders gains the Borders card
        // that holds the decisions all three strokes share.
        // 66 since #793: the colour page gained the detail
        // panel's "Every color at once" scene.
        // 67 since #794: Spaces & Layouts gains its panel's
        // per-Space preview.
        // 67 since #875: deleted the install inventory card.
        // 68 since #1019: General ▸ About gains the Guide
        // link as a declaration, so a search for it reaches
        // the app's one permanent route to the guide.
        // 70 since #1125: the two Desktop offers, one per
        // shortcut group — and they are the only search rows
        // those families have, their own labels being dynamic.
        // 71 since #1307: the Liquid Glass card, one switch
        // over both bars and the shortcuts panel.
        // 79 since #1250: General ▸ Files & Reset's eight rows, the
        // drawer's children, so a search hit opens the drawer.
        // 80 since #1440: the Track drawer in Move windows, the
        // Track families' one search-reachable name.
        // 94 since #1365: the Mac Checklist's three cards and
        // eleven rows.
        // 121 since #277: the two bars' Style drawers' 27 rows,
        // the drawers' children, so a hit opens the drawer.
        // 128 since #277: Gaps & Borders' seven at-rest rows,
        // so a hit scrolls to and washes the row.
        // 133 since #277: the Animations drawer's five rows.
        // 135 since #277: Shortcuts ▸ General's two rows.
        // 128 since #1473: Gaps & Borders' seven at-rest rows
        // leave with their corrected tier.
        // 127 since #1536: the General ▸ About card left for
        // Home's footer and the About sheet.
        // 131 since #1516: the two margin rows in each bar's
        // Style drawer.
        // 132 since #1608: App Rules is two cards, one per store.
        // 131 since #1393: the Profile shortcuts banner left.
        // 120 since #1517: the bars' Style drawers keep only
        // their own 9 rows; the KiwiShelf card, its two drawers
        // and its 8 drawer rows join.
        // 108 since the #1517 redesign: the bar cards' two
        // Style drawers and nine children left, the two colour
        // groups and drawers became the shelf's one of each, and
        // the shelf's Style drawer gained the glyph style.
        // 109 since #1680: the shelf's Style drawer gained the
        // highlight width.
        // 111 since #1679: it gained the border and its width.
        // 113 since #1681: its font family and font weight.
        // 115 since #1713: its glyph size toggle and slider.
        // 116 since #1684: the look shelf.
        // 118 since #1726: Shortcuts' Mouse & trackpad drawer
        // and its two rows, less Behavior's Mouse card.
        // 121 since #1731: Position's Each bar drawer and its two
        // edge rows.
        // 119 since #1741: Behavior's Cues and On quit cards left.
        // 124 since #1656: the drawer's five scroll-gesture rows.
        // 125 since #1519: the Space step's recorder.
        // 126 since #1752: the Shared look card.
        // 128 since #1838: the Motion drawer's shelf toggle and
        // duration rows.
        // 129 since #1931: the Space switch duration row.
        // 128 since #1520: Shortcuts' General drawer left; its
        // two rows stay as Open applications' controls.
        // 130 since #1948: Each bar's two Per screen drawers.
        // 131 since #2142: the Desktop switch cue row.
        // 132 since #453: Shortcuts' Layout group.
        // 134 with #2144: the cycle and plate rows (#453); 132 once
        // #2143's picker and the slide's duration left the drawer.
        // 133 since #2173: App Rules ▸ Automatic floating.
        // 134 since #2228: KiwiShelf's Show the Space switch.
        // 139 since #1685: the AI page's three cards and two rows.
        // 140 since #2265: Shortcuts' KiwiHub group.
        // 141 since #1685: the AI page's look prompt row.
        // 146 since #2103: KiwiVision's two cards and three rows.
        // 147 since #1870: Shortcuts' Hyper key card.
        // 149 since #1685: the AI page's migration and app rules
        // prompt rows.
        // 151 since #2103 v2: KiwiVision's Stays clear card and row.
        // 152 since #2103 v2: its current app's other windows row.
        // 155 since #1869: Mouse & trackpad ▸ hover focus.
        // 156 since #2258: AI ▸ Add to Claude Desktop.
        // 157 since #2312: KiwiVision's own shortcuts group.
        // 158 since #2103 PR 7: the lens strip.
        // 159 since #2379: Mouse & trackpad ▸ hover delay.
        // 161 since #2417: KiwiVision's fade duration and curve.
        // 174 since #2237: the Per layout drawer and its twelve.
        // 177 since #761: Shortcuts' KiwiShelf group, the Show
        // master's drawer and its Space Bar row. 178: Show & hide.
        // 198 since #2389: Colors & glass and its twenty-five
        // children, for the Liquid Glass card and the old page's
        // four group titles and its scene. 199 #2497: Reveal.
        // 200 (owner ruling, 2026-10-21): the Durations drawer and
        // its two rows, the Animations card's two shelf rows gone.
        // 201 with #2524: the Space switch picker and its pace in
        // the Animations card, KiwiShelf's Show the Space gone.
        // 208 with #2507: the Space Bar's Fine-tuning drawer and
        // its four rows, KiwiShelf's Order and Space Bar minimum
        // as Style children. 212 with #2601: the Modifier keys
        // card's title and its sides switch. 209 with #2593: the
        // Colors drawer in, the Fill, Tint, Fill fade and Sheen
        // out — at rest, they take no anchor (#277). 209 with
        // #2655: the macOS Desktops section in for the Focus
        // card's Desktop drawer, net zero. Then #2654 to #3184, and
        // #3199-#3532, #3517, #3612-#3618, #3038, #3648, #3644, #3821, #4152.
        // 262 since #4166's Sides, 263 since #4152 lane 6.
        #expect(allEntries.count == 263)
        // And the two-ground split behind that number.
        let modeTabs = allEntries.filter {
            $0.1.control.key == nil
        }
        #expect(modeTabs.count == 6)
    }

    /// Catalog property names are the tokens
    /// `SettingsCatalogSiteTests` greps render sites for, so a
    /// duplicate name would make its reference check count two
    /// declarations as one. Mode tabs have no property (empty
    /// path) and are checked by their factory instead.
    @Test("catalog property names are unique catalog-wide")
    func propertyNamesAreUnique() {
        let names =
            allEntries
            .compactMap { $0.1.propertyPath.last }
        #expect(!names.isEmpty)
        #expect(
            names.count == Set(names).count,
            Comment(
                rawValue:
                    "duplicate catalog property name(s): "
                    + names.sorted().joined(separator: ", ")
            )
        )
    }

    /// Every stored member of every catalog container must be a
    /// `SettingsControl` or a `SettingsDrawer` — otherwise the
    /// reflection enumerator drops it silently and it ships
    /// rendered-but-unsearchable, the exact hole the one-list
    /// design closes. Both reviewers flagged this as the net's one
    /// gap before the ~250-control fill (a `[SettingsControl]`
    /// collection is the realistic first offender). Fails loudly
    /// the moment such a member appears, naming its path.
    @Test("no catalog member escapes the enumerator")
    func everyStoredMemberIsEnumerated() {
        for destination in SettingsDestination.allCases {
            let dropped = SettingsControlIndex.unenumerated(
                in: SettingsCatalog.container(of: destination)
            )
            #expect(
                dropped.isEmpty,
                Comment(
                    rawValue:
                        "\(destination) has catalog member(s) the "
                        + "enumerator drops (not a SettingsControl "
                        + "/ SettingsDrawer): "
                        + dropped.joined(separator: ", ")
                        + " — a search hit on them reveals nothing"
                )
            )
        }
    }

    /// A catalog property name doubles as the token
    /// `catalogDeclarationsAreReferenced` greps render sites for
    /// (`.\(name)`), and that check is a *substring* match with no
    /// count backstop for leaf controls. A name equal to a common
    /// identifier (`.title`, `.name`) would match unrelated tokens
    /// tree-wide, so a genuinely-dead declaration would false-pass
    /// — reintroducing the part-1 dead-entry bug for the one class
    /// (drawer children) the exact-total guards do not cover.
    /// `propertyNamesAreUnique` pins uniqueness; this pins
    /// distinctiveness.
    @Test("catalog property names are distinctive")
    func propertyNamesAreDistinctive() {
        let generic: Set<String> = [
            "title", "name", "label", "text", "id", "caption",
            "card", "header", "control", "value", "body",
            "content", "key", "row", "item",
        ]
        let names =
            allEntries
            .compactMap { $0.1.propertyPath.last }
        for name in names {
            #expect(
                !generic.contains(name),
                Comment(
                    rawValue:
                        "catalog property '\(name)' collides with "
                        + "a common identifier — its dotted "
                        + "reference check would match unrelated "
                        + "tokens; rename it distinctively"
                )
            )
        }
    }

    /// The surface of every entry must be one this destination
    /// can actually show — a `.layoutMode` on Bars would select
    /// nothing and the reveal would scroll to a view that is not
    /// there.
    @Test("entry surfaces belong to their destination")
    func surfacesMatchDestination() {
        for (destination, entry) in allEntries {
            switch entry.control.surface {
            case .main:
                continue
            case .layoutMode(let mode):
                #expect(destination == .layoutDefaults)
                // Floating has no tab (it renders `EmptyView`),
                // so selecting it would reveal nothing — the
                // case alone is not enough.
                #expect(
                    LayoutMode.placementTabs.contains(mode)
                )
            case .space:
                #expect(destination == .spaces)
            case .appRule:
                #expect(destination == .appRules)
            case .newLens:
                #expect(destination == .kiwiVision)
            }
        }
    }

    /// The auto-expand decision `SettingsDisclosure` consumes
    /// (#277 part 2): a reveal on an interior child must open
    /// its parent drawer; a direct hit on the drawer's own
    /// label must NOT (the header is visible and highlighted —
    /// opening it is one honest click, part-1 design call).
    @Test("a drawer expands for its children and nothing else")
    func drawerExpansionDecision() {
        let perEdge = SettingsCatalog.gapsAndBorders.gapsPerEdge
        let edges = perEdge.children
        for child in [
            edges.edgeTop, edges.edgeBottom,
            edges.edgeLeft, edges.edgeRight,
        ] {
            #expect(
                perEdge.shouldExpand(revealing: child.id),
                Comment(rawValue: child.id)
            )
        }
        let perAxis = SettingsCatalog.gapsAndBorders.gapsPerAxis
        let axes = perAxis.children
        #expect(
            perAxis.shouldExpand(
                revealing: axes.axisHorizontal.id
            )
        )
        #expect(
            perAxis.shouldExpand(revealing: axes.axisVertical.id)
        )
        // Own label: one honest click, never auto-expand.
        #expect(
            !perEdge.shouldExpand(
                revealing: perEdge.control.id
            )
        )
        // Not mine / nobody's.
        #expect(!perEdge.shouldExpand(revealing: "gaps.title"))
        #expect(!perEdge.shouldExpand(revealing: nil))
        // A leaf drawer never expands for anything.
        #expect(
            !SettingsCatalog.shortcuts.luaBindings
                .shouldExpand(revealing: "gaps.top")
        )
    }

    /// The enumeration must link a drawer's children to their
    /// drawer — the breadcrumb and the reveal both lean on it.
    @Test("drawer children carry their parent")
    func drawerChildrenCarryParent() {
        let gaps = SettingsCatalog.entries(of: .gapsAndBorders)
        let top = gaps.first {
            $0.control.id == "gaps.top"
        }
        #expect(top?.parent?.id == "gaps.per_edge")
        #expect(
            top?.propertyPath == ["gapsPerEdge", "edgeTop"]
        )
        // Top-level entries carry none.
        let gapsCard = gaps.first {
            $0.control.id == "gaps.title"
        }
        #expect(gapsCard != nil)
        #expect(gapsCard?.parent == nil)
    }
}
