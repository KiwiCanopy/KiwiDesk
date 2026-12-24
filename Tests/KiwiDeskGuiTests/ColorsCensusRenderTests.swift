import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// Looks & Animations renders FROM the census (#678 Phase 3,
/// #2389): the census owns placement, `ColorsRowOrder` owns
/// display order. These pin the two together — every
/// `.coloursAndMotion` census key appears in exactly the order
/// list its placement names, so a census row added, retiered or
/// moved without a renderer update is a red test, not a silently
/// missing control. One row draws in another container's list:
/// the Fill keeps `.kiwishelf`, which owns its colour membership
/// and spares it the `.glass` gate, while it draws in the Liquid
/// Glass group (#2593). Such a row is pinned apart by key; a
/// further one owes the same reason.
///
/// Set equality, not sequence: ORDER is the renderer's to own and
/// is deliberately not pinned here, exactly as in
/// `BarsCensusRenderTests`.
@Suite("Colours render ↔ census parity")
struct ColorsCensusRenderTests {
    private func censusRows(
        _ area: SettingsArea,
        _ container: SettingsContainer,
        _ tier: SettingTier
    ) -> Set<SettingKey> {
        Set(
            SettingKey.allCases.filter {
                $0.placement.area == area
                    && $0.placement.container == container
                    && $0.placement.tier == tier
            }
        )
    }

    private func pin(
        _ rendered: [SettingKey],
        _ area: SettingsArea,
        _ container: SettingsContainer,
        _ tier: SettingTier,
        _ what: Comment
    ) {
        #expect(
            Set(rendered) == censusRows(area, container, tier),
            what
        )
        #expect(rendered.count == Set(rendered).count, what)
    }

    // MARK: - Colours & Animations

    /// The palette drawer's rows, hand-listed on purpose: a tile
    /// grid, a link under one tile, a trailing add-tile and a header
    /// button are four shapes with no order list behind them, and an
    /// action added to the census with no affordance would otherwise
    /// ship invisible. The per-palette menu is the fifth, and its
    /// own list is the renderer's.
    @Test("the palette drawer's actions are the census's")
    func palettesDrawer() {
        pin(
            [
                .colours(.paletteApply),
                .colours(.paletteNeonGlowHint),
                .colours(.paletteSave),
                .colours(.paletteImport),
            ] + ColorsRowOrder.palettesContextMenu,
            .coloursAndMotion,
            .palettes,
            .showMore,
            "palette drawer"
        )
        #expect(censusRows(.coloursAndMotion, .palettes, .atRest).isEmpty)
    }

    /// The look shelf's at-rest half, hand-listed for the palette
    /// drawer's reason (#1684): a tile grid, the "Keep previous
    /// colors" row a click surfaces (#1752), a trailing add-tile and
    /// the header's buttons, the gallery's doors among them (#1740).
    @Test("the look shelf's at-rest actions are the census's")
    func looksAtRest() {
        #expect(
            censusRows(.coloursAndMotion, .looks, .atRest)
                == [
                    .colours(.lookApply),
                    .colours(.lookKeepPreviousColors),
                    .colours(.lookAppliesTo),
                    .colours(.lookSave),
                    .colours(.lookBrowse),
                    .colours(.lookImport),
                    .colours(.lookShare),
                ]
        )
    }

    /// Saved and shipped tiles share the wallpaper items; Use Look's
    /// Own Wallpaper is the shipped ones' alone (#3925).
    @Test("the looks' context menus are the census's show-more set")
    func looksContextMenu() {
        pin(
            ColorsRowOrder.looksContextMenu
                + ColorsRowOrder.bundledLooksContextMenu.filter {
                    !ColorsRowOrder.looksContextMenu.contains($0)
                },
            .coloursAndMotion,
            .looks,
            .showMore,
            "look context menu"
        )
    }

    @Test("the Motion card's two tiers are the census's")
    func motionTiers() {
        pin(
            ColorsRowOrder.motionAtRest,
            .coloursAndMotion,
            .motion,
            .atRest,
            "motion at rest"
        )
        pin(
            ColorsRowOrder.motionMore,
            .coloursAndMotion,
            .motion,
            .showMore,
            "motion drawer"
        )
    }

    /// The Space switch card is one tier, apart from Motion (#3218).
    @Test("the Space switch card's rows are the census's")
    func spaceSwitchTier() {
        pin(
            ColorsRowOrder.spaceSwitch,
            .coloursAndMotion,
            .spaceSwitch,
            .atRest,
            "space switch"
        )
    }

    /// The area's greying container gates are exactly the two OS
    /// accessibility flags — the Motion card under Reduce Motion,
    /// the Liquid Glass card under Reduce transparency (#1418) —
    /// each read from `@Environment` at its card and pinned by
    /// its dim and anchor needles (gui.md). DERIVED over the
    /// area's containers, so a third gated container reds here
    /// until it joins both needles. The glass row's own gate
    /// stays the pre-26 HIDE, which greys nothing.
    @Test("the accessibility greys are the area's only container gates")
    func accessibilityGreysAreContainerGates() {
        let gated = Dictionary(
            uniqueKeysWithValues: containers(of: .coloursAndMotion)
                .compactMap { container in
                    container.gate.map { (container, $0) }
                }
        )
        #expect(
            gated == [
                .motion: .runtime(.reduceMotion),
                .glass: .runtime(.reduceTransparency),
            ]
        )
        #expect(SettingRuntimeGate.reduceTransparency.greys)
        #expect(!SettingRuntimeGate.liquidGlassUnavailable.greys)
    }

    /// The area's render knows exactly its containers — the
    /// Look card first since #4152, Colors & glass' five
    /// groups since #2389; another would mount nowhere, so it
    /// must fail loud here rather than ship an unreachable row.
    @Test("Looks & Animations holds its containers")
    func coloursAndMotionContainers() {
        #expect(
            containers(of: .coloursAndMotion)
                == [
                    .looks, .palettes, .glass, .accent,
                    .secondAccent, .kiwishelf, .windowMarks, .motion,
                    .spaceSwitch,
                ]
        )
    }

    // MARK: - Colors & glass

    /// The Liquid Glass group is at rest, the Fill leading the
    /// rows it greys (#2593); every other colour sits behind the
    /// section's one drawer (#2389), and none behind a second:
    /// since #1857 the colours are a browse that hides nothing
    /// once open.
    @Test("each Colors & glass group's rows are the census's")
    func colorsAndGlassGroups() {
        let fill = SettingKey.kiwishelf(.fillColor)
        pin(
            ColorsRowOrder.glassRows.filter { $0 != fill },
            .coloursAndMotion,
            .glass,
            .atRest,
            "glass"
        )
        pin(
            [fill],
            .coloursAndMotion,
            .kiwishelf,
            .atRest,
            "the Fill"
        )
        #expect(ColorsRowOrder.glassRows.contains(fill))
        // Each role group draws its colour above its rows.
        pin(
            [ColorRole.accent.paint] + ColorsRowOrder.accentRows,
            .coloursAndMotion,
            .accent,
            .showMore,
            "accent"
        )
        pin(
            [ColorRole.secondAccent.paint]
                + ColorsRowOrder.secondAccentRows,
            .coloursAndMotion,
            .secondAccent,
            .showMore,
            "second accent"
        )
        pin(
            ColorsRowOrder.kiwishelfColorRows,
            .coloursAndMotion,
            .kiwishelf,
            .showMore,
            "shelf inks"
        )
        pin(
            ColorsRowOrder.windowMarksRows,
            .coloursAndMotion,
            .windowMarks,
            .showMore,
            "window marks"
        )
        let section = SettingsContainer.colourGroups.union([.glass])
        let rendered = Set(
            ColorsRowOrder.glassRows
                + [ColorRole.accent.paint] + ColorsRowOrder.accentRows
                + [ColorRole.secondAccent.paint]
                + ColorsRowOrder.secondAccentRows
                + ColorsRowOrder.kiwishelfColorRows
                + ColorsRowOrder.windowMarksRows
        )
        #expect(
            SettingKey.allCases.filter {
                $0.placement.area == .coloursAndMotion
                    && $0.placement.container.map(section.contains)
                        == true
                    && !rendered.contains($0)
            }
            .isEmpty
        )
    }

    /// The two role groups are the colour-vision pair, one half in
    /// each group (#1857): side by side, the colours that must stay
    /// apart are read together. The pair split onto one side, or
    /// moved off the page's top, reds.
    @Test("each role group holds one half of the pair")
    func roleGroupsSplitThePairs() {
        let accent = ColorsRowOrder.accentRows
        let second = ColorsRowOrder.secondAccentRows
        #expect(accent.contains(.kiwishelf(.activeItemColor)))
        #expect(second.contains(.spaceBar(.spaceBarFocusedItemColor)))
        // Each group leads with the colour its pair is anchored on.
        #expect(accent.first == ColorRole.accent.anchor)
        #expect(second.first == ColorRole.secondAccent.anchor)
    }

    private func containers(
        of area: SettingsArea
    ) -> Set<SettingsContainer> {
        Set(
            SettingKey.allCases
                .filter { $0.placement.area == area }
                .compactMap { $0.placement.container }
        )
    }
}
