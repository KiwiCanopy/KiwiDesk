---
paths:
  - "Sources/KiwiDeskCore/Bar/BarTitleSlot.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarHalfMoon.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Placement.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+GlyphSlot.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Sizing.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Content*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Ends.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Collapse.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Front*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Metrics.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Content*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Viewport.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+ItemEnds.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle+Metrics.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStyle+Metrics.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarItems.swift"
  - "Sources/KiwiDesk/Settings/Components/DeskPicture/ShelfStripPreview.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Lineup.swift"
---

# Item lengths and title slots

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **The front-app segment's length is its fixed name slot,
  never its name** (#2086): `frontExtent` and the name's frame
  read the one `SpaceBarOverlay.titleSlot`, the title cap in the
  bar font, so a focus change moves no frame — the chip ending at
  the slot's end (`frontNameEnd`), never the name's, and a short
  name drawing right after the icon through `BarTitleSlot.span`,
  the two centred in the fixed length by `BarTitleSlot.centring`,
  and the move on a title change is a snap, never a glide —
  review's, since no suite times it (#2587, #2643). A show that
  keeps every frame — `keepsGeometry`, which compares the front extent
  beside the item lengths — redraws content alone
  (`redrawContent`) and never the frame pass; a new stored field
  of a show is classified as compared there or content-only, and
  a content redraw lands a full render's frames
  (`ContentRedrawCensusTests`, `FrontAppFixedLengthTests`). Its
  name's cut reads the CURRENT scroll offset, which a manual
  scroll moves without a render.
- **An App Bar slot's title length is the same fixed slot, never
  a title** (#2545): `autoSlotWidth` and the item's label read
  the one `AppBarOverlay.titleSlot` — `title_cap` through the
  shared `BarTitleSlot`, which the front-app slot takes too — so
  a rename moves no frame, the title placed by the same
  `BarTitleSlot.span` and the icon, drawn title and count badge
  centred between the insets, the half-moon hanging before the
  icon outside the centring (#2643). **The item's drawn span
  (`HorizontalPlacement.span`, which `drawnSpan` and the section's
  `contentFrame` read) takes the title at its full slot, never the
  drawn title**: a content redraw never rewrites `contentFrame`,
  so a span that followed the title left the divider and plate
  stale after a rename (`AppBarTitleSlotTests` ▸
  `redrawMatchesAFullRender`). A
  show whose titles alone changed — `AppBarOverlay.keepsGeometry`
  — redraws content alone; a new stored field of a show or an
  item is classified as compared there or content-only, and a
  content redraw lands a full render's frames
  (`AppBarTitleSlotTests`, `AppBarGlyphLayoutTests` ▸
  `titlesDrawInTheFixedSlot`). A Settings preview that draws an
  App Bar title frames it at the same `BarTitleSlot` length,
  centred with its icon as the live bar draws it, read at the
  frame's own font size (`TitleSlotPreviewTests`); a preview
  strip with no room for titles draws its mock items' icon alone
  and measures that glyph as drawn (#2781,
  `MockAppItemLengthTests`). **A vertical App Bar slot's length
  is the one `AppBarHalfMoon.verticalSlot`**, the content square
  with the half-moon's reserve at both ends, which the item's
  centred icon needs to sit even; never the content depth plus a
  reserve spelled beside it (#3387, `AppBarHalfMoonTests` ▸
  `sideBarPillIsSymmetric`).
- **Keep a bar's `naturalLength` equal to what its render
  draws** — the need the plan hands `ShelfArrangement` restates
  the render's padding, so a change to either side moves both:
  handed a segment exactly that long, the run fits with no fade
  and its plate reaches the segment's GUTTER-side end, the Space
  run's outer `pad` the one slack allowed where `item_gap` is
  below it. `ShelfNeedParityTests` holds both bars to it, both
  placements, a gap each side of the pad.
- **Add at every item-length site the end inset its layout adds,
  through the one home** (#1763): a rounded end's clearance is
  `KiwiShelf.endClearance`, handed the item's own cross offset,
  and which ends draw rounded is the one
  `KiwiShelf.roundsItemEnds`, fed the run place the render flags
  its views with (`runPlace`), never a second reading — so a
  Space item's `autoLength`, the front-app chip's extent and its
  title's cap, the App Bar's slot and the Settings preview's need
  each add what their layout draws. `RoundedItemEndPadTests` ▸
  `boxedItemMeasuresWhatItDraws` and `RoundedItemEndPadTests` ▸
  `plateItemsPadOnlyTheRunEnds` hold the Space item,
  `RoundedItemEndPadChipTests` the chip and the App Bar, and
  `ShelfStripPreviewTests` ▸ `needCarriesPipClearance` the
  preview, `SpaceItemLengthTests` its labelled Space items
  (#2890); a new item type owes one of them a clause. The
  vertical App Bar takes no inset, by the owner's ruling on #1763.
- **Collapse a Space item once, in
  `SpaceBarOverlay.Item.collapsed(to:)`, applied by the item
  builder after the `hide_empty` verdict** (#1683) — never in a
  render or a preview, since the plan measures the builder's
  items and a collapse decided anywhere else draws a run the plan
  did not reserve. A collapsed item's count is a disc on the
  identifier's cell and adds no length, so the length and the
  layout both measure the identifier alone.
  `SpaceBarCollapsedRenderTests` ▸ `discRidesTheIdentifier`
  holds the disc inside the planned length; that no other site
  collapses is review's. The run's glide on a
  switch goes through `BarMotion` like every bar motion, its box
  glass travelling with its item (`SpaceBarGlideWiringTests`).
