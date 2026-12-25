import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Where a census hit behind a disclosure LANDS (#277, #1250):
/// on a catalog child its drawer expands for, never on the
/// destination root with the drawer shut. Split from
/// `SettingsSearchAnchorTests`, which owns the surface and
/// breadcrumb rules for the rest of the index. English pinned
/// per body (#90).
@Suite("Settings search drawer anchors", .serialized)
@MainActor
struct SettingsSearchDrawerAnchorTests {
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    private func reset() {
        LocalizationManager.shared.select(nil)
    }

    /// The census containers whose `.showMore` rows a drawer
    /// hides, each with its destination — a container name
    /// recurs across areas (`.kiwishelf` holds the Bars card's
    /// rows AND Colors & glass' shelf colours) — its English
    /// title, and the drawers that draw it: two where a
    /// container is split across disclosures (`.gaps`). The
    /// membership of each container is the census's, read live,
    /// so a new row landing in one of them anchor-less reds here
    /// without a count. A drawer
    /// declared with children joins this register, one declared
    /// childless joins `SettingsCatalogDrawerTests`', and
    /// `filledRegisterIsComplete` refuses a third state.
    private var filledDrawers:
        [(
            SettingsDestination, String, SettingsContainer,
            [any AnySettingsDrawer]
        )]
    {
        [
            (
                .general, "General", .advanced,
                [SettingsCatalog.general.generalAdvanced]
            ),
            (
                .gapsAndBorders, "Gaps & Borders", .gaps,
                [
                    SettingsCatalog.gapsAndBorders.gapsPerEdge,
                    SettingsCatalog.gapsAndBorders.gapsPerAxis,
                ]
            ),
            (
                .gapsAndBorders, "Gaps & Borders", .focusBorder,
                [SettingsCatalog.gapsAndBorders.focusBorderOptions]
            ),
            (
                .appRules, "App Rules", .automaticFloating,
                [SettingsCatalog.appRules.tileExceptions]
            ),
            (
                .bars, "Bars & Pocket", .kiwishelf,
                [
                    SettingsCatalog.bars.kiwishelfDurations,
                    SettingsCatalog.bars.kiwishelfStyle,
                    SettingsCatalog.bars.kiwishelfMargins,
                ]
            ),
            (
                .bars, "Bars & Pocket", .spaceBar,
                [SettingsCatalog.bars.spaceBarTuning]
            ),
            (
                .layoutDefaults, "Layout Defaults", .general,
                [SettingsCatalog.layoutDefaults.minSizePerLayout]
            ),
            (
                .looks, "Looks & Animations", .motion,
                [SettingsCatalog.colors.motionMore]
            ),
            (
                .looks, "Looks & Animations", .palettes,
                [SettingsCatalog.colors.paletteShelf]
            ),
            (
                .looks, "Looks & Animations", .accent,
                [SettingsCatalog.colors.colorsDrawer]
            ),
            (
                .looks, "Looks & Animations", .secondAccent,
                [SettingsCatalog.colors.colorsDrawer]
            ),
            (
                .looks, "Looks & Animations", .kiwishelf,
                [SettingsCatalog.colors.colorsDrawer]
            ),
            (
                .looks, "Looks & Animations", .windowMarks,
                [SettingsCatalog.colors.colorsDrawer]
            ),
            (
                .mouseTrackpad, "Mouse & Trackpad", .hoverFocus,
                [SettingsCatalog.mouseTrackpad.hoverFocusOptions]
            ),
            (
                .shortcuts, "Shortcuts", .modifierKeys,
                [SettingsCatalog.shortcuts.modifierKeys]
            ),
            (
                .shortcuts, "Shortcuts", .layers,
                [SettingsCatalog.shortcuts.layersCard]
            ),
            (
                .profiles, "Profiles", .knownScreenSetups,
                [SettingsCatalog.profiles.knownSetups]
            ),
        ]
    }

    /// Whether a row is hidden while its drawer is shut: a
    /// `.showMore` row, or an `.immediate` one in a card that opens
    /// on arrival once its gate holds (#2654's Layers card) — the
    /// user can still shut it, so a hit must open it again.
    private func hides(_ key: SettingKey) -> Bool {
        key.placement.tier == .showMore
            || key.placement.tier == .immediate
    }

    /// The indexed census rows placed in `container` — by
    /// container alone, never by tier: a row's tier is what the
    /// census SAYS about its rendering, and a guard keyed on it
    /// reds when the census is corrected rather than when the
    /// join breaks.
    private func indexedRows(
        in destination: SettingsDestination,
        _ container: SettingsContainer,
        reach: DesktopCapability = .noDesktops
    ) -> [SettingKey] {
        SettingKey.allCases.filter {
            $0.placement.area == destination.area
                && $0.placement.container == container
                && SettingsSearchIndex.indexes($0, reach: reach)
        }
    }

    /// Every drawer the catalog declares with children, by id —
    /// reflection over each destination container, the way the
    /// childless register derives its set.
    private var declaredFilledDrawers: Set<String> {
        var found: Set<String> = []
        for destination in SettingsDestination.allCases {
            let container = SettingsCatalog.container(
                of: destination
            )
            for child in Mirror(reflecting: container).children {
                guard let drawer = child.value as? AnySettingsDrawer,
                    !(drawer.childContainer is SettingsNoChildren)
                else { continue }
                found.insert(drawer.control.id)
            }
        }
        return found
    }

    /// The register above names every drawer declared with
    /// children and no other — so a drawer filled without
    /// joining it, or a stale entry, reds here rather than
    /// leaving its container's join unheld.
    @Test("the filled-drawer register is complete")
    func filledRegisterIsComplete() {
        let registered = Set(
            filledDrawers.flatMap { $0.3 }.map(\.control.id)
            // Its one child is no census row: a picture's slider (#4152).
        ).union(["layout_defaults.live_preview"])
        let declared = declaredFilledDrawers
        #expect(!declared.isEmpty)
        #expect(
            registered == declared,
            Comment(
                rawValue:
                    "unregistered: "
                    + declared.subtracting(registered).sorted()
                    .joined(separator: ", ")
                    + " | stale: "
                    + registered.subtracting(declared).sorted()
                    .joined(separator: ", ")
            )
        )
    }

    /// The #1250 defect, held for every filled drawer: a
    /// disclosure is collapsed by default, and a census hit
    /// inside it used to land on the destination root, drawer
    /// shut, row unrendered. Over every indexed row of a
    /// registered container, the anchor follows the census
    /// tier: a `.showMore` row carries one that EXACTLY ONE of
    /// the container's drawers expands for, its breadcrumb
    /// naming that drawer, and an `.atRest` row (the gap
    /// masters, a bar's edge, the Show-it-in toggles that
    /// self-anchor at rest) is inside NO drawer, so its
    /// breadcrumb is the destination alone.
    @Test("a hit inside a filled drawer opens it")
    func drawerHitsOpenTheirDrawer() {
        pinEnglish()
        defer { reset() }
        let rows = SettingsSearchIndex.rows(.noDesktops)
        for (destination, title, container, drawers)
            in filledDrawers
        {
            let held = indexedRows(in: destination, container)
            let hidden = held.filter(hides)
            // Non-vacuity only — each membership is its own
            // census-render suite's, never a count pinned here.
            #expect(!hidden.isEmpty, Comment(rawValue: "\(container)"))
            for key in held {
                let row = rows.first { $0.key == key }
                let anchor = row?.anchor.anchor
                let opening = drawers.filter {
                    $0.shouldExpand(revealing: anchor)
                }
                if hides(key) {
                    #expect(anchor != nil, Comment(rawValue: key.id))
                    #expect(
                        opening.count == 1,
                        Comment(rawValue: key.id)
                    )
                } else {
                    #expect(
                        opening.isEmpty,
                        Comment(rawValue: key.id)
                    )
                }
                #expect(
                    row?.path == [title] + opening.map(\.control.text),
                    Comment(rawValue: key.id)
                )
            }
        }
    }

    /// The Focus border, Sticky and Drag & drop rows: an anchor follows the
    /// census TIER, both ways (`docs/design-decisions.md` ▸ a
    /// search hit lands on the control only where the section
    /// hides it) — a `.showMore` row lands on its own control,
    /// breadcrumb the destination alone, and an `.atRest` row
    /// carries none. Since #4152 the focus border's options sit
    /// behind its behaviour card's drawer, so they land with the
    /// drawer in the breadcrumb, and its switch, labelled by the
    /// card's title, lands on the card. Read with the bridge present so the
    /// sticky reach row is indexed. The drag rows are two switches
    /// at rest, each its own label key, since #2797.
    @Test("a Gaps & Borders row lands on its own control")
    func gapsAndBordersRowsCarryAnchors() {
        pinEnglish()
        defer { reset() }
        let bridged = DesktopCapability(
            drive: true,
            move: true,
            switch: true
        )
        let rows = SettingsSearchIndex.rows(bridged)
        for container in [
            SettingsContainer.focusBorder, .stickyWindows, .dragAndDrop,
        ] {
            let held = indexedRows(
                in: .gapsAndBorders,
                container,
                reach: bridged
            )
            #expect(!held.isEmpty, Comment(rawValue: "\(container)"))
            for key in held {
                let row = rows.first { $0.key == key }
                let hidden = key.placement.tier == .showMore
                let onCard = SettingsSearchJoinTests.cardSwitches[key] != nil
                #expect(
                    (row?.anchor.anchor != nil) == (hidden || onCard),
                    Comment(rawValue: key.id)
                )
                let drawer = SettingsCatalog.gapsAndBorders
                    .focusBorderOptions.control.text
                #expect(
                    row?.path
                        == (hidden
                            ? ["Gaps & Borders", drawer]
                            : ["Gaps & Borders"]),
                    Comment(rawValue: key.id)
                )
            }
        }
    }

    /// A control a census row names is refused WITH that row:
    /// `SettingsSearchIndex.build` claims it off every labelled
    /// census row of the area, indexed or not, so a row `indexes`
    /// refuses on this machine — the glass card below macOS 26
    /// — never resurfaces its control as a catalog-only row for
    /// something nothing draws. The live refusal is unreachable
    /// from a 26+ runner, so the clause refuses a row of its own
    /// through the DEBUG door: with the outer-top gap refused,
    /// no row at all lands on `gaps.top`.
    @Test("a refused census row takes its control with it")
    func refusedRowsKeepTheirControls() {
        pinEnglish()
        defer { reset() }
        defer { SettingsSearchIndex.refusedOverride = [] }
        let top = SettingsCatalog.gapsAndBorders.gapsPerEdge
            .children.edgeTop.id
        let before = SettingsSearchIndex.rows(.noDesktops).first {
            $0.anchor.anchor == top
        }
        #expect(before?.key == .gaps(.outerTop))
        SettingsSearchIndex.refusedOverride = [.gaps(.outerTop)]
        let after = SettingsSearchIndex.rows(.noDesktops).filter {
            $0.anchor.anchor == top
        }
        #expect(after.isEmpty, Comment(rawValue: "\(after.map(\.id))"))
        let glassRow = SettingsSearchIndex.rows(.noDesktops).first {
            $0.key == .colours(.liquidGlassMaster)
        }
        #expect((glassRow != nil) == AppBarStyle.glassAvailable)
    }

    /// The bar cards have no drawer since #1517: a bar row with
    /// the same English as the other bar's is at rest on its own
    /// card, and no drawer opens for it.
    @Test("a bar's row lands on its own bar's row")
    func barRowsLandOnTheirOwnBar() {
        pinEnglish()
        defer { reset() }
        let rows = SettingsSearchIndex.rows(.noDesktops)
        let space = rows.first {
            $0.key == .spaceBar(.spaceBarActiveIndicator)
        }
        let app = rows.first {
            $0.key == .appBar(.appBarActiveIndicator)
        }
        // At rest, so each lands on its card, never on a drawer.
        #expect(space != nil)
        #expect(app != nil)
        #expect(space?.anchor.anchor == nil)
        #expect(app?.anchor.anchor == nil)
        for anchor in [space?.anchor.anchor, app?.anchor.anchor] {
            #expect(
                !SettingsCatalog.bars.kiwishelfStyle.shouldExpand(
                    revealing: anchor
                )
            )
        }
    }
}
