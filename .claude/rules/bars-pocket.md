---
paths:
  - "Sources/KiwiDeskCore/Bar/PocketHandleView*.swift"
  - "Sources/KiwiDeskCore/Bar/PocketRiseTimeline.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfPocketPiece.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Pocket.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+Pocket*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPanel.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfReveal.swift"
  - "Sources/KiwiDeskCore/Borders/Pocket*.swift"
  - "Sources/KiwiDeskCore/Layouts/PocketMarkGeometry.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Pocket*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement+Pocket.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfEdge*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+PocketRest.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceShelf.swift"
---

# The pocket is a shelf section

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## The pocket is a shelf section (#2678)

Unless its Show is Hidden (`kiwishelf.pocket_visibility`, #2978)
the pocket on a bar's edge is the shelf's
third section, drawn in a second panel the shelf owns
(`ShelfPocketPiece`), so the gap between the bars' run and the
pocket keeps passing clicks (#2497) while the pocket rides every
motion the shelf plays. **Under Hidden it never takes a slot: the
plan states the pocket by `pocketRests` alone**, never
`pocketStands`, so a drag, a play or the list moves no bar (#2793,
`PocketShelfWiringTests` ▸ `severalKeepsTheSlot`,
`dragStandsThePocket`; where it stands then is
[borders-pocket.md](borders-pocket.md)'s ▸ The pocket rides the bar pass). Only a
write to the Show may move a bar, since it is a Settings act
(#2978 ruling 4).
Obligations:

- **A motion `ShelfOverlay` plays reaches both contents from one
  call** — a reveal, a retract, a fade, the plate glide's alpha —
  through `motionContents` and its helpers, never a call on
  `content` alone beside them; the pocket's room opens for the
  motion it resolves to (`openPocketRoom`) and settles with the
  shelf's (`ShelfPocketPanelTests`).
- **Its panel is the shelf's for every hold and reading**:
  `ShelfManager.surfaceHolds` and the peek's shelf read both panels,
  and a shelf leaving closes a peek on either
  (`PocketShelfWiringTests` ▸ `barPassMountsThePocket` holds the
  shelf reading; the hold and the close are review's).
- **A reveal never brings the pocket** (#3432): on an edge that
  draws nothing at rest, the revealed plan's arrangement drops the
  pocket's slot (`ShelfPlan.arrangement`, by the one
  `ShelfEdge.drawsNothingAtRest`) while the resting arrangement keeps
  it, so the handle rests in its slot band (`pocketBands`) and a
  reveal or retract leaves its place and its approach alone; a
  revealed bar's held section is its own run
  (`PocketHandleBesideRevealTests` ▸ `revealLeavesTheHandle`). File
  the pass's pocket slots before `filePocketApproaches`, since
  `pocketPlace(on:)` reads them (`PocketHandleBesideRevealTests` ▸
  `filesThePassSlot`). On an edge that draws nothing at rest, where
  it rests as its handle or its whole mark, its slot is no shorter
  than the handle's band
  (`ShelfArrangement.pocketNeed(depth:asHandle:)`), so the tab
  stands in the slot and off every bar's run, and a bar's
  approach is cut on its end facing the slot, as at a sibling
  (`PocketHandleBesideRevealTests` ▸ `approachesApart`); the Settings
  preview keeps that slot and draws no section there
  (`DeskBarsPicturePocketTests`).
  An edge where no bar rests, drawn or as a handle
  (`ShelfEdge.restsAny(hover:)`), asks no pocket slot, and keeps its
  handle at Position, where a Hidden bar's shortcut reveal may run
  over it (ruled, owner 2026-11-17, #3432); moving the handle off
  that reveal is a ruling here first.
- **Every `ShelfArrangement.arrange` caller states its pocket** —
  the bars-alone placement is reached only through it — so the
  Settings preview places the bars where the engine does
  (`ShelfStripPreviewTests` ▸ `pocketTakesItsSlot`).
- **The pocket draws no box or plate of its own under any style**
  (#2776): it lights through its mark, its edge and lift played by
  the one `BarMotion.playPocketLight` and a standing pocket's nod by
  the one `BarMotion.playPocketNod`, whose curve is
  `BriefPocketPlan.nodSwell`'s, the brief pocket's own
  (`BarMotionSeamTests` ▸ `motionHasOneHome`; the looks,
  `PocketBareMarkTests` ▸ `lightsByTheEdge`);
  its geometry — the mark's share, the edge's spill, the lift — is
  the one `PocketMarkGeometry`, which the shelf's placement and the
  risen size read too. A box for it is a ruling in
  `docs/design-decisions.md` first.
- **How the pocket rests is asked of the one
  `TilingSettings.pocketRest`** (#2784) — a section where its edge
  draws a bar at rest, else the whole mark under the pocket's own
  Always and the handle under its Auto, never the bars' Show (#2978)
  — by the reservation (`pocketReservation`), the whole
  mark's drawing and the float region (`reservedStrips`); a live
  section stands only where the bar pass draws a bar
  (`pocketPlate.slots`). The pocket's strip enters `layoutBounds`
  only through `shelfReservation(in:on:pocketAtRest:)`, an edge
  reserving the deepest strip it is asked for
  (`ShelfReservation.depth(of:)`).
  The pocket's handle rests `PocketHandleView.restDepth(of:)`
  deep, held or empty alike: give it no held depth (#3480). Its
  tab, its risen frame's gap and its rise travel take a bar handle's
  `ShelfHandleSpec.depth(of:)` on its screen's shelf, through
  `PocketHandleView.tabDepth(of:)`, never a depth of their own
  (`HandleThicknessWiringTests`), and the handle's band and room
  stand flush on the edge, taking no outer margin through
  `KiwiCore.pocketOuter`, which gives one to the whole mark alone
  (#3696, `PocketHandleFlushTests` ▸ `tabMatchesTheBarHandle`); neither handle reserves anything, only the whole mark
  does (#3349, #3361, `PocketReservationTests` ▸
  `autoEdgeReservesNothing`, `PocketReservationCoreTests` ▸
  `wholeFollowsTheRest`).
- **A Show write that moves `shelfReservations` owes a pass, and
  one that moves none a repaint**: the pocket reaches the bounds
  through the one `TilingSettings.pocketRests`, read from the
  settings the bounds are asked of, never `pocketStands`, so a
  drag, a play or the list never retiles — which
  `shelfReservations` reads too, and its `kiwishelf.*` verb
  takes the bar writes' reservation comparison in `layoutCommand`
  (`PocketReservationCoreTests` ▸ `capacityMovesTheBounds`,
  `sectionMovesNothing`).
- **A play lights the standing pocket; a count change lights it only
  where no play runs** (#2776): `playBriefPocket` schedules
  `PocketPlateOverlay.light` on `DeferredTasks.Key.pocketLight`, and
  `show` skips its count flash while `playing` names the display, so
  one event lights once (`PocketBareMarkTests` ▸ `lightShowsFull`).
- **Every pocket panel — the section and the handle — stands at
  `BarPanel.pocketLevel`, a level above the shelf's, and is never
  lowered to it**: a click fronts the shelf's panel within its
  level, which under Full spans the pocket's slot (#2776; the drag
  markers sit at window level since #2797,
  `PocketBareMarkTests` ▸ `sectionStandsAboveTheShelf`,
  `PocketHandleTests` ▸ `dragRises` for the handle during a drag;
  at rest, review's). Within a shared level the
  overlay orders it above itself (`ShelfPocketPiece.orderIn(above:)`,
  `ShelfPocketPanelTests` ▸ `ordersAboveTheShelf`).
