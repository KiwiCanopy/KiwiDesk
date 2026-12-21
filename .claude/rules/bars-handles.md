---
paths:
  - "Sources/KiwiDeskCore/Bar/ShelfHandle*.swift"
  - "Sources/KiwiDeskCore/Bar/PocketHandleView*.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+HandleFill.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfRevealer*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfReveal.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfRevealPosition.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfHandleTarget.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketHandle.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketApproach.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Handle.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfMarkPlacement.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfEdge*.swift"
---

# Handles: place, fill and ink

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Place
  an Auto bar's handle and its approach through the one
  `KiwiCore.HidingShelves.target`** (#3349): the handle along the
  bar's drawn run, against the screen side of the shelf's area
  (`ShelfHandleSpec.frame`), never a fixed band or the whole edge;
  the approach about it (`ShelfReveal.approach`), cut where two
  bars' runs meet so a point opens one bar, and over a maximized
  window reaching in only to the handle's hover band (#3346); a
  `hidden` bar has no approach, and a hidden bar whose edge sibling
  shows by HOVER yields, its handle standing aside, while a sibling
  its key pinned leaves it live (#3512, `ShelfKeyRevealHandlesTests`;
  the Pocket's tab keeps its slot through its own band,
  [bars-pocket.md](bars-pocket.md) ▸ A reveal
  never brings the pocket; `ShelfHandleStripTests`,
  `ShelfRevealPairTests`; the argument is
  `docs/design-decisions.md` ▸ A shelf can hide). **Place a revealed
  bar in its slot of the one arrangement of the bars resting on
  the edge** (`ShelfEdge.resting`, cut by
  `ShelfArrangement.keeping`), which the handles, the landing and
  the hold read as `ShelfPlan.resting`; ask which bars rest as a
  handle of the one `ShelfEdge.handled`, never a filter beside it,
  and never place a revealed bar a second way (#3359,
  `ShelfLandingTests`, `ShelfHandleWiringTests` ▸
  `holdIsWhereTheHandleRan`). Stand the front-app segment down
  while an App Bar on its screen is drawn or rests as a handle, on
  any edge, asked of every plan's `ShelfPlan.resting`, never per
  edge (`ShelfLandingFrontAppTests`). **The handle
  reserves nothing**: `ShelfReservation` takes no hiding edge, and a
  new input that would reserve for an Auto bar is a ruling
  (`BarAutoHideFoldTests`). Whether a bar yields is the revealer's
  one `ShelfRevealer.yields`, which the pointer and the handle both
  read; a second placement or yield beside them is review's.
- **An approach shows itself
  only as the spec's one `fill`** (#3360): stamped by the revealer's
  `now` at the event that set it — the entry, or the rest on the
  `ShelfHandleSpec.hoverBand` that hurries it — and run by the view
  for its `length`, never against a clock read at draw time; a bar's
  runs through the one `BarMotion.playHandleFill`, which plays under
  Reduce Motion and steps to full under a zero reveal length —
  Off or the Reveal off (#3471). The handle peeks nothing and carries no
  label or count (#3349, amending #2567), and draws no glass
  (`ShelfRevealApproachTests`, `ShelfHandleFillTests`). **The
  pocket's handle is the revealer's one other member**
  (`ShelfRevealer.Key.pocket`, #3368), and a reader of the revealer's
  keys states whether it means the pocket: `yields`, `hasTarget` and
  `heldOpen` and the `holds` of a retract leave it out
  (`ShelfRevealPocketKeyTests`), while `moved`'s drag leave and
  `stillApproaching` take it in as they take an App Bar, and a new
  reader joins one side of them; a pin, and so `pinEnded`'s hold,
  is a bar's alone, since the show/hide action finds its key by its
  bar. The revealer hears a move from two doors: its
  `heard` monitors and the pocket panel's `onMove`, which Core
  hands on with `MouseTracker.leftButtonHeld` as the drag, since the
  monitors miss
  KiwiDesk's own panels while another app is active; a moved point
  delivered twice is harmless, the entry setting its fill once. How
  the pocket reads its fill is [borders-pocket.md](borders-pocket.md)'s ▸ the
  pocket's handle. **Ink a
  handle and the pocket's tab through `ShelfHandleSpec`'s one
  `restColor`, `fillColor` and `hairlineColor`** — over the one
  `ShelfHandleSpec.ink(hex:)` (#3357, #3514): the fill the ink
  itself, Automatic the label ink, at its own alpha; the rest the
  ink mixed `restMix` toward the tone the one `isLight` pivot gives
  the hairline, alpha kept — a
  core capsule inset `ShelfHandleSpec.hairline` in a neutral hairline
  capsule, the one `ShelfHandleSpec.depth(of:)` deep, which is
  `kiwishelf.handle_thickness` (#3451, `HandleThicknessWiringTests`),
  split by the one `ShelfHandleSpec.parts` and rounded by the one
  `ShelfHandleSpec.radius(of:)`, flush on the edge (#3361, #3366;
  `ShelfHandleFillTests` ▸ `twoTone`), its body attached under the
  view that draws, which only a pixel read proves
  (`ShelfHandleDrawTests` ▸ `handleDraws`) — never the bar's own ink
  or the Fill, both
  handed `kiwishelf.handle_color` by the one
  `ShelfHandleSpec.restHex(of:)`, never a colour of the tab's own
  (`ShelfHandleFillTests` ▸ `hairlineIsNeutral`,
  `PocketTabInkSeamTests`, `ShelfHandleColorTests`,
  `ShelfHandleColorWiringTests`).
