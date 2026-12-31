---
paths:
  - "Sources/KiwiDeskCore/Bar/GlassTint.swift"
  - "Sources/KiwiDeskCore/Bar/GlassFill.swift"
  - "Sources/KiwiDeskCore/Bar/GlassBackdrop.swift"
  - "Sources/KiwiDeskCore/Bar/GlassPlate.swift"
  - "Sources/KiwiDeskCore/Bar/BarHoverFill.swift"
  - "Sources/KiwiDeskCore/Bar/FrostPlate.swift"
  - "Sources/KiwiDeskCore/Bar/SwitchPlateView.swift"
  - "Sources/KiwiDeskCore/Bar/GlassActiveAppearance.swift"
  - "Sources/KiwiDeskCore/Bar/NSColor+KiwiHex.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Hover.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Style.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Paint.swift"
  - "Sources/KiwiDeskCore/Bar/*BoxGlass.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekPanel.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Plate.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+NoColour.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+PanelGround.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+ReadingFloor.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+PeekInk.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+PanelHighlight.swift"
  - "Sources/KiwiDeskCore/Tiling/DragOverlay.swift"
  - "Sources/KiwiDeskCore/Tiling/DragMarkerView.swift"
  - "Sources/KiwiDeskCore/Borders/StickyMarkPlate+Glass.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfPlateView.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfChipView.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMarkView.swift"
  - "Sources/KiwiDeskCore/Animation/SpaceSlideOverlay+Plates.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
---

# A Fill's colour on glass

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## A stored Fill becomes a colour on glass in ONE place

The same shape as [bars-motion.md](bars-motion.md) ▸ The bars
start motion in one home, one subsystem over, and for the same
reason it was needed there. `GlassTint.apply` clamped the coloured backdrop
to `GlassTint.maxAlpha` while `GlassPlate.update` set
`NSGlassEffectView.tintColor` from the raw Fill beside it — and a
clamp with an unbounded sibling is not a clamp. Every bundled
palette ships a bar fill at `…B3`, so the ungoverned channel ran
at 0.70 on a default install and the plate rendered as a
near-solid slab for as long as the finish shipped (#1297).

Obligations:

- **A glass surface takes its colour from `GlassTint.apply`**,
  which is handed a `GlassFill` — the Fill's **hex** with its fade
  and floor — and never an `NSColor` (`GlassTintCensusTests` ▸
  `applyTakesAFillNotAColour`). The narrower parameter is the
  rule, not an accident: while it took a colour, a call site
  could substitute one for the capped one and every guard stayed
  green — the same bypass one level up from the one that was
  being closed. A KiwiShelf surface mints its `GlassFill` from the
  shelf (`glassFill`, `readingGlassFill` / `panelGlassFill` for
  a reading surface, `glassFill(hover:)` for a bar item's hover),
  never field by field. A SwiftUI surface takes the same Fill as a
  `GlassPaint`, minted only by `GlassTint.paint`
  (`GlassPaintTests`). A surface that genuinely needs a non-Fill
  colour on glass earns a second named mint, on the shelf beside
  `glassFill` (as the hover's, #2645) or inside `GlassTint`, never
  a colour parameter on a door.
- **A bar item, and an overflow count's chip, paints its hover on
  glass through `BarHoverFill.paint`**, never a flat layer colour: it hands
  `GlassTint.applyHover` the hover from
  `KiwiShelf.glassFill(hover:)`, so it fades with the Fill and its
  own colour takes the cap (#2645, `BarHoverFillTests`,
  `GlassTintCensusTests`); where no glass draws, it paints nothing
  and the item keeps its flat hover. Each layer is capped, never
  the composite: under Boxed the hover draws over the box's faded
  tint, by ruling. The item seats the backdrop below its box
  border through `BarHoverFill.seat`, and whether the item shows a
  hover is its one `showsHover`, which the flat colour reads too.
  A new hover-bearing bar item is review's, and owes
  `BarHoverFillTests` a clause.
- **The Fill draws on the glass, beneath its content: the
  backdrop is the glass's `contentView` and what the glass hosts
  rides inside it** (#2569). Behind the glass, the key window's
  denser material covered the colour (#2569 ▸ Ruling). Only
  `GlassPlate` and `GlassTint` place the backdrop or reach
  through it, save a bar item's hover backdrop, which is no
  glass's content and which its item places (#2645) — `setContent`, `holds`, `release` and `fitContent`
  look through it, and `GlassTint.apply` takes the glass, never a
  frame, so the gradient is the glass's bounds. A clear Fill
  clears the gradient and never hides the backdrop, which carries
  the content (`GlassFillOnTopTests`); no glass paints its Fill
  behind it since the handles stopped drawing glass (#3361), and a
  surface that would is a ruling first.
- **Build the fade in `GlassTint.apply`, from an edge every call
  site hands it — never a default** (#1622). A surface on no
  screen edge — the drag ghost, the sticky mark — hands `.top`
  by ruling, a fade downward (#1620, #1621). The
  backdrop is a `GlassBackdrop`, whose BACKING layer is the
  gradient so it rides the plate glide; a sublayer would jump to
  the final size. A call site that dropped the shelf's edge
  for a constant draws every shelf as a top shelf — which only a
  fixture on another edge can see (`GlassTintFadeTests`,
  `GlassTintCensusTests` ▸ `applyTakesAFillNotAColour`), and the
  backdrop paints nothing of its own (`GlassTintCensusTests` ▸
  `backdropPaintsNothing`). Every surface fades, the hover peek
  included (#2569); how far is the Fill value's `fade`, the
  shelf's `fill_fade` for every KiwiShelf glass, and a READING
  surface's Fill carries the floor its ink needs as `minShare`,
  minted by `readingGlassFill` and never a share typed at a call
  site. An EMPTY Fill is no colour there —
  clear glass, nothing pinned — which the sticky mark's Automatic
  hands it (`OverlayGlassTests` ▸ `uncolouredMarkIsClearGlass`). Ask
  whether a Fill has a colour through the one
  `KiwiShelf.hasColour` — empty, unparseable and zero alpha are
  one state (#2569) — and paint a solid Fill through
  `NSColor(kiwiFill:)`, which draws no plate there, never through
  `kiwiHex`, whose fallback is the system accent
  (`NoColourFillTests`).
- **Draw a glass surface at its view's full opacity; a thinned
  one is a ruling argued in `docs/design-decisions.md` first**,
  since the `maxAlpha` premise — a floor on how much refraction
  survives — does not hold for it. The drag ghost's plate is held
  to full opacity (`DragMarkerSurfaceTests` ▸ `ghostWearsTheFill`).
- **`GlassPlate` takes no colour at all.** It is geometry. The
  channel it used to drive carries none of a Fill's hue — see
  `docs/design-decisions.md` ▸ Liquid Glass for the measurement —
  so a surface reaching for it is asking for a dimmer while it
  looks like it is asking for a tint.
- **A member added to `GlassTint` owes a census entry** naming
  what its body reaches, and one that paints without routing
  through the clamp may not be censused as routing.
  `GlassTintCapTests` holds the clamp itself, and
  `GlassTintSeamTests` is the fail-shut half — every other clause
  in it exempts the home file by design, so without the census a
  second unclamped painter inside `GlassTint` is invisible to
  both suites, which is exactly the hole the equivalent
  `BarMotion` clause exists to close.
- **The number is retuned against a ground with STRUCTURE in
  it**, and the argument lives in `GlassTint.maxAlpha`'s
  docstring rather than here (tests-guards.md ▸ #1021). A flat wallpaper
  shows no refraction at any alpha, so it cannot answer the
  question it looks like it is answering; and what actually binds
  the cap is the bar's own ink, which is fixed palette hex with
  no vibrancy path, so the plate is its legibility floor at the
  fade's anchor edge. At the far end a READING surface's ink is
  held by `KiwiShelf.readingFloor(increaseContrast:)` — the
  user's `reading_contrast`, default `readingInkFloor`, raised to
  `increasedReadingInkFloor` under Increase Contrast — never by
  the #1308 pin. A new reading surface takes its floor from that
  function, never from a constant, and the defaults are retuned
  on real glass over white and black, as their docstrings say
  (#2569, `PeekInkContrastTests`); the bars follow Fill fade
  without a floor. A retune of either measures the ink at both
  ends, Fill fade at 100.
- **The glass's light/dark variant is PINNED from the Fill in
  `GlassTint.apply`, never left to the OS per view.** macOS
  decides a Liquid Glass view's variant from the backdrop that
  view samples and holds the verdict, so two bars sharing a Fill
  diverged with identical KiwiDesk state, and every eyeball
  reading blamed whichever bar was in the dark state (#1308; the
  numbers are in `docs/design-decisions.md` ▸ Liquid Glass). A
  dark Fill pins `.darkAqua`; a light Fill pins nothing, so the
  glass carries `NSApp.appearance`, which the Settings Appearance
  pick writes (#678) — two writers reach one view, and the
  precedence is the Fill's where it is dark and the pick's for
  the rest, ruled in that entry. Only dark can be pinned on
  AppKit glass, and that fact is scoped to the ambient it was
  measured in by `GlassTint.pinnedAppearance`'s docstring, never
  restated here. SwiftUI glass can pin light, so a SwiftUI
  surface takes both verdicts of the one `GlassTint.pin` through
  `GlassPaint.pin` (#2569; `GlassPaintTests`) and never derives a
  scheme of its own; over its material it takes `FrostFill.pin`,
  the same verdict, through the one `GlassPaint.Pin.scheme`.
  The threshold is `wantsLightInk`'s — one copy with the mark
  glyphs — and `GlassTintPinTests` holds the consumer,
  including that a light Fill LIFTS a pin the previous Fill left.
  Nothing else in Core writes `.appearance =` on a view
  (`GlassTintSeamTests` ▸ one-home clause, allow map empty by
  design); a surface that needs to owes `docs/design-decisions.md`
  an argument first. **A surface with no Fill whose own ink is
  fixed black pins through the one Fill-less door,
  `GlassTint.pinDark`** — KiwiVision's plate (#2103), its dark pin
  outranking the Appearance pick as a dark Fill's does — and a new
  caller joins `GlassTintPinDarkCallerTests`' register, since the
  one-home scan exempts the home file and cannot see who calls it.
  **A surface with no Fill that follows the Appearance pick pins
  through `GlassTint.followPick`**, handed its window's effective
  appearance — the Space-switch plates while they wear no Fill or
  a light one (#2539, `SpaceSlidePlateAppearanceTests`; with a
  Fill, `GlassTint.apply` takes the `host` and decides both) — and
  a new caller
  joins
  `GlassTintPinDarkCallerTests`' `followPick` register, for the
  reason `pinDark`'s has one.
  **A Core plate's material wears the Fill only through
  `FrostPlate.make`**, which paints it flat beneath the content
  and pins the material to the Fill's scheme through
  `GlassTint.pinFrost` — light as well as dark, since a material
  takes both (#2569 ▸ amendment, `FrostPlateTests`). Its Fill is
  `KiwiShelf.frostFill(opaque:)`'s, asked of the one
  `LiquidGlassGate.panelGround` with the caller's one read of the
  leaf, and a new caller of `pinFrost` joins
  `GlassTintPinDarkCallerTests`' `pinFrost` register. A wash
  painted without the pin, or a ground asked beside the gate, is
  review's: the register sees `pinFrost`'s callers alone.
- **A `Sources/KiwiDesk` surface that tints glass takes a
  `GlassPaint` from `GlassTint.paint` and derives no colour from a
  Fill itself.** `GlassPaint` has no initializer outside Core, so
  the compiler holds the mint; a GUI surface reading `fillColor`
  and building its own gradient beside it is not covered, since
  `GlassTintSeamTests` scans Core alone — that half is review's
  until someone widens the roots. KiwiHub's selection fills read a
  `GlassPaint` for its axis alone and draw no Fill colour
  ([gui-colour.md](gui-colour.md) ▸ `KiwiHubPaint.fill`). Which SwiftUI surfaces wear the
  Fill, and through what, is [gui-colour.md](gui-colour.md)'s — ▸ This tree
  draws glass through one modifier.
