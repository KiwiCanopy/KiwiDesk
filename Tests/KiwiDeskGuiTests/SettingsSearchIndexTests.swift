import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The static index's membership and shape (#678 turn 11, spec
/// 11a): one row per GUI-surfaced census setting, the
/// catalog-only anchor rows derived rather than listed, and the
/// match path clean of everything enrichment is allowed to
/// touch. English pinned per body (#90 convention).
@Suite("Settings search index", .serialized)
@MainActor
struct SettingsSearchIndexTests {
    private func pinEnglish() {
        LocalizationManager.shared.select("en")
    }

    private func reset() {
        LocalizationManager.shared.select(nil)
    }

    /// Totality, both directions: every census key the
    /// membership predicate admits has EXACTLY one row, and
    /// every key it excludes has none. The excluded set is
    /// derived (`indexes`), so this cannot drift into a
    /// hand-kept list — what it pins is that the built index
    /// agrees with the predicate, i.e. no key is dropped or
    /// doubled on the way through `build()`.
    @Test("every admitted census key has exactly one row")
    func indexTotality() {
        pinEnglish()
        defer { reset() }
        let rows = SettingsSearchIndex.rows(.noDesktops)
        let byKey = Dictionary(
            grouping: rows.compactMap(\.key),
            by: { $0 }
        )
        for key in SettingKey.allCases {
            let count = byKey[key]?.count ?? 0
            if SettingsSearchIndex.indexes(key, reach: .noDesktops) {
                #expect(
                    count == 1,
                    "\(key.id): \(count) rows"
                )
            } else {
                #expect(
                    count == 0,
                    "\(key.id) is excluded but indexed"
                )
            }
        }
    }

    /// The tier line: no row for tiers with no Settings surface.
    @Test("lua-only and internal tiers are never indexed")
    func surfacelessTiersExcluded() {
        pinEnglish()
        defer { reset() }
        for row in SettingsSearchIndex.rows(.noDesktops) {
            guard let key = row.key else { continue }
            #expect(
                SettingsSearchIndex.indexedTiers.contains(
                    key.placement.tier
                ),
                Comment(rawValue: key.id)
            )
        }
    }

    /// A `.dynamic`-labelled key composes its text per instance,
    /// so it cannot be a static row — and its exclusion is the
    /// predicate's, derived from the census, never a skipped
    /// branch in the builder.
    @Test("dynamic-labelled keys are excluded by the predicate")
    func dynamicLabelsExcluded() {
        for key in SettingKey.allCases
        where key.text.label == .dynamic {
            #expect(
                !SettingsSearchIndex.indexes(key, reach: .noDesktops),
                Comment(rawValue: key.id)
            )
        }
    }

    /// Overrides are reachable as LINKS, never as results (spec
    /// item 11): a per-space key — `[space]` in its census id —
    /// is an instance of a setting, and its editor is the
    /// per-space popover no reveal can open, so a result for
    /// one strands the user in an area where the label appears
    /// nowhere (owner, 2026-08-10).
    @Test("per-space instance keys are excluded")
    func perSpaceKeysExcluded() {
        let instanced = SettingKey.allCases.filter {
            $0.id.contains("[space]")
        }
        #expect(!instanced.isEmpty)
        for key in instanced {
            #expect(
                !SettingsSearchIndex.indexes(key, reach: .noDesktops),
                Comment(rawValue: key.id)
            )
        }
    }

    /// Search must not return a row that cannot exist on this
    /// machine (#390): the Liquid Glass rows follow the SAME
    /// predicate the renderer hides them by. Asserted through
    /// the predicate so the test states the rule on every
    /// macOS — on 26+ the rows exist, below they do not.
    @Test("platform-hidden rows follow the renderer's predicate")
    func liquidGlassRowsFollowAvailability() {
        pinEnglish()
        defer { reset() }
        let gated = SettingKey.allCases.filter {
            $0.placement.gate?.runtimeConditions
                .contains(.liquidGlassUnavailable) ?? false
        }
        #expect(!gated.isEmpty)
        let indexed = Set(
            SettingsSearchIndex.rows(.noDesktops).compactMap(\.key)
        )
        for key in gated {
            #expect(
                indexed.contains(key)
                    == AppBarStyle.glassAvailable,
                Comment(rawValue: key.id)
            )
        }
    }

    /// No control is a search row twice, however it is declared:
    /// a census row that landed on a catalog control claims that
    /// control's id, and the extras are exactly the unclaimed
    /// remainder.
    @Test("no anchor id appears twice in one destination")
    func anchorsUniquePerDestination() {
        pinEnglish()
        defer { reset() }
        let rows = SettingsSearchIndex.rows(.noDesktops)
        for destination in SettingsDestination.allCases {
            let anchors = rows.filter {
                $0.destination == destination
            }
            .compactMap(\.anchor.anchor)
            #expect(
                anchors.count == Set(anchors).count,
                "\(destination)"
            )
        }
    }

    /// The census↔catalog label-key join, held by exact
    /// per-destination COUNTS (the three catalog guards'
    /// pattern): a label-key rename on either side silently
    /// strips a census row's scroll anchor — the hit still
    /// opens the destination, the control resurfaces as a
    /// duplicate extras row, and nothing else here can see it
    /// (architect review 2026-08-10). What remains anchor-less
    /// is ruled rather than pending: #277 filled every drawer
    /// and stated its residue (the at-rest rows, Advanced
    /// Colours, the shared-key drag rows, the palette menu), so
    /// a count moves with the reason stated, never with a
    /// floor. Stated residue: a
    /// count cannot see MEMBERSHIP, so an equal-count swap
    /// inside one destination (row A loses its anchor in the
    /// change that gives row B one) passes — granularity, not
    /// coverage.
    @Test("anchor-less census counts match the pinned table")
    func unanchoredCountsArePinned() {
        pinEnglish()
        defer { reset() }
        // The two liquid-glass keys are excluded before
        // counting: they are anchor-less too, but whether they
        // are INDEXED follows `AppBarStyle.glassAvailable`, so
        // counting them would pin this host's macOS answer
        // (`liquidGlassRowsFollowAvailability` owns that axis).
        let anchorless = SettingsSearchIndex.rows(.noDesktops)
            .filter { $0.key != nil && $0.anchor.anchor == nil }
            .filter {
                !($0.key?.placement.gate?.runtimeConditions
                    .contains(.liquidGlassUnavailable) ?? false)
            }
        let counts = Dictionary(
            grouping: anchorless,
            by: \.destination
        )
        .mapValues(\.count)
        #expect(
            counts == [
                .spaces: 2,
                // 33: #2493's three wrap rows, #2976's Maximize; 32
                // since #3238 sent Scroll duration to Lua.
                .layoutDefaults: 32,
                .screens: 4,
                // 18 since #1473: the focus border's four rows,
                // the fit-gaps spacing and the sticky mark are
                // `.atRest` in the census, as they render, so
                // the #277 anchors they carried for a day are
                // gone (the sticky reach row is bridge-gated and
                // unindexed here); 19 with #1799's mark; 15 since
                // #2797 retired the four drag Border/Fill rows.
                // 10 since #4152: the four focus border options
                // sit behind the card's drawer, and its switch is
                // labelled by the card's title, so lands on it.
                // #4608's two following boxes, at rest, replace the
                // two fit-gaps rows.
                .gapsAndBorders: 10,
                // The bar cards' open rows are anchor-less by the
                // #277 ruling (#1517); 19 by #1535, #1689, #1683
                // and #1725, 13 since #2507: Fine-tuning's four
                // rows, and Order and Minimum in Style, anchor in
                // drawers; 14 with #4230's lineup switch.
                .bars: 14,
                // 7 since #277: the Animations drawer's five
                // rows gained anchors; the palette shelf's three
                // context-menu actions have no rendered row to
                // anchor and stay anchor-less by ruling.
                // 8: #1644's Sheen row; 13 since #1684: the look
                // shelf's five labelled actions; 14 and 15 since
                // #1752: "Keep previous colors" and "Applies to";
                // 17: #2143's picker and duration, at rest; 15
                // since #2228 took both out. 14 since #2389: the
                // Sheen row sits in the shut Colors & glass
                // section, so it carries an anchor. 16 since
                // #2593: the Sheen and the Fill at rest again.
                // 18 since #1740: the gallery's two header doors.
                // 19: "Tint KiwiHub and plates" lost its Liquid
                // Glass gate (#2569 ▸ amendment), so it counts.
                // 22: #3478's three wallpaper actions; 23: #3925's
                // Copy with Look's Own Wallpaper.
                // 15 since #4152 lane 4: the palettes' six rows and
                // the Animate windows master sit in drawers, and the
                // Shared look row takes its own control's key.
                .looks: 15,
                // 6: `(action) presets.layouts` joined anchor-less
                // in #859 — the preset card's preview opener. This
                // count RISING is the unusual direction the
                // docstring above warns about, and the reason is
                // that a new census row landed rather than a
                // catalog anchor going missing. 7 since #1530:
                // `(action) profiles.sets.add`, the screen-setup
                // `+` on every profile row — a new census row.
                // 5 since #3294: the preset card's Apply and its
                // preview opener left with the Presets section.
                // 6 since #3644: the Built-in card's Starter Load;
                // 7 since #3754: its Restore beside it.
                .profiles: 7,
                // 13: `keybinding.open_settings` joined
                // anchor-less (#678 item 18 — the bindable
                // "Open Settings" row has no #277 catalog
                // anchor yet), and `(action)
                // shortcuts.restore_defaults` joined the same
                // way in #1116 — a new census row landing,
                // not an anchor going missing.
                // 12 since #1255 — the same row leaving.
                // 10 since #277: the two General rows' anchors,
                // kept under Open applications (#1520); 11, #2022; 12, #1655.
                // 13 since #2103: Toggle KiwiVision, at rest.
                // 14 #2460: Shortcuts use; 15 #2303; 17 #761's bar rows.
                // 18 #2448: Maximize. 19 #2493: Wrap focus.
                // 16 #2654: in cards. 17 #2675. 18 #2974. 19 #3008.
                // 22 #3089: the three Tiling off rows, at rest.
                // 24 #3515: Undo and Redo layout change, at rest.
                // 25 #4234: Make a new lineup, at rest.
                // 24 #4367: Import from init.lua is gone.
                // 25 #4530: Make a new Space, at rest.
                // 26 #4530: Go to temporary Space, at rest.
                .shortcuts: 26,
                // 4 since #1022: the one `app_rules.add_rule`
                // action became two, one picker per rule, because
                // a row can no longer be a no-op — a new census
                // row landing; 7 since #2173's card. 4 since #4152:
                // the Tile list and its add sit behind the card's
                // Tile instead drawer, and its switch lands on it.
                .appRules: 4,
                // 3 since #1250: the eight Advanced rows gained
                // their catalog anchors so a hit opens the
                // drawer; language, appearance and the login
                // item stay anchor-less. 4 since #1542: the
                // automatic-install row — a new census row. 6
                // since #1741: the alert sound and the pile
                // depth; 8: #2324's two rows; 7: #3088's anchor.
                .general: 7,
            ]
        )
    }

    /// The catalog-only anchor rows exist — the mode tabs at
    /// least, which the census structurally cannot carry.
    @Test("mode tabs survive as catalog-only rows")
    func modeTabsIndexed() {
        pinEnglish()
        defer { reset() }
        let tabAnchors = SettingsSearchIndex.rows(.noDesktops)
            .filter { $0.key == nil }
            .compactMap(\.anchor.anchor)
        for mode in LayoutMode.placementTabs {
            #expect(
                tabAnchors.contains(
                    "layout_mode/\(mode.rawValue)"
                ),
                Comment(rawValue: mode.rawValue)
            )
        }
    }

    /// Every synonym belongs to a key the index carries — an
    /// entry for a key the predicate excludes is dead vocabulary
    /// nothing can ever match.
    @Test("synonyms only decorate indexed keys")
    func synonymsAreLive() {
        pinEnglish()
        defer { reset() }
        for key in SettingKey.allCases
        where !SettingsSearchSynonyms.terms(for: key).isEmpty {
            #expect(
                SettingsSearchIndex.indexes(key, reach: .noDesktops),
                Comment(rawValue: key.id)
            )
        }
    }

    /// The enrichment read the shell hands the rows: with the
    /// draft on both sides, the readout's "new" column IS the
    /// current value — pinned here so the search value can never
    /// disagree with the diff narration for the same key.
    @Test("equal-config readout narrates the current value")
    func enrichmentReadsCurrentValue() {
        pinEnglish()
        defer { reset() }
        let config = GuiConfig()
        let row = SettingsValueReadout.rows(
            for: .gaps(.outer),
            old: config,
            new: config
        ).first
        #expect(row?.newValue != nil)
        #expect(row?.newValue == row?.oldValue)
    }
}
