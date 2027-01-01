---
paths:
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay*.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfPanel.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfSection*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPanel.swift"
  - "Sources/KiwiDeskCore/Bar/BarPlate.swift"
  - "Sources/KiwiDeskCore/Bar/BarHoverHit.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Panel.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Panel.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Hover.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfDividerHandle.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfCountView.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfStrip.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfFrames.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfDivider.swift"
  - "Sources/KiwiDeskCore/Bar/HostedShelfView.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookCardShelf*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookCardDesk*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RestingShelves.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceShelf.swift"
  - "Sources/KiwiDeskCore/App/SpaceShelf.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceShelfPicture.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverview*Shel*.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverviewBars.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverviewController+Drawing.swift"
---

# The shelf's panel, plate and sections

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## One shelf panel per area and edge draws the plate; the bars draw sections

Two panels each painting a plate put two fills and a seam on one
strip, and a plate a bar drew for itself could not know where the
other section ended. So the surface is the shelf's and the bars
render content into it (#1517). A screen split into areas (#3517)
shows one Space per area, so a bar per screen would show several
shown Spaces at once and an App Bar could follow only one of them:
the unit a shelf is built for is the AREA, an unsplit screen being
its one area (#3517 ruling 30). What a shelf reads of the screen
stays physical. Obligations:

- **The panel, the ONE plate and the section divider are
  `ShelfOverlay`'s, one per area and edge — one while the bars
  share an edge, two while they are split (#1731), keyed by
  `ShelfManager.Key` (a `PlacementID` and an edge) and retired
  when an edge empties; each bar manager keys its overlays by the
  same `PlacementID`; a bar
  overlay renders its section into its `root` and paints no
  plate.** `ShelfSplitDriverTests` holds the two shelves and the
  re-fuse. A shelf carries the sections its plan placed on it
  (`ShelfStrip.carriesSpace` / `carriesApp`), never a second
  reading of the bars' edges (`ShelfSplitDriverTests` ▸
  `splitDrawsTwoShelves`). An edge move need not glide: the
  panel is keyed by its edge, so a moved shelf arrives. Whether a plate
  draws at all is the one `KiwiShelf.drawsPlate`: Boxed paints a
  box per item — glass per item where Liquid Glass is on — and no
  plate beneath, solid or glass. The glass plate sits BEHIND the
  section strip and hosts no view but its tint, so the
  no-reparent obligation in
  [bars-glass-hosts.md](bars-glass-hosts.md) holds for it by construction.
  `ShelfOverlayTests` holds the joined plate, ▸ `plateModes` Full
  and Boxed, and ▸ `dividerInTheDrawnGap` the divider; no suite
  scans a bar overlay for a plate of its own, so a section growing
  one is review's.
- **The shelf panel takes the drawn plate or runs, never the
  strip (#2497).** A panel takes every press inside its frame —
  a `hitTest` answering nil passes nothing on, and
  `ignoresMouseEvents` is whole-window — so the clear strip beside
  a hugging plate ate the clicks meant for the windows under it.
  At rest the panel covers the one `ShelfOverlay.restingRoom`: the
  plate, under Boxed the span of the sections' plate asks
  (`plateAsks`, the plate's own input), which hold their boxes,
  counts and fades, at the strip's whole depth; the content keeps
  strip coordinates inside it, so no section's arithmetic sees the
  room. A plate glide whose resting room moved holds both ends
  until it lands (`holdRoomForGlide`) and one that moved none
  holds nothing; a reveal or retract opens the room of the motion
  it resolves to (`openRevealRoom` over
  `BarMotion.resolvedReveal`) until its own landing — a slide's
  run out over the margin, a grow's plate and hovered mark, an
  unfold's those grown by its springs' swing along the edge
  (`ShelfUnfold.room`), a fade's none — and a leave that cuts a reveal short clears it, or
  the room never settles.
  `ShelfPanelRoomTests` holds the rest — a fitting run, an
  overflowing one, Boxed, a side edge, an unchanged refresh —
  `ShelfPanelRoomMotionTests` the glide, the slide and the cut
  reveal, and `ShelfAutoHideCoreTests` ▸
  `revealedPanelTakesThePlate` a pinned reveal through the
  drivers. A piece drawn outside its run's plate ask is clipped
  at rest, and noticing one is review's.
- **Wire a section's `onRendered` in `ShelfManager.sync` alone,
  and place each section at the slot it drew into
  (`shownStrip`)**, never at a plan slot read beside it: a
  section re-renders on its own — a page, a wheel, a drag — and
  a slot derived elsewhere leaves the plate trailing what the
  section drew. `ShelfFollowTests` ▸ `relayoutHeld` holds the one
  ordering hazard (no relayout against the old plan while
  `updateBars` syncs); the single wiring site is review's.
- **Re-read every bar view's hover from the resting pointer at
  the tail of `ShelfManager.relayout`** (#1665), through the one
  `BarHoverHit.ownsPointer`, never trust an enter/exit pair alone:
  a render or a placement moves a view out from under a resting
  pointer and AppKit sends no exit, so the hover fill stayed on a
  chip after a click re-laid the bar. The relayout's tail is the
  one point where both sections and the panel are placed, so a
  new hover-bearing bar view joins that sweep, and its event path
  and the re-read share one gate (`SpaceBarStuckHoverTests`,
  `ShelfWiringSeamTests` ▸ `itemsGateHover`); the pointer read is
  a seam `makeTestCore` pins (`MouseButtonSeamGuardTests`). A hit
  test of a bar panel's content root takes a point in the root's
  SUPERVIEW coordinates — a window point, as the panels' press
  routing hands it — never one converted into the flipped root,
  which mirrors y where only a side bar's stacked items can see it
  (#3414, `BarHoverHitSideBarTests`).

## A look card hosts the live shelf, never a sketch (#3777)

A look picker card shows the shelf only through
`KiwiCore.lookCardShelf`, measured by `shelfPlans` on the screen
`lookCardDesk` reads its region from, so its strips lie outside
the region the windows fill (`LookCardShelfTests` ▸
`stripsLeaveTheRegion`). Obligations:

- **A hosted shelf (`ShelfOverlay.hosted`) makes no panel, its
  pieces' included**: it mounts no pocket, and a change to `show`
  keeps every panel read behind the optional the hosted branch
  leaves nil (`LookCardShelfTests` ▸ `makesNoPanel`,
  `LookCardShelfTests` ▸ `hostedMountsNoPocket`).
- **A section is placed through its one `section`**, the live
  shelf's `relayout` and `HostedShelfView`'s alike, never a `Section`
  built beside it; a second construction is review's, since nothing
  scans for one.
- **A card's bar names an app, never a window**: its App Bar items
  carry no title (#3719, `LookCardShelfTests` ▸ `namesTheApp`),
  and neither does the Space Bar's front-app segment
  (`LookCardShelfTests` ▸ `frontAppNamesTheApp`); an Auto bar draws as if revealed (owner 2026-12-02,
  `LookCardShelfTests` ▸ `autoShowsRevealed`).

## The overview draws a Space's own bars (#4528)

`KiwiCore.spaceShelf(of:)` answers what a Space shows at rest as if it
were in use, and `SpaceShelf.picture` draws one bar of it as a still
picture. Obligations:

- **Put no live bar into the overview**: with five Spaces in view they
  halve the opening's frames, with or without glass (measured
  2027-01-01, `SpaceOverviewSeamTests` ▸ `noLiveBars`).
- **Take the glass off in `spaceShelf(of:)`, before any content is
  built, through `LiquidGlassGate.flat`**, so the plate and both bars
  wear one shelf and Reduce transparency shares the field list
  (`SpaceShelfPictureTests` ▸ `standsDown`, `SpaceShelfPictureTests` ▸
  `noColour`, `SpaceShelfPictureTests` ▸ `noGlass`).
- **Swap `state` in `spaceShelf(of:)` alone, and build values only
  inside the swap**: a new reader of another Space's bars goes
  through it (`SpaceOverviewSeamTests` ▸ `oneStateSwap`). A swap
  spelled another way, or a write beneath `restingShelves`, is
  review's.
- **Count a bar as the desk draws it at rest**: always visible there,
  or sharing its edge with one that is (owner 2027-01-01,
  `SpaceShelfTests` ▸ `alwaysOnly`, `SpaceShelfTests` ▸ `sharedEdge`).
- **Put what the draw reads into the value, `BarDrawEnvironment` or
  `SpaceShelfPicture.Key`, and have its change reach
  `SpaceOverviewModel.oweShelves` or a `reload`**: keys are compared
  only once bars are owed, and an equal one draws nothing again
  (`SpaceShelfPictureTests` ▸ `redraws`, `SpaceOverviewShelvesTests` ▸
  `appearance`, `SpaceOverviewShelvesTests` ▸ `displaySettings`).
- **Draw at most one bar per tick, only for a Space in view, and show
  a Space's bars once all are drawn**
  (`SpaceOverviewShelvesTests` ▸ `wholeSets`,
  `SpaceOverviewShelvesTests` ▸ `oneATime`,
  `SpaceOverviewShelvesTests` ▸ `noBars`,
  `SpaceOverviewShelvesTests` ▸ `readBetween`,
  `SpaceOverviewOpeningTests` ▸ `barsAhead`); the Spaces the screens
  show are built before the first frame
  (`SpaceOverviewOpeningTests` ▸ `firstFrameBars`).
