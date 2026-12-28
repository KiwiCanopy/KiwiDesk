---
paths:
  - "Sources/KiwiDeskCore/Bar/BarAccent*.swift"
  - "Sources/KiwiDeskCore/Bar/BarBadgeFace.swift"
  - "Sources/KiwiDeskCore/Bar/BarDivider.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfBorder.swift"
  - "Sources/KiwiDeskCore/Bar/FloatBreakMark.swift"
  - "Sources/KiwiDeskCore/Bar/IndicatorBarBadgeCell.swift"
  - "Sources/KiwiDeskCore/Bar/StateBadgeView.swift"
  - "Sources/KiwiDeskCore/Bar/ItemCornerMask.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfDividerHandle.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Paint.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Style.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+StateBadges.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Collapse.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+DragDrop.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+LayerDivider.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontAccent.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontAppBox.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Plate.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Drawn.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+EmptyInk.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle+Enums.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement+Divider.swift"
  - "Sources/KiwiDesk/Settings/Components/DeskPicture/ShelfStripPreview.swift"
---

# Dividers, ink, badges, indicators and borders

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Centre the live shelf's section divider between what the two
  sections DRAW, never on the slot gutter (#1779)**: each bar insets its
  run and its items' content by its own amounts, so the gutter
  middle reads off-centre. A bar reports its drawn span as
  `contentFrame` — the item boxes on a boxed shelf, else the
  content inside each end item, an App item's title taken at its
  full slot so a rename moves no divider (#2643) — read from the
  same end-inset
  readings its layout and measurement take
  (`SpaceBarItemView.contentInset`, `AppBarItemView.horizontalPlacement`
  and `verticalIconSquare`),
  never a copy beside them; `ShelfManager` hands it on beside the
  plate. `ShelfDividerCentringTests` ▸ `dividerHalvesTheDrawnGap`
  measures the real bars' glyphs and boxes either side, an App
  item's title at its full slot, in both orders. The Settings shelf preview keeps `dividerMiddle`: its
  runs are schematics padded alike at both ends, so its gutter IS
  its drawn middle.
- **Every rule a bar draws takes its geometry and ink from
  `BarDivider`** — the in-item rule, the layer and front-app
  breaks and the section divider: the boundary between two bars
  outranks a detail inside one item, sits below idle ink, and no
  rule runs the full depth. The values live there and nowhere
  else; `ShelfDividerWeightTests` holds the ordering, a contrast
  floor on every bundled palette and ▸
  `drawnDividerTakesTheLadder` the drawn divider.
- **An idle Space identifier's ink is `KiwiShelf.idleItemColor`**,
  read by the live bar and the Settings preview alike, never an
  alpha applied to the item colour beside it.
  `IdleItemContrastTests` holds the value and its legibility; the
  routing is review's.
- **An empty Space's identifier, on a Space its screen does not
  show, is `KiwiShelf.emptyItemColor` under either content,
  derived from the palette and never picked** (#1683): the idle floor and the
  occupied-to-empty step
  both hold, or the cue drops rather than the floor.
  `EmptyItemInkTests` measures every bundled palette's answer.

## A bar badge paints through `BarBadgeFace`

Every badge a bar item carries — the group count, the Space
Bar's `+n` and its sticky, floating and pocket badges — wears one
look: an opaque disc with a rim whose colour follows the shelf's
Fill (the Appearance pick where it has none), the dim ladder
reaching its mark alone. A disc faded whole
read as a grey smudge on a faded plate, and a rim picked by the
disc vanished into the glass (#2722, owner, device 2026-10-28;
`docs/design-decisions.md` ▸ A bar badge keeps its disc opaque).

- **Paint a badge's disc through `BarBadgeFace.disc` or `paint`,
  and dim its number or symbol, never the badge view's
  `alphaValue`.** A new badge joins the face rather than drawing
  a disc of its own (`AppBarBadgeDimTests`,
  `SpaceBarCountBadgeHoverTests`, `BarBadgeFaceTests`). The rim is the face's second
  layer border in `Bar/`, held by `ShelfBorderSeamTests`.

## An indicator's weight comes from the shelf, never a literal

`kiwishelf.highlight_width` (#1680) is the weight of both bars'
active indicator, so every stroke drawn in `highlight_color` to
mark the current Space, the current lineup or the focused window
reads it.

- **A drawing takes `KiwiShelf.resolvedHighlightWidth` for an
  outline and `edgeMarkThickness` for an edge mark**, never the
  stored `highlightWidth` (a writer that skips the clamp would
  reach the screen) and never a point literal. The Space Bar's
  drop ring morphs into the outline, so it strokes alike.
  `HighlightWidthTests` builds both bars' item views and the
  drop ring and holds their strokes to the width.
- **A preview of the bar draws the draft's width**, scaled from
  those two readings: the Settings bar picture (`DeskBarsPicture`)
  carries them on its `BarSpec` (`HighlightWidthPreviewTests` holds the
  spec). That the strip then strokes with the spec's widths rather than
  a literal is review's — no clause renders it. A new indicator surface
  owes one of those suites a clause, since neither reads a list of
  sites.

## The shelf's border is painted in one place

`kiwishelf.border` (#1679) rims the plate under Plain, and each
box — both bars' items, the Space Bar's front-app chip and its
lineup cell — under Boxed.

- **Every rim goes through `ShelfBorder.paint`**, handed the
  SURFACE it rims (`.plate` or `.box`) and never a verdict: which
  surface the shelf rims is `ShelfBorder.rims`, from
  `KiwiShelf.drawsPlate`. It reads `KiwiShelf.drawnBorderWidth`
  (0 while the switch is off, the clamped width otherwise) and
  `borderColor`, never the stored width. The rim is its own
  fill-less, click-through view framed to the surface, so it
  strokes on the edge, never inset: above the plate or the
  chip's glass, and on a hosted box above its glass
  (`BoxStrokeAboveGlassTests`). A
  box's rim stands down under an active indicator
  that strokes the box's own edge — the outline, never the edge
  mark — through the one `ShelfBorder.yields`, each site handing
  the painter the indicator it draws over the rim, never a
  verdict, and the Settings preview asking the same
  `strokesBoxEdge` (#1924, `ShelfBorderDrawingTests` ▸
  `outlineStandsTheRimDown`) — so the outline IS that edge and
  hugs any box, solid or glass, insetting only on the plate
  (`ShelfBorderDrawingTests` ▸ `outlineHugsTheBox`), where
  `BarAccent.hugsBox` is the one answer. Whether an indicator
  draws an outline at all is a different question — the plate's
  outline draws without stroking a box edge — answered by the
  one `ActiveIndicator.drawsOutline`, and no site compares an
  indicator to `.outline` beside it; `strokesBoxEdge` derives
  from it only while a rimmed box is exactly where the outline
  hugs (#2029, `ShelfBorderSeamTests` ▸ `oneHomeSpellsTheOutline`
  and `ShelfBorderSeamTests` ▸ `rimmedBoxIsWhereTheOutlineHugs`).
  `ShelfBorderSeamTests` holds the one home: only the painter
  reads the drawn width in Core, and in `Bar/` the only
  layer-border colours written beside it are the active
  indicator's and a badge's rim (`BarBadgeFace`).
  `ShelfBorderPlateTests` builds the
  plate (solid, glass, under Reduce transparency) and
  `ShelfBorderDrawingTests` both bars' boxes, the chip and the
  lineup cell; they
  hold the stroke, its place in the order, and its absence while
  off, and a new rimmed surface owes one of them a clause.
- **A preview of the shelf draws the draft's border**: the
  Settings bar picture through `PreviewPlateEdge` on every
  plate and box, from its `BarSpec` (`ShelfBorderPreviewTests` ▸
  `edgeStrokesTheBorder` and `ShelfBorderPreviewTests` ▸
  `stripsTakeTheEdge`), and the palette scene only while the
  draft's switch is on — `drawsBorder` has no default, and every
  scene hands it the draft's switch (`ShelfBorderPreviewTests` ▸
  `sceneRimFollowsTheSwitch` and `ShelfBorderPreviewTests` ▸
  `scenesReadTheSwitch`).
- **Every bundled palette carries `kiwishelf.border_color`**,
  measured as drawn — composited over the plate over the
  palette's HOME wallpaper, the extreme its plate contrasts least
  with — against that wallpaper, at the idle floor
  (`ShelfBorderContrastTests`). The switch and the width are not
  palette keys (#375).
