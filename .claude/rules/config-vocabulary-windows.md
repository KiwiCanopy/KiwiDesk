---
paths:
  - "Sources/KiwiDeskCore/Borders/**"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Layouts/CellPlates*.swift"
  - "Sources/KiwiDeskCore/Layouts/RunZone*.swift"
  - "Sources/KiwiDeskCore/Models/RunSize*.swift"
  - "Sources/KiwiDeskCore/Models/Space+Sizing*.swift"
  - "Sources/KiwiDeskCore/Tiling/Drag*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Commands/PocketRefusal*.swift"
  - "Sources/KiwiDeskCore/Commands/ResizeRefusal*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResetLayoutSizing*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+BorderCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DragCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+StickyCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Overlays*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SizeLimitPill*.swift"
  - "Sources/KiwiDesk/Settings/Components/GapsAndBorders/**"
  - "Sources/KiwiDesk/Settings/Components/Layouts/**"
  - "Sources/KiwiDesk/Settings/Components/Bars/EachBarCard*.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/ShelfShowRow*.swift"
  - "Sources/KiwiDesk/Settings/Sections/GapsAndBordersSection*.swift"
  - "Sources/KiwiDesk/Settings/Chips*.swift"
  - "Sources/KiwiDesk/Settings/SettingsFooter*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Borders*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Borders*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Layout*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Layout*.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Coding*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekBody+Parts*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarWindowMenu*.swift"
  - "Sources/KiwiDeskCore/Commands/AutoFloatReason+Rendering*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+CoreWindows*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarWindowMenus*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingCatalog*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/PocketAppRows*.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/BarsGates*.swift"
  - "Sources/KiwiDesk/Settings/Components/Colors/**"
  - "Sources/KiwiDesk/Settings/Components/Bars/KiwiShelfCard*.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/PocketCard*.swift"
  - "Sources/KiwiDesk/Settings/Components/Looks/MotionCard*.swift"
  - "site/src/i18n/**"
  - "docs/user-guide*"
  - "docs/lua-reference*"
---

# Vocabulary: what KiwiDesk draws on and around windows

Part of [config-vocabulary.md](config-vocabulary.md), which holds the
family's shared rules and its index.

A bold noun this file does not define is in the file that index
names for it.

- **mark** — the on-window state glyph (sticky, floating). Retired as a
  name for it: *indicator*, *chip*.
- **overflow mark** — the "+n" on the edge window at each end of a
  Stack or Track run, or of a Scrolling column, that hides windows
  (#2235, #4619). It is a *mark* —
  drawn on a window — that counts rather than marks state, so copy
  and code name it in full and never a bare *mark*, which stays the
  state glyph's. Retired as its name: *bubble*, the issue's working
  name; never a *badge*, which sits on a bar item, nor an
  *indicator*. A layout preview's "+n" chip is the overflow mark
  alone, built only by `SchematicOverflowMarks` — a preview that
  cannot fit what the desk draws drops or shrinks it, never counts
  it with a "+n" (#2891, `StackMasterZoneTests`).
- **shared column** — a Scrolling column that holds several windows,
  *shared row* where the Space scrolls up and down (#4619). Settings
  says "column or row" where the direction is unknown. The wire says
  *track* for it (`scroll.set_shared_tracks`, `move_to_track`), the
  standing exception to wire and copy sharing one noun: Track's verbs
  serve both layouts.
- **cell plate** — the panel that stands in a split layout's cell
  for a window whose app's minimum the cell cannot hold, wearing
  the app's icon and the window's title while the window parks
  (#3808, `CellPlateOverlay` in code). Name it a *cell plate* at
  first mention in copy and `docs/` prose, and a bare *plate*
  only where no other plate can be read: the shelf's plate, the
  pocket plate, the Desktop plate and KiwiVision's plate are all
  spoken for. The plated window **opens** while it has focus and
  closes back when focus leaves; never say it *peeks*, the bar
  surface's noun (**peek**), nor that it *expands*, the
  shelf's (**expand**). Rejected for it: *placeholder*,
  *stand-in*, *ghost* (the drag ghost) and *tile*, which names
  a tiled window.
- **pocket** — the ordered list that keeps windows one key away
  (#2446, #2678; Lua and CLI `pocket`, `StateCoordinator.pocket`).
  A window on it is a **pocket window**, the verb is *pocket*, and its
  two states are *pocketed* and *out*. Copy writes **Pocket** as
  a Family A name, verbatim in every catalog
  (`docs/localization-naming.md`). Never a *scratchpad*, the
  other window managers' word; a *stash*, the park that hides a
  window at a corner (`TilingEngine` stash), which the pocket
  uses but is not; or a *drawer*, Settings' Lua bindings drawer.
  Choosing the window is **Toggle Pocket** in copy (owner,
  #2675) and `toggle_pocket_window` in Lua and CLI, neither
  spending *mark*, which stays the on-window glyph's — the
  pocket *mark*; docs prose may say a window is *marked*. The
  bar menus' unmark is **Remove from Pocket** (#2612): it takes
  the window off the pocket's list, never the *out* state.
  The window an app's own key keeps (`pocket_app` in Lua and CLI,
  #2612) is **the app's pocket window** in copy and prose; never
  an *app pocket*, since there is one pocket, nor a *pinned*
  window, the Screen pin's word.
- **pill** — two ruled senses, deliberately (2026-08-10): a
  transient worded on-window cue — the sticky mark's EXPANDED
  state (#435) and, since #933, the size-limit refusal
  flash (`SizeLimitOverlay`) — and the Settings window's
  floating **save pill** (#678 turn 9, always with "save"
  attached in copy and code). The contexts cannot collide —
  one is an on-window overlay, the other Settings chrome —
  which is what a third sense would have to prove before
  joining; the ruling is in `docs/design-decisions.md`
  ▸ the floating pill.
- **chip** — a Settings-app token widget (`Settings/Chips.swift`:
  `SpaceChip`, `BadgeChip`, `SpaceAssignmentChip`). Live and
  correct; retired only as a name for the sticky mark.
- **sizing** — the collective of a layout's size adjustments:
  the BSP and stack ratios, the scrolling slot size, the
  stack/track weights and the run sizes (`Space.runSizes`,
  #2709) — what `resize` writes and
  `reset_layout_sizing` clears (#764, `ResetLayoutSizingTests`).
  A single extent stays a *size* (`slot_size`,
  `min_window_size`), and a *count* or *limit* (`master_count`,
  `track.set_limit`, grid `columns`/`rows`) is structure rather
  than sizing; the ruling is `docs/design-decisions.md` ▸ A
  reset of layout sizing. Do not coin *dimensions*,
  *proportions* or *geometry* for the set.
- **zone** — three ruled senses, and no fourth without an
  argument: the stack layout's master/stack **zones**
  (`layout_params.stack_position.help`), the drag **drop zone**
  (`drag.drop_zone`), and — since #1255/#1258 — the region an
  axis divides, in the resize refusal pills ("This zone divides
  widths, not heights", "This zone has nothing to divide"),
  which is layout-agnostic and so covers bsp and track where
  neither layout has zones of its own. Do not coin *region* or
  *area* for that third sense: *area* names a screen's split
  (the **area** entry), and the reason `zone` was struck off the
  Space-rename candidates is that it already meant two things
  (`docs/design-decisions.md`).
