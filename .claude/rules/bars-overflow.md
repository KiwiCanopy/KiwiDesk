---
paths:
  - "Sources/KiwiDeskCore/Bar/ShelfCountView.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfFadeMask.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfFollow.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Overflow.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Overflow.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Scroll.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Viewport.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+DragDrop.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfDividerHandle.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfOverflow.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfScrollInput.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement+Divider.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfDivider.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDesk/Settings/Components/DeskPicture/ShelfStripPreview.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Lineup.swift"
---

# Overflow: fades, following and scrolling

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## Overflow fades, follows and pages through one home each

Arrows cost a box at each end of every overflowing section and
read as items; the argument for fades is
`docs/design-decisions.md` ▸ One shelf holds both bars.
Obligations:

- **A section's overflow arithmetic — fade length, offset, hidden
  counts, the page target — is `ShelfOverflow`'s; the fade is
  `ShelfFadeMask`, a mask on the item container so it holds on
  glass; the count is `ShelfCountView`. A section draws no arrow
  and does no overflow arithmetic of its own.**
  `ShelfOverflowTests` and `ShelfOverflowPagingTests` hold the
  arithmetic (a side counts any entry its edge cuts; a page lands
  on an entry boundary and reaches the end), `ShelfCountTests` the
  count and mask, and `ShelfDropTargetTests` that a scrolled Space
  Bar's drop targets stay on their items under a fade, which is
  the drag autoscroll's zone.
- **Whether a render follows its active entry is the one
  `ShelfFollow`, an instance per section.** A manual scroll — a
  page, the wheel or trackpad, a drag autoscroll — holds the
  offset until the active entry changes or the section hides.
  `ShelfFollowRuleTests` holds the rule, `ShelfFollowTests` both
  sections through it, and `ShelfScrollWiringTests` the wheel.
- **Scroll input maps to travel through `ShelfScrollInput`**,
  whose deltas arrive already corrected for natural scrolling
  and are never flipped again (`ShelfScrollInputTests`).
- **A manual scroll moves the section's run view and never
  renders.** A section hosts its run — items, per-item glass,
  tints, the layer rule, an unpinned front segment — in one
  `itemRun` whose frame carries the offset
  (`ShelfOverflow.runFrame`), so its items keep their frames; a
  wheel, trackpad, page or drag-autoscroll step goes through the
  section's one scroll door (`moveRun`), which moves that view
  and re-reads what a render derives from the offset. A render
  per event re-framed every glass and stalled a fast scroll
  under boxed Liquid Glass. Whatever a render derives from the
  offset is re-read there to exactly a render's answer at that
  offset, so a new offset-dependent piece joins the door — a
  piece a render cuts at the viewport included, as the
  scrolling front segment's name is (#1763).
  `ShelfScrollRunTests` holds both bars to a render's answer and
  to no render.
- **An overflowing run keeps the end pads a fitting one has,
  read from its bar's one `endPads`** — the reading
  `naturalLength`, the overflowing viewport and
  `ShelfArrangement.hardFloor` all take (#1830) — and placed by
  the run's own alignment, so crossing into overflow moves no end.
  `ShelfOverflowPadTests` holds both bars across the threshold at
  every alignment; a bar whose need and viewport read two pads is
  what it reds.
- **Every `ShelfArrangement.arrange` caller hands it the Space
  section's floor from `ShelfArrangement.hardFloor`** — the live
  plan and the Settings preview alike. The argument is required,
  so it cannot be forgotten, only passed wrong:
  `ShelfFloorWiringTests` ▸ `planHonoursTheFloor` holds the live
  plan and `ShelfStripPreviewTests` ▸ `spaceKeepsItsFloor` the
  preview.
- **The divider drag writes the Space Bar minimum through
  `execute("kiwishelf.set_minimum")` on release** — the door Lua
  and the CLI take — while a step re-lays the bars alone. The
  length it may reach is `ShelfArrangement.Divider`'s, the
  arrangement's own, the percentage takes the setter's one clamp
  (`KiwiShelfCommandSetting`), and the grip exists only while the
  shelf is full. `ShelfDividerDragTests`
  ▸ `onlyFullDrags` holds the full-only half, ▸ `dragClamps` the
  range, ▸ `managerWiresTheGrip` that
  a drag and a double-click both reach the manager's one report,
  and ▸ `managerWritesTheSetting` that the report reaches the live
  setting; that the release takes `execute` rather than a direct
  write is review's, since both land the same value.
