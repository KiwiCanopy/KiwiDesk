---
paths:
  - "Sources/KiwiDeskCore/Bar/ShelfRevealer*.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfReveal.swift"
  - "Sources/KiwiDeskCore/Bar/MacEdges.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfReveal*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfHandleTarget.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPill.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketApproach.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfEdge*.swift"
---

# Revealing a hidden bar

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **A reveal names a bar**
  (`ShelfRevealer.Key`): a shortcut shows only its own, a `hidden`
  bar's target has no approach, and the bars an edge draws this
  pass are the one `ShelfRevealer.drawn`, which the live plan hands
  `shelfPlans` (`ShelfRevealPerBarTests`). A shortcut on a bar
  that reads `always` — stored so, or `auto` beside an `always`
  sibling, judged by the one `TilingSettings.autoReadsAlways`,
  which Settings' note asks too — refuses through the
  refusal-pill door's shelf twin,
  `flashRefusalPill(near:on:edge:text:symbol:)`; a `hidden` bar's
  timed pin ends hidden, since no hover can retract it. A
  shortcut's pin is the one phase that outlives its target: `sync`
  keeps it across a pass that files no such bar (a Space whose
  layout has none) until the next toggle, its timeout, or the bar
  filed on another edge of its screen, and `pinEnded` drops it
  unseen; a pin with no timeout on a screen that left stays until
  `stop()`, the accepted residue, since a toggle needs a target.
  A reader asking about a bar drawn this pass, or a
  sibling's, filters on `targets`, as `yields` does, never on the
  phases alone (#3481, `ShelfRevealPinCarryTests`). **A
  window drag's move opens only an `auto` Space Bar** — its push
  or approach dwell, never the drag's start — and holds or retracts
  any shown bar as a move does; the revealer's own monitors hear
  it through the one `ShelfRevealer.heard` mask, never a second
  monitor or tap, and a left drag counts only while the core's
  one `windowMoveInFlight` — the pocket plate's move verdict asked
  of the live gesture — says a window moves, never a re-derivation
  in the revealer
  (#2795, `ShelfRevealDragTests` ▸ `dragLeavesTheAppBar`,
  `ShelfRevealDragTests` ▸ `nonWindowDragIsUnheard`,
  `ShelfRevealDragTests` ▸ `moveEndsWithItsGesture`,
  `ShelfRevealWiringTests` ▸ `liveArmsHearTheDrag`,
  `ShelfRevealWiringTests` ▸ `windowMoveIsWired`).
  Whether a hiding bar is shown is asked of `ShelfManager.reveal`
  per bar in `updateBars()`, and a second shown-answer
  beside it is review's; a FORCED reveal is the revealer's one
  `heldOpen`, read only inside `reveal(of:)`, session-only,
  refusing a shortcut while set and released by its owner on
  leaving and by `stop()` — the tour's looks step its one
  holder, through `KiwiCore.holdBarsRevealed` (#2515,
  `ShelfRevealHoldTests`, `OnboardingBarsTests`); its pointer monitor and location are
  seams both `makeTestCore` twins pin (`MouseButtonSeamGuardTests`,
  `ShelfPanelPinTests` the handle panels), the handle lets
  the mouse through (`ShelfAutoHideCoreTests` ▸
  `handleIgnoresTheMouse`), and its timings are
  `ShelfRevealerTests`'. **What holds a reveal although the
  pointer left is the one `ShelfManager.surfaceHolds`** — the peek
  anchored on that shelf's panel, or a menu anchored on it — wired
  once in Bootstrap, and a new surface a shelf opens joins it there
  (`ShelfAutoHideLifetimeTests` ▸ `menuHoldsItsShelf`,
  `ShelfRevealWiringTests` ▸ `holdIsWired`). **`updateBars()` hands
  the revealer its hiding shelves before `syncShelves`**, on both
  paths, since a kept hiding shelf's panel is judged against this
  pass's targets (`ShelfRevealWiringTests` ▸ `revealerSyncsFirst`,
  `ShelfAutoHideLifetimeTests` ▸ `keptBetweenReveals`).
- **Ask whether macOS owns an edge only through the revealer's
  `macEdges` seam over `MacEdges`**, read once per approach entry and
  never cached past its leave: the Dock through `MacEdges.dock`, the
  menu bar through the one `GeometryUtils.menuBarAutoHides`, never a
  Dock or `_HIHideMenuBar` read of its own; both `makeTestCore` twins
  pin the seam `.none` (`MouseButtonSeamGuardTests`), and a pointer on
  the outermost row of an edge macOS owns cedes the approach,
  cancelling every timer of the revealer's until the pointer leaves
  it (`ShelfRevealApproachTests` ▸ `macOSEdgeCedes`,
  `ShelfRevealApproachTests` ▸ `dockEdgeIsRead`). **A push counts
  only on a free edge: one the handle's area touches and no other
  screen continues past along the bar's run** — a production
  approach is built through the one `ShelfRevealer.Target.along`
  — the memberwise init is private, and a `hidden` bar's target
  takes `Target.hidden` —
  and the neighbour test is the one `HidingShelves.continues`,
  handed the run (`ShelfHandleEdgeTests` ▸ `innerEdgeIsNoPush`,
  `ShelfHandleEdgeTests` ▸ `filingAsksTheNeighbours`). **Write
  the approach state — `fills`, `ceded`, `owned` and the timers —
  only in `Bar/ShelfRevealer*.swift`**; a reader elsewhere reads, and
  a writer outside them is review's. Report a cleared fill through
  `onChange`, whether the phase changed or not (#3383,
  `ShelfRevealPocketKeyTests` ▸ `clearedFillReports`); `sync`'s
  forget reports nothing, since it runs in the pass and a key it
  forgets is no handle the pocket reads a fill for.
