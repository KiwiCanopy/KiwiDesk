---
paths:
  - "Sources/KiwiDeskCore/Layouts/CellPlates.swift"
  - "Sources/KiwiDeskCore/Layouts/PlateOpening.swift"
  - "Sources/KiwiDeskCore/Layouts/BspPlateFit*.swift"
  - "Sources/KiwiDeskCore/Layouts/SplitCeiling*.swift"
  - "Sources/KiwiDeskCore/Layouts/SplitOverflow.swift"
  - "Sources/KiwiDeskCore/Layouts/RunCover.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Plate*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+PlacedFrames.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SpaceDesk.swift"
  - "Sources/KiwiDeskCore/App/PlateFitLedger.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CellPlates.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PlateFit*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PlateButtons.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MouseWarp.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+WindowActions.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutSystem.swift"
  - "Sources/KiwiDeskCore/Layouts/TrackLayout+Domain.swift"
  - "Sources/KiwiDeskCore/Layouts/RunZone.swift"
  - "Sources/KiwiDeskCore/Layouts/GridLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/BspLayout*.swift"
  - "Sources/KiwiDeskCore/Tiling/BspSplit.swift"
  - "Sources/KiwiDeskCore/Tiling/DragTarget.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCrossingCoordinator.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+RunRest.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragMove.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragEmptyZone.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MinWindowSize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeLimits.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeBspSplit.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRetile.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Retile.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRaise.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SizeBounds.swift"
  - "Sources/KiwiDeskCore/Tiling/MotionGate.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+SheetFocus*.swift"
---

# Cell plates and issued frames

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **In a layout that plates — the one
  `CellPlates.applies(to:)` — an app's minimum never moves a
  cut, a count, a ratio or a track (#3808), save BSP's borrow
  below (#3822)**: every reader of
  the shape or the sizing there — BSP's count trigger and chain
  thickness, a run's plan (`RunZone`), Grid's cap and track
  floors, Track's `geometricCap` and track-floor heal, and the
  press clamp (`effectiveMinSize` and `plannedMinSize`, through
  `tilesInPlatingLayout`) — reads `min_window_size` alone.
  Whether a cell shows its window is the one `CellPlates.cells` verdict
  against `LayoutContext.plateFloor` — the corroborated learned
  floor raised to the least refusal (#2774), and the setting
  on a forced pass, which asks every window at its cell so an
  apply never leaves one plated, and for a traveler (#944). The issued frames
  (`CellPlates.resolve`), every reader of what a pass parks
  (`TilingEngine.platedParked`, beside `RunCover`) and the
  plate overlay take that verdict; a new reader asking whether a
  window shows in its cell takes it too, never a floor compare
  of its own, and a new layout that plates joins
  `CellPlates.applies` rather than a mode list beside it
  (`CellPlatesTests`, `PlateOpeningTests`,
  `ResizeRefusalAppBoundTests` ▸ `platedFloorIsTheSettings`).
  A plated window parks under its plate, or, while it holds the
  global focus, opens at its own size through the pure
  `PlateOpening.frame`; which window opens is the one
  `LayoutContext.plateOpener`, and the overlay draws a plate for
  every plated window the pass did not open, never a focus read
  of its own. A focus that opens or folds a plate owes a pass:
  both focus doors ask the one `focusCrossesPlate` after their
  other arms, so a pass they already run decides it
  (`PlateOpenKeepTests` ▸ `focusCrossesThePlate`,
  `CellPlateWiringNeedleTests` ▸ `focusCrossingPlateRetiles`).
  An opened window stays where it opened while its cell and
  size hold: the ledger's `openAt` records an unheld open or a
  play's target, never a hold's park, and reaches the next pass
  as `LayoutContext.plateOpened` for its opener alone, never a
  re-pick (`PlateOpenKeepTests`). A change to where an opening
  lands goes through `PlateOpening.frame`, whose docstring owns
  the tie order, and `PlateOpeningTests`. A change between live,
  parked and open
  is held on the window's last frame until its plate covers it
  (`TilingEngine+PlateMotion`, the timing `BriefPocketPlan`'s),
  and a window under a hold takes no corroboration probe, since
  a resize would show past its plate. A forced pass holds and
  plays nothing, and the pass a play's cover releases runs past
  the motion gate through `MotionGate.exemptingWatchedPlay`,
  since the user is watching it, never `exemptingSwitch`, which
  would forgo the settle probe its instant asks owe
  (`MotionGateOwedWriteTests` ▸ `watchedPlayIsNoSwitch`). The plate
  panel stays on its window's Desktop (`StickyOverlaySpanTests`
  ▸ `cellPlateStaysOnItsDesktop`). A new per-window plate record
  is a `PlateLedger` dictionary, which `forgetPlate`,
  `rekeyPlate` and the recording pass's `sweepPlates` reach
  (`PlateLedgerTests`); the engine's gone, rekey and stash
  paths call the first two.
  **A sheet opens a plated window only on a close mark (#3876)**:
  `pressClose` mints it, after its guards and ahead of the off-main
  press, and only for a standing plate; the sheet spends it, an
  app's refusal of the press drops it, `forgetPlate` and
  `sweepPlates` clear it, `rekeyPlate` carries it, and
  `plateCloseBound` expires it, never opening anything. The open
  spends the mark before any other check, so a refusal still ends
  it, and stands down where a press or a focus move came after the
  mark, as the other owed focuses do; the loop asks
  `SheetFocus.awaits` before any AX read. A focus that leaves and
  returns inside the bound reads as no act, an accepted residue:
  never answer it with `WorkspaceManager.keyWrites`, which our own
  re-asserts move. A
  new door that opens a window under a sheet reads that mark,
  never a focus or a timer of its own (`PlateSheetOpenTests`,
  `PlateSheetMarkTests`, `SheetFocusWiringTests` ▸
  `closeMarksBeforeThePress`). KiwiHub's ⌘W mints none: its
  `jumpClose` leaves the window under its plate, since opening it
  would leave KiwiHub, whose ↩ goes there (#3951).
  **BSP's one exception is the borrow (#3822)**: a plated cell
  takes spare room across the nearest cut on each side of its
  short axis, trailing first, through `BspPlateFit`, written as
  each moved split's session ratio; a cut beyond those two never
  moves, and no move changes the layout's splits or run
  (`BspPlateFit.Shape`, `BspPlateFitBoundTests`). That is the
  borrow's cap, read off the laid-out result, so it is the one
  ratio door that writes through `writeBspSplit` and never
  `writeCappedBspSplit`, whose clamp would store a ratio past
  what the layout draws. A new
  borrow shape owes a ruling on #3822. It runs only
  at a tiled-arrangement change. An event fits in
  `KiwiCore.handle` only where its retile runs, ahead of it
  (`fitPlates(after:…)`, the Spaces it leaves read before the
  fold); an act wraps its write in `fittingPlates`, which fits
  only Spaces whose tiled members changed, so a reorder fits
  nothing. Every fit files its Spaces in
  `PlateFitLedger.eventFits`, which the event's rebase
  carries, so a fit by an act inside a handler joins the step
  too. The fit reads the provenance `handle` resolved and waits
  on no hold: it is no `settleArrival` consumer, and an arrival
  whose create trails it fits at the next change, which is the
  accepted residue, never a precedent for skipping that arm. A
  new window's open owes one late fit, filed by `oweOpenFit` in
  `PlateFitLedger.opens` and paid by `fitOpenedPlates` at the
  head of every retile outside a user act's undo step, while the
  open's settle lasts and its Space's tiled order, session
  sizing and top undo step stand; a door that should
  void it changes one of those, never the ledger beside it
  (`BspPlateFitOpenTests`). A subrole or overlay change fits
  nothing (`PlateFitWiringNeedleTests` ▸
  `subroleAndOverlayNeverFit`). A new door that changes a
  Space's tiled set joins one of those, and a door that must not
  fit — a reveal, a re-track, a swap or `fileTrade`, a profile
  apply, a resize — calls neither (`PlateFitWiringNeedleTests`
  counts the callers; `BspPlateFitEventTests`,
  `BspPlateFitActTests`, `BspPlateFitUndoTests`).
- The residue — what a window's refused size leaves of its slot
  ([state-and-layout-size-bounds.md](state-and-layout-size-bounds.md)) —
  and the plates land on the frames the retile ISSUES
  (`TilingEngine.placedFrames`, through `SplitOverflow.placed`
  and `CellPlates.resolve`), never inside the layout
  algorithms, which stay pure. **A pass produces
  TWO frame sets, and a new reader says which it takes**: a
  reader that CLASSIFIES slots — a side, a drop target, a
  neighbour, a cascade order — keeps `calculatedFrames`, and one
  that acts on where a window IS — a cue drawn on it, the
  unsolicited-resize check — takes `placedFrames`, because an
  inward or opened frame overlaps its neighbour by construction
  and a parked one sits at the hide corner, so a classifier
  handed either reads a pile (`BspSplit.sides` dropped both
  windows of an overlapping pair that way), while a cue handed
  the slot draws beside the window.
  `FrameSetReaderCensusTests`' `allowed` map is the one copy of
  who reads which and why. The issued set carries one float, a
  maximized one's fill (#3036), so a new issued-set reader rules on
  that entry rather than reading every key as a tile. The stack
  zone's own shares stay out (#944). `SplitOverflowTests` holds
  the post-pass and `CellPlatesTests` the plates; the ruling is
  `docs/design-decisions.md` ▸ *An app's minimum plates a cell,
  never moves a cut*.
  **A learned CEILING's slack is shared on the same issued
  frames, never in a store (#3217)**: `SplitCeiling`, called from
  inside `SplitOverflow.placed` ahead of the inward pass, lets a
  container whose every member is capped yield, down to its
  members' combined ceiling, to a neighbour that can grow — a
  Stack column and each window in it, a BSP split's two sides,
  a Grid column and row. A member with no ceiling keeps the
  container's share, a forced pass stands it down, and no ratio
  or weight is written, so a forgotten ceiling hands the slack
  back on the next pass; the ruling is in
  `docs/design-decisions.md`. An arm answers nil, leaving the
  slots, wherever a zone runs or piles and wherever no span
  moves, so a new layout or container joins it there and
  re-derives its structure from the layout's own doors, never a
  copy of their walk. This is a second way the two frame sets
  part: a receiver draws over part of the yielder's slot without
  any overlap, so a reader that aims the pointer at a window or
  hit-tests its drawn edge (the mouse warp, the resize-press
  test) takes `placedFrames`, while a drop target keeps
  classifying slots and a drop over that strip lands on the
  yielder — the accepted residue (`SplitCeilingTests`,
  `SplitCeilingLayoutTests`, `SplitCeilingShareTests` ▸
  `wiredIntoIssuedFrames`, `FrameSetReaderCensusTests`).
