import Foundation
import Testing

@testable import KiwiDesk

/// `InterpolatedLabelTests`' floor register, in its own file
/// for the reason `rule-authoring.md` gives for leaving a count
/// beside its register: an author adding a frame has every
/// other frame's count on screen while they do it.
///
/// The assertions, and what this floor can and cannot see, are in
/// `InterpolatedLabelTests.swift`.
extension InterpolatedLabelTests {
    /// Frames already converted, and how many control labels
    /// each interpolates today. A **floor**, and deliberately
    /// not a mirror of the keys: the keys still come only from
    /// the scan, so this cannot name a wrong one — the defect
    /// that killed the first cut.
    /// It exists because `guard-prover` showed the derived scan
    /// alone cannot see a FULL revert. Put the literal label
    /// back and drop the nested `L(` argument, and the label
    /// leaves the derived register with it: the specifier count
    /// and the expected count fall together, every assertion
    /// still passes, and the revert has erased its own evidence.
    /// A floor is the only thing that survives that, because it
    /// is the one number the call site cannot restate.
    /// The `colors.*_off.help` family USED to be absent here,
    /// on the ground that a frame reaching its label through a
    /// property was beyond a source scan. That is no longer true
    /// and the exemption is gone: `SourceScan
    /// .destinationTitleKeys` resolves
    /// `SettingsDestination.<case>.title` out of the switch, so
    /// those seven frames and `layout_defaults.spaces_using.none`
    /// are discovered and floored like any other. What remains
    /// invisible is a label reached through a LOCAL alias — which
    /// is why `ColorsAndGlassHelp` no longer has one.
    /// The four below `track.…` were never #818 conversions —
    /// they already interpolated a label, and the scan found
    /// them. They are listed anyway, because the floor's job is
    /// to notice a frame going back to literal text and that is
    /// worth having wherever it interpolates, not only where a
    /// conversion put it. Two shapes to know when adding one:
    /// `layout.schematic.grid.ax` picks between two labels for
    /// ONE slot with a ternary (so 2).
    /// The eleven from `app_bar.alignment.label.help` on are the
    /// `i18n/terminology-round` batch, less `profiles.current_setup_note`,
    /// retired with its note (#1530). Five of them had ALREADY drifted in a
    /// shipped catalog before the conversion — `es` named the boxed style
    /// "En casillas" against a picker reading "En caja", `it` a colour row
    /// "Elemento sotto il puntatore" against a row reading "Elemento al
    /// passaggio mouse" — which is the strongest evidence this suite's
    /// premise is right rather than tidy. The count here is LABELS, which is
    /// what the scan derives — not the specifier count, which a ternary can
    /// make smaller. The two `*.alignment.label.help` frames briefly spent
    /// `%1$@` twice, and that was backed out: `placeholder_drift` compares a
    /// multiset, so a repeat makes a stylistic second mention mandatory in
    /// every language and fails a translation that pronominalises it;
    /// `gui-strings.md` ▸ Strings bans it.
    static let converted: [String: Int] = [
        "app_rules.float.help": 1,  // the Tile row (#2975)
        // The Starter's refusal names Save as New Profile… (#3644).
        "settings.write_refused_starter": 1,
        // Simple's Spaces pointer and KiwiHub hover name a page by
        // its key (#2737, #2777); the root's name is not a label.
        "simple.spaces.hint": 1,
        "simple.kiwihub.change_help": 1,
        // The state-change toggle names the reflow toggle (#2676).
        "behavior.animations.state_change.help": 1,
        // A full-screen window's spoken status on the Desktops side
        // reuses the Windows side's Full Screen label (#3486).
        "desktop_overview.ax.full_screen": 1,
        // The key panel's Layout Defaults… button (#2229).
        "layout_picker.layout_defaults": 1,
        // The two per-space remote-gate pointers (#841). One
        // control label each — the second specifier is
        // `CrossReferenceRow.linkSlot`, a destination link
        // rather than a control name, so it is not counted here.
        // The Spaces panel's default-arm caption: it names the
        // Layout Defaults pane, which it used to spell as text
        // — every locale then hand-mirrored the pane's name, and
        // the drafting round did exactly that (localization
        // audit, 2026-08-16).
        "spaces.preview.caption_default": 1,
        // The per-Space shortcuts' temporary note names Spaces (#1827).
        "shortcuts.temporary_space.note": 1,
        "scroll_grid.auto_size.xref": 1,
        "track.auto_tracks.xref": 1,
        "space_override.gaps.monocle_maximizes": 1,  // #3123
        "space_override.gaps.monocle_maximizes.xref": 1,
        // The `.gates` twins of the two above. They quoted the
        // same labels as literal text and were invisible to the
        // scan — a fully-quoting frame has no nested `L(` to
        // discover, the blind spot this suite's own header
        // records (re-review, 2026-08-16).
        "scroll_grid.auto_size.gates": 1,
        "track.auto_tracks.gates": 1,
        "layout.schematic.grid.ax": 2,
        "track.new_window_position.help": 4,
        // Monocle's hide-style popover (#881): both option names
        // interpolated from their own keys from the start.
        "monocle.hide_style.help": 2,
        "space_bar.inactive_content.help": 2,  // #1683: its segments
        // #1535: the Space label `?` names both segments.
        "space_bar.item_label.help": 2,
        "space_override.slot_size.help": 4,
        "space_bar.title_cap.front_app_only": 1,
        "lua_editor.adopt_help.body": 1,
        "shortcuts.import.help": 1,
        "kiwishelf.background_fit.boxed_only": 1,
        "kiwishelf.edge.screens_differ.help": 1,  // #3612
        "kiwishelf.edge.pocket.screens_differ.help": 1,
        "kiwishelf.edge.differ_per_screen.help": 2,  // #3612
        "kiwishelf.show.differ_per_screen.help": 2,  // #3517
        "kiwishelf.show.screens_differ.help": 1,  // #3612
        "kiwishelf.edge.screen.absent_name": 1,  // #3612
        "kiwishelf.scope.help": 3,  // #3612
        "kiwishelf.scope.every_screen": 1,  // #3612
        "kiwishelf.show.screen.app_bar.inherit.help": 1,  // #3618
        "kiwishelf.needs_fill_color": 1,  // the Fill (#4152)
        // #3471: the Off pointer names its page; the scan does not
        // read the catalog row it also names.
        "kiwishelf.durations.animations_off.link": 1,
        "space_bar.color.focused_item.help": 2,
        "spaces.delete_confirm.message": 2,
        // The entries below were ALWAYS interpolating and were
        // invisible until the scan learned
        // `SettingsDestination.<case>.title` — they reach a
        // destination title through that property rather than an
        // inline `L(`, which is right: the English is authored
        // once, in the switch. Before the scan could resolve it
        // they had no floor at all, so a revert to literal text
        // would have passed unseen in every one of them.
        // Two, not one: #705 added the name of the block that
        // holds the switch beside the destination, the vague
        // "turn one on" having left the referent to the reader.
        // Its Bars-page twin joins the register for the same
        // change.
        "kiwishelf.icon_source.help": 1,
        "scroll_grid.app_bar_xref_link": 2,
        "colors.border_off.help": 1,
        // #1307: the one Liquid Glass row names the Fill it
        // says tints the glass, rather than quoting the word.
        "colors.liquid_glass.help": 2,
        // The Liquid Glass group's rows and the Fill's help (#2569);
        // the toggle's label comes from the catalog, not an `L()`,
        // so it goes uncounted.
        "kiwishelf.tint_hub_and_plates.help": 1,
        "kiwishelf.fill_fade.help": 2,
        "kiwishelf.color.fill.help": 2,
        // #1310: the focused-item row's link sentence names the
        // row, the picker, its current value and the value to
        // set — four by key; the fifth slot is the link.
        "colors.focused_item_inert.xref": 4,
        // #1310: the unfocused row's link sentence names the row
        // and the Gaps & Borders switch — two by key; the third
        // slot is the link.
        "colors.unfocused_off.xref": 2, "colors.unfocused_off.help": 1,
        // #1679: the shelf border's switch by its key, the Bars
        // title by its destination, the KiwiShelf colors group by
        // its key; the xref's second slot is the link. The
        // border help's place is `colors.colors_and_glass.place`,
        // which names the page by its destination (#2389).
        "colors.kiwishelf_border_off.help": 2,
        "colors.kiwishelf_border_off.xref": 1,
        "kiwishelf.border.help": 2,
        "colors.colors_and_glass.place": 1,
        // #2593: the Colors drawer's summary names KiwiShelf by
        // its key; the group titles come from the catalog,
        // uncounted.
        "colors.colors_drawer.summary": 1,
        "kiwishelf.border_width.border_off": 1,
        "layout_defaults.spaces_using.none": 1,
        // The `i18n/residue-round` batch (#830), in three
        // groups. No count is stated here on purpose: an earlier
        // draft of this comment claimed an arithmetic that did
        // not reconcile with the entries under it (code review,
        // 2026-08-17), which is the branch's own subject arriving
        // in the branch's own test. The entries are the register;
        // `conversionsHold` is what checks them.
        //
        // 1. #830's own table, produced by a detector and
        //    hand-confirmed months earlier. Some of its rows were
        //    already converted by the re-review that filed it, so
        //    it is read as a starting set rather than a register.
        "border.controls.disabled": 1,
        // The update window's key hint names Later by its key
        // (#1542).
        "update.window.keys_hint": 1,
        // The Fit rows' own reason on the Gaps card (#1360).
        "border.fit_gaps.disabled": 1,
        // #1517: the KiwiShelf card's frames, authored
        // interpolating from the start.
        "kiwishelf.alignment.label.help": 2,
        "kiwishelf.edge.label.help": 1,
        "kiwishelf.alignment.note": 2,
        "kiwishelf.background_style.label.help": 2,
        "kiwishelf.background_fit.label.help": 2,
        "kiwishelf.reveal_style.label.help": 5,
        "kiwishelf.reveal_style.grow_boxed": 3,
        "bars.app_bar.shelf_caption": 2,
        "kiwishelf.show.visibility.help": 3,
        // #1799: the floating mark's help names the layout.
        "floating.mark.help": 1,
        "track.auto_tracks.limit_inert": 1,
        "monitors.not_connected.caption": 1,
        "menu.status.config_error.tooltip": 1,
        // #3545: the quick menu's overview row names KiwiHub.
        "menu.desktop_overview_in_kiwihub": 1,
        "border.fit_gaps.action_hint": 1,
        "border.fit_gaps.updated": 1,
        "border.fit_gaps.updated_inactive": 1,
        "footer.save.globals_only": 1,
        // desktops.clear_all.help left the register with
        // #888 — the "Clear all bindings" escape hatch retired
        // along with the separate-Spaces grey it existed for.
        "shortcuts.imported_note": 1,
        "lua_editor.adopt.title": 1,
        "lua_editor.adopt.message_dirty": 1,
        "layout_params.master_orientation.one_master": 1,
        "shortcuts.app_behavior.help": 3,
        // 2. The `**`-marker glossaries. #830 asked that two be
        //    CHECKED rather than swept; the check converted them
        //    and found more of the same family. A bold marker
        //    wrapping a specifier is the frame's punctuation and
        //    the label is the argument, so the shape converts
        //    unchanged. Every `**%n$@**` frame in `en.json` is in
        //    this register — converting some would leave a picker
        //    naming its entries as text beside one that does not.
        "layout_params.split_strategy.help": 2,
        // 3. Found by re-running #830's own detector against
        //    this tree rather than trusting its table. Two are
        //    greyed-section reasons — the class that issue leads
        //    with, and `GapsBordersGateHelp` had THREE of its
        //    four quoting where the table named one. One is a
        //    fourth `border.fit_gaps.*` sibling, left while its
        //    three twins converted. The rest name a control the
        //    sentence sends the reader to find.
        //
        // `shortcuts.row.inherited.axhint` was in group 1 and is
        // deliberately NOT here: its label is not on screen for
        // the row it describes, so the frame stopped naming a
        // control at all. `KeybindingOverrideEnvironment` carries
        // the argument.
        "border.glow_size.disabled": 1,
        // #2797: the card's two rows by their own keys.
        "border.shared.caption": 2,
        "border.fit_gaps.updated_new": 1,
        "sticky.caption": 2,
        "general.login_item.managed_by_service": 1,
        // 4. #1094. The help quoted "Toggle sticky" as literal text
        //    while the label was being reworded, so it would have
        //    named a control no locale has under that name.
        "keybinding.toggle_display_sticky.help": 1,
        // #761, #3089: a bar grey names the segments and layouts.
        "keybinding.toggle_space_bar.inert_link": 2,
        "shortcuts.tiling_off.bars_link": 2, "space_override.inherits_page": 1,
        "kiwishelf.show.space_bar.beside_always": 1,
        "kiwishelf.show.app_bar.beside_always": 1,
        "space_bar.show_front_app.caption": 1,
        "kiwishelf.background_fit.needs_plain": 2,  // #4152
        "kiwishelf.show.pocket.beside_always": 2,  // #2978
        "kiwishelf.show.monocle.maximizes_link": 1,  // #2976
        "layout_defaults.maximize.show_bars.help": 2,
        "layout_defaults.maximize.show_bars.nothing_shows": 2,
        "monocle.maximize_windows.bars_link_title": 1,  // #3346
        "keybinding.toggle_app_bar.inert_link": 4,
        // 5. #1241, #1609. The ladder lives in the Which profile
        //    loads card's one `?`, where it names the card
        //    that sets the binding — the interpolated title is also
        //    what anchors "Desktop" to macOS for a reader who
        //    has not met the word yet.
        "profiles.which_loads.help": 1,
        // #3644: the Your profiles empty state names Save as New
        //    Profile…, the footer's own label.
        "profiles.saved.empty_own": 1,
        // 6. #1114. The macOS Desktops section's `?` names
        //    the card that binds a profile to a Desktop — the
        //    same card as the entry above, reached from the
        //    other end of the app.
        "shortcuts.desktops.help": 1,
        // #2460, #3433. The switch's `?` names the Go to Desktop
        //    row by its label key.
        "shortcuts.base.help": 1,
        // #1393: an unreadable profile's line names the Profiles
        // destination; the copy's grey reason names Save.
        "app_rules.reach.unreadable": 1,
        "footer.save_copy.reach_blocked": 1,
        // A draft whose page moved names Revert.
        "profiles.page_moved": 1,
        "profiles.page_moved.unnamed": 1,
        "profiles.page_gone": 1,
        // A Lua buffer whose file moved names Revert (#2206).
        "lua_editor.changed_on_disk": 1,
        // So does one whose init.lua changed owner (#2183).
        "profiles.owner_moved": 1,
        // The Track drawer's `?` (#1440): names the Layout
        // Defaults pane where the layout is tuned.
        "shortcuts.tracks.help": 1,
        "shortcuts.focus_wrap.help": 3,  // the row layouts (#3755)
        // The Mac Checklist (#1365): authored interpolating from
        // the start. Two captions name Open or Focus; the Dock
        // habit names the Space Bar too; the big-windows habit
        // names both layouts, its link slot uncounted as above;
        // the tour's footnote names its own button and the card.
        "mac_checklist.switch_on_activate.caption": 1,
        "mac_checklist.habit.hide.caption": 1,
        "mac_checklist.habit.big_windows.caption": 2,
        "mac_checklist.habit.dock.caption": 2,
        "onboarding.ready.checklist_footnote": 2,
        // The tour's Spaces step names the window and the pane a
        // layout is changed in, as a breadcrumb (#1534).
        "onboarding.starter_spaces.layouts_differ": 2,
        "onboarding.start_with.open_rules": 1,
        "onboarding.grant.override.step.open": 1,  // the pane (#3929)
        // The looks step's draft caption names the save pill's two
        // buttons; its hint Settings and the Looks pane (#1720).
        // The shared look's breadcrumb (#1752): the Looks page's title,
        // the card's being read from the catalog, so uncounted.
        "looks.shared.xref_link": 1,
        "onboarding.looks.draft_pending": 2,
        "onboarding.looks.wallpaper.warning": 2,  // Revert (#4115)
        "onboarding.looks.wallpaper.warning_own": 1,
        "onboarding.bars.draft_pending": 2,
        "onboarding.bars.hint": 2,
        "onboarding.switcher.hint": 2,
        "onboarding.looks.hint_ai": 2,
        // The Float and Space cards' `?` name their value (#1608, #3341).
        "app_rules.section.help.titles": 1,
        "app_rules.space_list.help.titles": 1,
        // Automatic floating's `?` points at Tile instead (#2486).
        "app_rules.auto_float.help": 1,
        // The front-app indicator row (#1856): its `?` names the row
        // Automatic follows, its hover reason the segment's switch.
        "space_bar.color.focused_highlight.help": 1,
        "colors.front_app_off.help": 2,
        "shortcuts.layer_reach.locked_help": 1,  // Delete layer (#2022)
        "kiwivision.xref_link": 1,  // Shortcuts ▸ Focus (#2103)
        "kiwihub.sides.shortcuts_link": 1,  // Shortcuts ▸ … (#4166)
        // Maximize's links and its `?` (#3062).
        "layout_defaults.maximize.xref_link": 1,
        "shortcuts.maximize.xref_link": 1,
        "layout_defaults.maximize.caption.help": 1,
        "kiwivision.lens.chord_elsewhere": 1,  // Shortcuts (#2103)
        "ai.setup.claude_desktop.failed": 1,  // Copy Setup Prompt
        "looks.link_library": 1,  // names My looks (#1740)
        "looks.wallpaper.copy_message": 1,  // names My looks (#3925)
        "new_screen_setup.help.first_time": 2,  // Settings ▸ Screens
        "new_screen_setup.caption.known": 2,  // (#3648, #3644)
    ]
}
