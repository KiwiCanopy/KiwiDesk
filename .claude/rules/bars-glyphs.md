---
paths:
  - "Sources/KiwiDeskCore/Bar/BarTextGlyph.swift"
  - "Sources/KiwiDeskCore/Bar/AppFont*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceGlyph.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+GlyphSlot.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Placement.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+AppViews.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontApp.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontAppBox.swift"
  - "Sources/KiwiDeskCore/Bar/StateBadgeView.swift"
  - "Sources/KiwiDeskCore/Bar/BarContextMenus.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle+Metrics.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStyle+Metrics.swift"
---

# Content depth, text glyphs and symbols

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## A Space Bar text glyph is framed through the one `BarTextGlyph.frame`

A label's `cellSize` carries ~8 pt of cell padding around the
advance, so at a thin bar it exceeds the square glyph cell for
every App Font ligature — and `NSTextFieldCell` then draws the
string LEFT-aligned whatever `alignment` says, so a frame the
size of the cell clipped the trailing quarter of the ink at the
thickness floor (#1529). The vertical-centring block that came
with that frame had already been hand-copied once, from the
item's `place` into the front-app segment, which is how both
sites clipped alike.

- **Place a text glyph in a Space Bar cell through
  `BarTextGlyph.frame` and nowhere beside it**: the frame takes
  the label's own width, centred on the cell so the alignment
  holds, shifted so the INK is centred rather than the advance
  (the neighbours are image cells, whose pixels centre; a
  ligature's slack sits on its trailing side), and a glyph whose
  ink would reach past the cell by more than the SLACK its site
  states is scaled to fit — an app cell states none, since its
  neighbour abuts; the identifier states the item's pad, so a
  three-digit id or a monogram keeps the ladder's size and
  reaches into the pad rather than shrinking beside a one-digit
  neighbour. The helper returns unaligned geometry and the site
  rounds ONCE to its backing. A new site owes
  `SpaceBarGlyphCellTests` a clause of its own — the suite pins
  the item's and the front-app segment's fields by rendering
  them, and reads no site list, so a third site that framed by
  hand would stay green there.
- **Anchor a bar text glyph by its INK, through
  `BarTextGlyph.Metrics`' placements, never by its advance or its
  frame** (#1543): centring the advance drew an App Bar glyph a
  sixth of the slot to the left, and snugging the frame's
  trailing edge to the name left the slack between glyph and
  name. The App Bar's icon slot (`AppBarItemView+GlyphSlot`)
  keeps its own font-scaling and `snugToName` rulings and takes
  `originX(centringInkOn:)` / `originX(inkTrailingAt:)` /
  `originX(inkLeadingAt:)`; a badge hangs on `glyphInkFrame`,
  whose x-span is the ink's — the label's frame carries the
  cell's padding on that axis. `AppBarGlyphInkTests` renders both anchors
  and holds their OUTPUT — a hand-copied CoreText read that
  anchored the ink correctly would stay green there, so the
  routing is review's.

## An App Font glyph is drawn through an app name

- **Draw an App Font ligature only through the name lookup,
  `AppFontGlyphMap.ligature(for:)`, and test a hard-coded ligature
  against that map.** The weekly re-vendor PR is cleared to land
  unlooked when every app NAME draws the glyph it drew before
  ([packaging-and-release-workflow-prs.md](packaging-and-release-workflow-prs.md),
  `AppFontDiffScriptTests`), so a surface drawing a ligature by its
  own spelling would see a restyle land unchecked.
  `LookPlateDeskTests` holds the Settings plate's spelled glyphs to
  the map; a new spelling owes the same, which is review's.
- **`AppFont` stays free of `NSApp`, an environment object and a
  live model** (#1740): `kiwidesk look-preview` draws the App Bar
  art headless, through `AppFont`, and the looks gallery's previews
  stop the day it reaches for the running app (`CLIPreviewTests`,
  [gui-cli.md](gui-cli.md) ▸ The CLI's local verbs).

## A bar image from a symbol name goes through `SymbolImage`

A bar or bar-menu image built from a symbol name the site did not
spell goes through `SymbolImage.named`; [borders-marks.md](borders-marks.md)
▸ A symbol name reaches AppKit through `SymbolImage` owns the rule.

## An item's content is sized to the content depth, never the thickness

`kiwishelf.glyph_size` (#1713, retiring #1682's item padding)
sets how large an item draws inside the thickness while the
thickness stays the reservation, so a content size read off the
strip's depth draws the full size beside smaller neighbours.

- **Size an item's content through the look's strip-depth
  readings** — `contentDepth(forDepth:)` for a cell, an icon or a
  badge, and the `forDepth:` font ladders, which take the glyph
  size once inside. Hand them the STRIP depth; the
  `forContentDepth:` ladders are for a caller already holding a
  content depth (the Settings preview's schematic), and a live
  bar passing them the strip depth compiles and draws full size.
- **A box keeps the full depth**: an item, the front-app chip, a
  plate, a corner radius. A RULE inside an item is content — the
  identifier divider runs the content's share, centred on the full
  depth — while a section or layer divider between runs keeps the
  full depth.
- **A new consumer owes a clause** in `GlyphSizeSpaceBarTests`
  or `GlyphSizeAppBarTests`, which render both bars at a glyph
  size and read no list of sites; the preview's own guard is
  `GlyphSizePreviewTests`.
