---
paths:
  - "Sources/KiwiDeskCore/Layouts/RunZone*.swift"
  - "Sources/KiwiDeskCore/Layouts/RunCover.swift"
  - "Sources/KiwiDeskCore/Layouts/ZoneRun.swift"
  - "Sources/KiwiDeskCore/Layouts/ScreenNeighbors.swift"
  - "Sources/KiwiDeskCore/Layouts/BspLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/GridLayout+Run.swift"
  - "Sources/KiwiDeskCore/Layouts/MonocleLayout.swift"
  - "Sources/KiwiDeskCore/Layouts/ScrollingLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutContext*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutSystem.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Park*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Stash.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+StashRestore.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+PlacedFrames.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SpaceDesk.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+MonocleShown.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+RunRest.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+ScrollRest.swift"
  - "Sources/KiwiDeskCore/Tiling/BspSplit.swift"
  - "Sources/KiwiDeskCore/Models/RunSize.swift"
  - "Sources/KiwiDeskCore/Models/Space+Sizing.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RunNavigate.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeRun.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeBsp*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Issue.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Areas.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ZOrder.swift"
  - "Sources/KiwiDeskCore/Layouts/ScrollRow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ColumnResize.swift"
---

# Overflow runs and parked windows

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- A context site that **materializes scrolled-out scrolling
  frames — or monocle's or a scrolled run's parked frames (#881,
  #2235) — threads `screenNeighbors`** (#878), and a park or an
  unpark the layout loop issues snaps on every pass through the
  one `TilingEngine.parkSnaps` (`RunParkSnapTests`). A layout
  parks against `LayoutContext.parkBounds`, the screen's
  unreserved visible frame the stash parks against and
  `looksStashed` judges, never the shelf-reserved `bounds`, or a
  park reads as no park (`RunParkSnapTests` ▸
  `parkBoundsAreTheScreens`). A park frame, from a layout or the
  stash, is `TilingEngine.stashFrame`'s, never a corner x
  spelled beside it: every parked judge rebuilds its target
  through that function, so a hand-spelled x reads as parked
  while it drops the left corner's whole-x rounding
  (`StashLeftPeekTests`, #2753); a bottom-left park in the issued
  set is laid at the width the window draws where that is wider
  than the ask, through the one `parkingAtDrawnWidth` in
  `placedFrames`, never at the issue door, so every reader of where
  a window is agrees with what is sent (`ParkDrawnWidthTests`,
  #2759); a window already at its park is skipped on a re-issuing
  pass too (`RunParkSnapTests` ▸ `liftedParkIsKept`). A
  z-order restore or gate that judges frames computed now leaves
  out what `parkedByRun` names — `TilingEngine.parked(_:cover:)`'s set,
  the one derivation of what a layout parks, which a reader calls
  and never copies (#4017) — and a classifier of the last
  pass's slots takes `shownSlots()` (`RunRestWiringTests`); a
  run's two ends are written together — by `persistRunHeads`
  after a pass (▸ `retileKeepsTheTail`), through `RunZone.ends`
  at a resize write (#2709). A layout joins the runs through
  `RunZone.zones` alone, its zones naming their role through
  `RunZone.ordinal` where a window can change role among them
  (#2709), and a run reader — the focus step
  (`runStep`), the park keep beside the inward post-pass, the
  readers above — reads a `RunCover` (the recorded one, or
  `RunCover.of` on a pass that records none), never a list of
  layout modes; a mode write clears every sizing store — the
  session ratios, `Space.resetSizing`'s set
  (`SpaceSizingCensusTests`) and the shares on departure records
  (`forgetDepartedShares`), which every run reads — never a
  list of the modes it leaves or
  enters (#2541, the #458 reseed). A layout whose stored ratios
  sit beside a run — BSP's chain (#2542) — routes every ratio door
  (the keyboard press, the mouse drag, the capped writer)
  through the run first: a press or drag along the
  chain takes the run's step through the one `resizeBspChain`, and a
  side classifier counts the chain as one block at its region
  through `BspSplit.sides(…, chain:)`, never its members' slots,
  so no ratio moves for a window no ratio places
  (`BspRunCommandTests`). Outside the chain, every BSP ratio door
  takes its split from the one `BspLayout.splitOwner` and writes
  it through `writeCappedBspSplit`, keyed by the window that owns
  it (#3672, `RunPushCommandTests` ▸ `trailingDragMovesOwnSplit`):
  a door resolving a split of its own, or writing the shared
  ratio for a tiled focus, moves a split the resize did not name.
  A new scrolling layout then needs no
  second wiring (`GridRunCommandTests` ▸ `focusStepsIntoTheRun`
  holds Grid's focus step; that no mode list returns is
  review's):
  `TilingSettings.context` defaults the flags to all-open (the
  single-screen verdict), and nothing scans for the omitted
  parameter, so a new site that computes real scrolling frames
  without threading the engine's per-retile detection
  (`ScreenNeighbors.detect` over the `allScreenBounds` topology
  seam) silently reverts every edge to open — the #878 defect
  returning without a red. `layoutInput` is the threading site;
  capacity probes, bar-strip carves and schematic previews
  rightly omit it and get every edge open. The wall verdicts
  are an input detected fresh each retile, never a cache —
  which is also why a stash or corner consumer reads the same
  seam rather than enumerating screens itself. And a park
  corner comes from the one scorer over the screen rects,
  `TilingEngine.optimalHideCorner(for:among:)` — the stash
  asks it, `detect` stores its answer for a layout's park
  (#881, #3335), read through
  `TilingEngine.optimalHideCorner(neighbors:)` — never from the
  edge flags, which answer a screen stacked above another
  differently (`ParkCornerScoringTests`).
  `ScreenNeighborsPlumbingTests` pins the threading and the
  default; `ScrollingBlockedEdgeTests` the clamp forms.
- **A Scrolling column plates nothing: a member's learned minimum is its
  floor in the run (#4619).** A cell plate answers a cell that cannot
  grow, and the column has its "+n" instead.
