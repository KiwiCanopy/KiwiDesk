---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarGroups.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift"
  - "Sources/KiwiDeskCore/Bar/BarVisibility.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Drag.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+FloatBreak.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Item.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Sizing.swift"
  - "Sources/KiwiDeskCore/Bar/FloatBreakMark.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfDividerHandle.swift"
  - "Sources/KiwiDeskCore/Bar/KiwiCore+SpaceBarDrop.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarDropCoordinator.swift"
---

# The App Bar's row and floats

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **A row of floats alone keeps the floating mark ahead of its
  first float and draws no rule** (owner ruling, #1838):
  `AppBarFloatOverlayTests` ▸ `floatsAloneKeepTheMark` holds the
  mark, the rule, the run's lengths and the drawn span. **Under
  Boxed the break draws no rule, keeping its room, and the mark
  takes full item ink and a Fill-coloured halo** (owner ruling,
  2026-10-21; `AppBarFloatOverlayTests` ▸
  `boxedBreakHaloesTheMark`). **Under Boxed the section divider
  draws no line at rest, asked of `KiwiShelf.drawsPlate`**; its
  grip keeps its view and its hover ink, and the Settings
  preview draws none (owner, 2026-11-01, #2893;
  `ShelfBoxedDividerTests`, `ShelfStripPreviewTests` ▸
  `boxedDrawsNoDivider`).

## The App Bar's row reorders; its floats do not (#1826)

- **List a float after the App Bar's row, never in `barGroups`**:
  `moveBarItem` indexes `barGroups`, so a float there would be a
  slot a drop could land in and a reorder would write into the
  tiled order. The overlay reads which items float from
  `Item.floating` alone — `tiledCount` and `breakAfter` take the
  tiled prefix from it — and Core's highlight reads the same flag
  (`appBarActiveIndex`). `AppBarFloatTests` ▸ `floatsTrailTheRow`
  holds the order and `AppBarFloatOverlayTests` ▸
  `floatDoesNotReorder` the drop.
- **Judge an App Bar item's visibility once, in
  `KiwiCore.appBarVisibility`, from the frames KiwiDesk issued and
  the order it intends, never a WindowServer read** (#2234): the
  bars refresh on every switch and focus report, and a compositor
  round trip there stalls under GPU load (#1925). The verdict is
  `BarVisibility.judge`'s, a group taking the window its click
  focuses, and a reader asks the item's `visibility` rather than
  judging again. A new frame input to the verdict owes the bar
  refresh an arm, as a float's own move or resize has
  (`AppBarVisibilityTests` ▸ `floatMoveRefreshesTheBars`).
  `FrameSetReaderCensusTests` holds which frame set it reads; that
  no compositor read joins it is review's. The trade is
  `docs/design-decisions.md` ▸ App Bar. **The verdict has a second
  reader, `list_windows` (#2492)**, through the one
  `windowPlacements` it is built on, which also judges the layouts
  no App Bar hosts — so a change to a layout's arm, the bar's or
  not, owes `ListWindowsTests` or `ListWindowsLayoutTests` a case.
  **Its `z` is a compositor read beside the verdict, never in it
  (#2546)**: the rank comes from the `frontStack` seam and stays
  out of `windowPlacements` and `BarVisibility.judge`, so
  `visibility` never reads it and the CLI and the App Bar keep one
  verdict (`ListWindowsStackingTests`); the trade is
  `docs/design-decisions.md` ▸ *A window's frame is reported from
  KiwiDesk's own placement*.
- **A bar click, menu row or drop is user motion (#804)** and
  opens `withUserMotion`; a held layout pass still refreshes the
  bars at once — state-and-layout-passes.md ▸ Window motion says whose
  it is. A bar pick that can switch Spaces also opens
  `fromSpaceBar`, so it pays no Space cue (#2591,
  input-and-animation-space-motion.md ▸ the Space switch bullet).
