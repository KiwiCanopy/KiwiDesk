import CoreGraphics
import Foundation

/// Default profile generator for fresh installs and Starter presets
/// (#678 Phase 4 pass 11, turn 15b, #466, `docs/design-decisions.md`,
/// `.claude/rules/parity-tests.md`).
public enum StarterSetup {
    /// Canonical profile name string (#485).
    public static let name = "Starter"

    /// Nominal desktop size used for headless or display-less environments.
    static let nominalDesktop = CGSize(width: 2560, height: 1440)

    /// Ensures at least one display size is present.
    static func floored(_ sizes: [CGSize]) -> [CGSize] {
        sizes.isEmpty ? [nominalDesktop] : sizes
    }

    /// Screen sizes in positional display order.
    public static func sizes(
        displays: [Display],
        mainID: DisplayID?
    ) -> [CGSize] {
        floored(
            PositionalDisplays.ordered(displays, mainID: mainID)
                .map(\.frame.size)
        )
    }

    /// Space slot description with assigned display index and layout mode.
    struct Slot: Equatable {
        let number: Int
        let screen: Int
        let mode: LayoutMode
    }

    /// THE one walk (review 2026-08-11): space numbering was once
    /// written twice, and the two had to agree or a space took its
    /// mode from one screen and its pin from another, silently.
    /// Every map below derives from this.
    static func slots(_ sizes: [CGSize]) -> [Slot] {
        var slots: [Slot] = []
        var number = 1
        let blocks = StarterAllocation.modes(sizes: floored(sizes))
        for (screen, modes) in blocks.enumerated() {
            for mode in modes {
                slots.append(
                    Slot(number: number, screen: screen, mode: mode)
                )
                number += 1
            }
        }
        return slots
    }

    /// Total spaces for these screens.
    public static func spaceCount(sizes: [CGSize]) -> Int {
        slots(sizes).count
    }

    /// List of space IDs in positional order.
    public static func spaces(sizes: [CGSize]) -> [SpaceID] {
        (1...max(1, spaceCount(sizes: sizes))).map { SpaceID($0) }
    }

    /// A mode for EVERY space, never a sparse diff against the
    /// fallback: each layout was chosen for its screen, so a
    /// changed global fallback must not silently move one.
    public static func spaceModes(
        sizes: [CGSize]
    ) -> [SpaceID: LayoutMode] {
        var modes: [SpaceID: LayoutMode] = [:]
        for slot in slots(sizes) {
            modes[SpaceID(slot.number)] = slot.mode
        }
        return modes
    }

    /// Positional secondary screen assignment (unlisted ⇒ main).
    /// Not re-derivable by arithmetic — the blocks are unequal, so
    /// there is no `(n - 1) / 5`; anything needing a space's
    /// screen reads this map.
    public static func spaceScreens(
        sizes: [CGSize]
    ) -> [SpaceID: Int] {
        var screens: [SpaceID: Int] = [:]
        for slot in slots(sizes) where slot.screen >= 1 {
            screens[SpaceID(slot.number)] = slot.screen
        }
        return screens
    }

    /// The class of the screen each layout is tuned for (#1662):
    /// its first slot in position order, a forced repeat taking the
    /// earlier screen's tuning — except Scrolling, `scrollingHost`.
    static func hosts(_ sizes: [CGSize]) -> [LayoutMode: ScreenClass] {
        let sizes = floored(sizes)
        var hosts = firstHosts(of: slots(sizes), sizes: sizes)
        hosts[.scrolling] = scrollingHost(sizes)
        return hosts
    }

    /// Each layout's host by its first slot in position order,
    /// Scrolling included — a preset's whole rule (#1663).
    private static func firstHosts(
        of slots: [Slot],
        sizes: [CGSize]
    ) -> [LayoutMode: ScreenClass] {
        var hosts: [LayoutMode: ScreenClass] = [:]
        for slot in slots where hosts[slot.mode] == nil {
            hosts[slot.mode] = ScreenClass.of(sizes[slot.screen])
        }
        return hosts
    }

    /// Scrolling leads several screens and can be forced onto the
    /// narrowest as a repeat, so it is tuned for the widest screen
    /// that LEADS it — the ultrawide wherever one is connected —
    /// ties broken by the allocator's own `fillOrder`.
    static func scrollingHost(_ sizes: [CGSize]) -> ScreenClass? {
        let sizes = floored(sizes)
        var leads: [Int: LayoutMode] = [:]
        for slot in slots(sizes) where leads[slot.screen] == nil {
            leads[slot.screen] = slot.mode
        }
        return StarterAllocation.fillOrder(widths: sizes.map(\.width))
            .first { leads[$0] == .scrolling }
            .map { ScreenClass.of(sizes[$0]) }
    }

    /// The starter's only per-space overrides (#1662): a Scrolling
    /// Space on a screen facing the other way from the one that
    /// tunes Scrolling takes that screen's direction.
    static func scrollingOverrides(
        _ sizes: [CGSize]
    ) -> [SpaceID: ScrollingOverride] {
        let sizes = floored(sizes)
        return scrollingOverrides(
            of: slots(sizes),
            sizes: sizes,
            hosts: hosts(sizes)
        )
    }

    private static func scrollingOverrides(
        of slots: [Slot],
        sizes: [CGSize],
        hosts: [LayoutMode: ScreenClass]
    ) -> [SpaceID: ScrollingOverride] {
        let tuned = StarterTuning.scrollingOrientation(
            for: hosts[.scrolling] ?? ScreenClass.of(sizes[0])
        )
        var overrides: [SpaceID: ScrollingOverride] = [:]
        for slot in slots where slot.mode == .scrolling {
            let own = StarterTuning.scrollingOrientation(
                for: ScreenClass.of(sizes[slot.screen])
            )
            guard own != tuned else { continue }
            var direction = ScrollingOverride()
            direction.orientation = own
            overrides[SpaceID(slot.number)] = direction
        }
        return overrides
    }

    /// The tuning for these screens, overrides included.
    static func settings(sizes: [CGSize]) -> TilingSettings {
        let sizes = floored(sizes)
        var settings = settings(
            slots: slots(sizes),
            sizes: sizes,
            hosts: hosts(sizes)
        )
        settings.appBarStyle.setEdge(appBarEdge)
        settings.restPocketWithTheSpaceBar()
        settings.spaceBarStyle.visibility = barVisibility
        settings.monocle.appBar.visibility = barVisibility
        settings.scrolling.appBar.visibility = barVisibility
        if sizes[0].height < compactMainHeight {
            settings.kiwishelf.thickness = compactThickness
        }
        settings.wearBundledPaint()
        return settings
    }

    /// The starter's App Bar edge — the dock under a top Space Bar
    /// — which Glass also carries; a preset keeps the type
    /// default `.top`, so no stored profile moves (#1528).
    public static let appBarEdge = AppBarEdge.bottom

    /// The starter's bars (#761): Auto, which the tour's bars step
    /// explains and lets the user change (#2515). Starter-only,
    /// like `appBarEdge` — the type default stays `always`.
    public static let barVisibility = ShelfVisibility.auto

    /// A MAIN screen whose full frame (not visible) height is under
    /// this (pt) gets `compactThickness` on every screen's shelf
    /// (#1952): the 13" and 14" MacBook
    /// defaults (900, 956, 982) fall under it, the 16" (1117)
    /// does not. Starter-only, like `appBarEdge`, so Glass and the
    /// first-run profile carry it and no preset does.
    static let compactMainHeight: CGFloat = 1000
    /// The shelf depth (pt) under `compactMainHeight` (#1952); the
    /// glyph and font sizes follow it while automatic.
    static let compactThickness: CGFloat = 32

    /// Every shelf depth a look derived for some screen may carry, as a
    /// look stores it (`OwnWallpaperCopyTests`).
    static let thicknesses = [KiwiShelf().thickness, compactThickness]
        .map { JSONValue.number(Double($0)) }

    /// A preset's shape tuning: `slots` is its plan on `sizes`,
    /// each layout hosted by its first slot (#1663). `sizes` is
    /// non-empty and covers every slot's screen; `main` indexes the
    /// main screen in it, which a width-first plan may not lead
    /// (#3294).
    static func presetSettings(
        slots: [Slot],
        sizes: [CGSize],
        main: Int
    ) -> TilingSettings {
        settings(
            slots: slots,
            sizes: sizes,
            hosts: firstHosts(of: slots, sizes: sizes),
            main: main
        )
    }

    /// The one door to `StarterTuning`, the starter's and every
    /// preset's; each entry above picks its host rule.
    private static func settings(
        slots: [Slot],
        sizes: [CGSize],
        hosts: [LayoutMode: ScreenClass],
        main: Int = 0
    ) -> TilingSettings {
        var settings = StarterTuning.settings(
            mainShape: ScreenClass.of(sizes[main]),
            hosts: hosts
        )
        settings.minWindowSizes = StarterTuning.minWindowSizes(
            main: sizes[main]
        )
        settings.scrolling.override = scrollingOverrides(
            of: slots,
            sizes: sizes,
            hosts: hosts
        )
        return settings
    }

    /// Starter setup packaged as a `StandardLayout` model.
    public static func standardLayout(
        sizes: [CGSize]
    ) -> StandardLayout {
        let sizes = floored(sizes)
        var layout = StandardLayout(
            name: name,
            screenCount: sizes.count,
            spaceCount: spaceCount(sizes: sizes),
            spaceModes: spaceModes(sizes: sizes),
            spaceScreens: spaceScreens(sizes: sizes),
            isStandard: false,
            tuning: .resolved(settings(sizes: sizes))
        )
        layout.starterTitle = StarterTitle(sizes: sizes)
        return layout
    }

    /// Constructs standard layout from live display collection.
    public static func standardLayout(
        displays: [Display],
        mainID: DisplayID?
    ) -> StandardLayout {
        standardLayout(
            sizes: sizes(displays: displays, mainID: mainID)
        )
    }
}
