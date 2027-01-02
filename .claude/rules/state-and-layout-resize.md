---
paths:
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RatioWriters.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResetLayoutSizing.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+WeightHeal.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+HealStandDown.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloorHeal.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TrackResize*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+BspCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+StackCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+GridCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TrackCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScrollCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RevertSessionShadow.swift"
  - "Sources/KiwiDeskCore/Commands/ResizeRefusal*.swift"
  - "Sources/KiwiDeskCore/Tiling/MouseResize.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SessionRatioWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+BspSplitSession.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Resolution.swift"
  - "Sources/KiwiDeskCore/Layouts/StackLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/TrackLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/GridTracks.swift"
  - "Sources/KiwiDeskCore/Layouts/GridLayout*.swift"
  - "Sources/KiwiDeskCore/Layouts/RunZone*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SizeLimitPill.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ResizeRefusals.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ApplySettlePass.swift"
  - "Sources/KiwiDeskCore/Models/SessionRatios.swift"
  - "Sources/KiwiDeskCore/Models/BspSplitRatios.swift"
  - "Sources/KiwiDeskCore/Models/Space+Sizing.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SizeBounds.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutContext+LearnedFloor.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/Tiling/MotionGate.swift"
  - "Sources/KiwiDeskCore/Tiling/SizeBoundLearner.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Issue.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MotionCause.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TrackSwap.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+TrackCapacity.swift"
  - "Sources/KiwiDeskCore/Models/Space+Track*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ColumnResize.swift"
  - "Sources/KiwiDeskCore/Layouts/ScrollSlotDomain.swift"
---

# Interactive resizes

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **What counts as SIZING is stated where the store lives, and
  a resize never writes the authored override (#764).**
  `Space.resetSizing` clears the sizes the Space holds (its
  docstring and `SpaceSizingCensusTests` name them) and the
  session ratios' clearing doors
  in `KiwiCore+SessionRatioWrite` clear the per-Desktop layer
  (#2921); `reset_layout_sizing` is a loop over both — the active
  Space or one by id on the Desktop shown, or `all` on every
  Desktop (`ResetLayoutSizingScopeTests` the Space scope,
  `SessionRatioDesktopTests` ▸ `resetScopes` the Desktop scope),
  drops the shares absent windows hold (`DepartedShareTests`),
  names no size field itself, and a resize store kept outside
  `Space` is cleared through a `KiwiCore+SessionRatioWrite`
  clearing door, which the verb calls, since
  `SpaceSizingCensusTests` sees `Space`'s properties alone —
  and touches
  `TilingSettings` not at all. A resize path writes through
  `KiwiCore+SessionRatioWrite`'s `write*` and never an
  override's size field, and the overlay in
  `TilingSettings+Resolution` reads the layer AHEAD of the
  override — `SessionRatioOverrideTests` ▸
  `resizeLeavesTheOverrideAuthored` and
  `everyOverlayLineReadsSessionFirst` pin the precedence, the
  #933 bullet below the writers' route — so the override is the
  authored value the reset returns to by dropping the layer;
  the argument, and the rejected snapshot, are
  `docs/design-decisions.md` ▸ *A reset of layout sizing*. An
  explicit per-space `_override` setter clears that space's
  session field through the one `clearSessionRatios(for:)`
  door, or the write visibly does nothing (#383's trap one
  layer down): `SessionRatioOverrideTests` ▸
  `overrideSetterClearsShadow` and
  `allOverrideSettersClearTheirField` hold the four setters,
  and `SessionRatioSeamTests` holds the store and its writer to
  the seam file and every overlay read to the one
  `sessionRatios(of:)` door, which each resolver requires. A stored
  property added to `Space` is classified by
  `SpaceSizingCensusTests` — cleared by `resetSizing`, or named
  structure with its reason — or it reds; a new resize knob
  owes a `SessionRatios` field, its overlay line and its two
  setters' clears BY HAND, since `SessionRatioTests` ▸
  `fieldCountPinsTheMirrors` counts the fields alone. A
  cleared weight can change
  which windows overlap, so the verb records the track restore
  through `requestZOrderRestoreAfterDispatch` gated on the one
  `activeTrackOverflows` predicate — never `scheduleZOrderRestore`
  or the immediate arm, since its retile is the dispatcher's
  trailer and an arm ahead of it runs off the pre-reset frames
  (#153, `ResetLayoutSizingZOrderTests` the pending restore,
  `ResetLayoutSizingWiringTests` the absent immediate arm).
- **An interactive resize write goes through the shared capped
  writers (#933).** The keyboard `resize` verb and the mouse
  resize end call the one set of clamped writers — the
  `writeCapped*` family, named by that prefix rather than by a
  file, since it has already outgrown one
  (`KiwiCore+RatioWriters` and `KiwiCore+ResizeScrollSlot`) —
  and, for the WEIGHT stores, the one `resizeStackMember`
  and the one `resizeTrackMember`, which clamp through
  `StackLayout.weightStep` and which the keyboard verb and the
  mouse drop both take (#941, `StackWeightDragTests` ▸
  `dragMatchesTheKeyboardVerb`), and the one `resizeGridMember`,
  which moves a grid edge through `GridTracks.moveEdge` against
  the render's own solver and is the one caller of the raw
  `writeGridWeights` (#763, `GridWeightWriterSeamTests`) —
  never a raw `writeSlotSize`, `writeSplitRatio*`, `writeMasterRatio`, `stackWeights` or
  `trackWeights` write beside a resize call site, which is
  exactly how the mouse `.scrollSlot` drag crossed the floor
  the keyboard path refused. The writers clamp each side at its
  members'
  effective minimums (`min_window_size`, raised by a #677
  learned bound outside a layout that plates, #3808) and cue a
  truncated attempt — a pill on each end
  (the trier names the reason, the blocker marks itself), the
  bounce on the trier
  (`ResizeSizeLimitFeedbackTests`,
  `ResizeNeighborLimitTests`). A keyboard BSP press asks
  `bspPressMoves` before the capped writer and writes nothing where
  the press would not move the focused window the way asked; the
  mouse drop does not ask it (#2969,
  `HeldResizePressTests`). A press that moves nothing names the
  limit that stopped it, a floor (the window's own or a mate's)
  winning over a ratio's or a weight's own limit, and a weight
  writer's limit arm takes the one `cueWeightLimit` (#3643,
  `RunPushCommandTests` ▸ `stackFloorWinsOverTheLimit`). Along a run's scroll direction a
  grow pushes instead (#2709): what a press inside a zone laid by
  floor and weight writes is the one pure `RunZone.press`, which
  `resizeInRun` stores whole and a whole-zone weight step a
  neighbour's floor stopped asks through `pushOrCue` before any
  neighbour-minimum cue — a writer refuses no grow the run could
  take, and decides no length, side or pushed window of its own.
  A run's weight step goes through `RunZone.checkedWeight`, which
  judges it against the render's split, since a step that flips
  between the whole split and floor-and-share redraws every share
  (#2967, `RunZonePressPropertyTests`), and against the drawn
  move: a
  run press takes a false `StackLayout.weightSpent` as room to
  move only where the step's drawn change clears
  `RunZone.unchangedTolerance`, and answers a smaller one as the
  weight's limit (#3634, `RunZonePressPropertyTests`). A Track
  or whole-zone weight writer takes
  that verdict from `WeightStepOutcome.spent` and never the bare
  `StackLayout.weightSpent(_:by:)`: the outcome judges by the span's
  share, a run press by the render's redraw, and each caller takes
  one (#3661, `RunPushCommandTests` ▸ `trackNearTheLimitCues`); a
  new writer calling the bare compare is review's, since nothing
  scans for it. A whole-zone
  writer clamps its step at floors no lower than the ones `fitsWhole` plans —
  `KiwiCore.plannedMinSize`, the clamp twin of the floor
  `RunZone` plans at — so a floor input joins both, or a
  step crosses the split; a Grid's fixed cells are exempt, since a
  zone that fits whole draws them (`RunZone.drawsSlots`). The
  Stack writer is guarded (`ZoneWeightDoorTests`); the Track and
  BSP chain writers are review's.
  A press's lengths and the run's two ends are stored in one
  write, and whether a stored length plans is the run's alone
  (`RunZone.honouredSizes`): the render takes it and the persist
  step keeps exactly what it planned (`RunCover.Run.sized`), never
  a predicate of its own (`RunZonePushTests`,
  `RunPushCommandTests`, `RunPushMateTests`). A mouse caller hands
  the edge it moved (`MouseResize.movedSide`), the keyboard
  `.both`. A shrink of an outer edge reaches that writer only past
  the drop's filter, `MouseResize.keepingInnerEdgeChanges`, so the
  filter's required `shrinkTrades` and `press`'s pull both read
  `RunZone.shrinkTaker`: a new way for a zone to hand on a shrink
  answers in `shrinkTaker`, and an axis another door owns — a Stack
  master zone along the split, whose axis moves the ratio — says so
  in `MouseResize.stepsZone`. A test of an outer edge starts at
  `handleDragEnd`, since one from `handleResizeEnd` skips the filter
  (#2970, `RunDragEndTests`, `RunDragEndChainTests`).
  And a weight clamp divides the
  span the LAYOUT divides — the one
  `StackLayout.weightedSpan` copy, kept `minSizeMargin` above
  exact equality — never the raw region span, which crosses
  the layouts' cascade checks by exactly the gaps it ignored:
  that is how #925's clamp still collapsed a
  clamped-at-minimum track space into a pile
  (`WeightStepOutcomeTests`).
  And a write-time clamp is only half the guarantee (#944): it
  validates against the membership at PRESS time, so a track
  session store also rides the retile-time heal
  (`healTrackSessionWeights`, called from `KiwiCore.retile`;
  the math is `StackLayout.healedWeights`) — a NEW session
  weight store joins that heal in the same change, or a
  membership change after a legal write collapses the space
  into a pile the clamps cannot see coming. The one other
  answer is a store whose weights cannot pile its Space and
  whose floor the RENDER keeps through a pure solver that never
  writes the store: Grid's track weights (#763), whose cascade
  is judged on EQUAL cells (`GridLayout.shape`) and whose floors
  are `GridLayout.trackFloors` drawn by `GridTracks.lengths`,
  (`GridTracksTests`, `SplitOverflowTests` ▸
  `gridKeepsTheColumn`). Every reader of Grid's shape — the
  render, the overflow run, the resize — asks
  `GridLayout.shape(for:in:)`, whose cap fits `min_window_size`
  and no learned floor (#3808,
  [state-and-layout-plates.md](state-and-layout-plates.md)). A store taking
  that answer states both halves, and a press on it solves
  against the same render.
  `TrackWeightHealTests` pins the wiring, `WeightHealTests`
  the math; the ruling and the stack-zone residue are in
  `docs/design-decisions.md`. **No split store heals to an
  app's minimum (#3808)**: a BSP ratio and the Stack master ratio
  move only for a press, a drag or a sizing reset, and a window
  whose minimum its cell cannot hold is plated
  ([state-and-layout-plates.md](state-and-layout-plates.md)). A heal
  that writes a ratio, a count or a track size for a learned
  floor in a layout that plates is a new ruling, not a fix. The
  heal stands down on an apply's
  probe, so an explicit apply owes one ordinary pass once every
  window has answered its asks: `retile` arms it for every probing
  pass that runs through the one `oweApplySettlePass`, the body
  re-arms only through it until two looks a delay apart find no
  tracked window moving, and an apply door arms nothing of its
  own, or a Save keeps the reseeded weights until an unrelated
  event (#2785, `ApplySettlePassTests`). A
  per-Space session-store heal asks the one `healStandsDown`
  before it writes, so it never writes from a membership a
  Desktop switch mixed: inside the switch grace it stands down
  and owes that same pass, and while a member is a window no
  shown Desktop hosts — read through the one batch seam
  `DesktopMemory.readOffShown` — it stands down until the member
  goes; the gate never decides membership (#2907,
  `HealStandDownTests`). The scan holds only the heal files it
  names, so a new heal file asking the gate is review's
  (`HealStandDownSeamTests`). A refusal cue is a press's alone:
  a retile plates what does not fit and draws no pill; where
  that lands is [state-and-layout-plates.md](state-and-layout-plates.md)'s.
  And the track count — automatic or a FIXED limit — fits
  `min_window_size` on the cross axis alone, through the one
  `TrackLayout.geometricCap(for:of:)` (#3808,
  [state-and-layout-plates.md](state-and-layout-plates.md)) — while
  the count is only feasibility, so the heal's second pass
  re-shares the track weights until each track draws
  `min_window_size` and no wider
  than its members' corroborated ceiling, read through the one
  `trackCeiling(of:in:)` over `LayoutContext.learnedCeiling` —
  the pure twin of the clamps' `KiwiCore.effectiveMaxSize`, two
  homes until a pure static both can route through
  (`TrackLayout.flooredWeights`, `TrackFloorHealTests`,
  `TrackCeilingHealTests`, #1488) — and the resize clamp reads
  that ceiling too, refusing a grow AT it with the own-maximum
  pill rather than landing a write the heal un-writes
  (`TrackCeilingHealTests` ▸ `growAtCeilingIsRefused`). A
  consumer of the cap takes the render's own input
  through `layoutInput`, never a context built beside it — the
  spawn's and the track-entry seed's fill-then-spill capacity, the
  heal, `track.swap` and the track step passing `mode: .track`,
  since what is drawn now may be the layout a Space is leaving or
  a tiling-off Space's Floating (#4017, #4340,
  `TrackCapacityModeTests`, `TrackTilingOffTests`) — over
  the LOCAL list where it WRITES stored weights, since a
  traveler must not rewrite them (#944) — and a
  retile-time writer runs inside `KiwiCore.retile`'s
  `withForcedPass` scope, the one writer of the pass flag, so
  an apply's render and its heal fold alike, while a press-time
  READER (the resize clamp) takes the unforced verdict, which is
  what the next event pass draws
  (`TrackCapPlumbingNeedleTests`); the ruling is in
  `docs/design-decisions.md`.
  And a track fold consumer holding a `LayoutContext` — the
  render, the heal, the resize clamp, the `track.swap` gauge —
  takes `TrackLayout.renderPartition(of:in:)`, the one assembly
  of the cap and the fold over one list, so a refusal names a
  share the screen draws (#1488, `TrackResizeFoldTests`); a
  consumer with no context in hand at that moment (the swap's
  headless fall-through) takes `TrackLayout.foldedPartition`,
  never a hand assembly of `counts` → `overflowCap` beside it. The hand copy shipped at
  three sites and drifted before the #944 rounds extracted the
  one assembly, and a fourth grew before #1488 extracted the
  cap beside it; nothing scans for a new hand copy, so each new
  consumer owes the routing deliberately — a fold-rule change
  that updates the render and misses a hand copy re-opens the
  exact divergence the extraction closed.
  And **a refusal names a window the write could have MOVED**
  (#1259). The own-minimum wording is owed only to a focused
  window ON the side that could not shrink, so a writer STATES
  that (`focusedIsBinding`, the one discriminator
  `reportResizeRefusal` takes) from its own partition rather
  than inferring it from the gesture's direction — including
  the case where the focused window is in NO group of it, which
  every writer has: a stack zone and a track partition the
  TILED members, and no live focus is outside them — a
  construction net, since the `resize` clause of the #670 bullet
  ([state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md))
  rules every droppable focus ahead of the writers (#1298,
  #1301) — while bsp's two sides are the split's own (#3672): its
  owner, and the rest behind it, the binding side read off the
  WRITE's own direction, and a tiled focus no split bounds on the
  axis is refused before any write (`refuseBspNoSplit`), so no
  cap counts a floor the split was not constraining.
  With no tiled focus the write still lands, on the shared ratio
  (`writeSharedBspRatio`): a ratio is a stored per-space value
  whose caps protect
  the REGION rather than the windows currently in it, so an
  empty or unsplit space still records what a later split opens
  at (#383/#44/#458, `SessionRatioTests`, whose cases drive
  exactly that: a change that refuses the write to silence an
  "invisible ratchet" reds them). Two obligations on
  the cue there, because the sentence it draws is a claim about
  the arrangement rather than a limit reached: it is owed on the
  FIRST press rather than whenever the clamp happens to bite,
  and `noAxisHere` says the OTHER axis divides, so a group with
  ONE member takes `nothingToDivide` instead (#1258) — the count
  is the reason there, not the arrangement, and the sentence
  says which of the two it is because the caller states whether
  the other axis divides. Grid's cell that already spans the
  pressed axis is the exception (#2707): a grow takes
  `ownMaximum(atBoundary: true)`, a shrink `gridNoOtherTrack`,
  since a Grid row or column is named where a zone is not
  (`GridSpanRefusalTests`).
  Two obligations on that judgement, both learned the same way.
  **Judge it on what the layout DREW, never on a member count**:
  a bsp region too small for one minimum-size window piles them
  and answers to no ratio at all, which a cardinality test
  cannot see, and the extent test cannot either — the pile's
  cascade offsets each copy, so the union outgrows every slot
  and the whole pile reads as a participant. And **a refusal
  that draws nothing is a claim that nobody needed telling**, so
  every `.fail` a resize path returns is either cued or named in
  `ResizeRefusalCensusTests`' register with the reason it stays
  wordless — derived from source, because a hand-listed set of
  arms is exactly what let a fifth silent site survive the
  change that went looking for it. That census reads
  `.fail`-SHAPED refusals only, and the residue is this rule's
  own subject: a path that refuses by returning `.ok()` after a
  write nothing renders is invisible to it, which is the shape
  two of #1258's own sites now have, so `NothingToDivideCueTests`'
  per-site arms are their only net.
  A new writer of this shape states which kind of partition it
  has; `ResizeRefusalTargetingTests` holds the verdicts, one
  per arm, bsp and stack alike.
- **A door running a user's resize retile names the windows it
  sized in `retile(userResized:)`, and the ask's provenance lives
  on `SizeBoundLearner.Ask` (#3809).** On an ask KiwiDesk makes
  itself the ring and the marks follow the window
  ([borders-ring.md](borders-ring.md) ▸ the tick row owns the render), while
  a resize the user drives keeps its leading ring, bounce and
  pill. The set rides `MotionGate.Owed` like `stateChange`, so a
  held CLI resize keeps it, and a later pass re-sending the same
  size keeps the ask the user's (`FollowWindowTests` ▸
  `askProvenance`, `heldPassesUnionUserResized`;
  `FollowWindowWiringTests` ▸ `userResizeLeads`,
  `heldResizeStaysUser`), and an explicit apply's re-send is an
  own ask (`applyAfterResizeFollows`). A held user resize merged
  with an own pass tags both passes' windows, so the ring leads:
  a union, deliberately, never an intersection. A cell plate's
  release pass is KiwiDesk's own motion and names no set. A field
  `Owed` gains reaches its ask, `merged`, the run and the gate's
  release (`OwedReleaseParityTests`). The `resize`
  verb and a drag's settle are the doors
  (`FollowWindowCensusTests` ▸ `doorsNameTheirWindows`); a door
  in another file is review's.
- **A minimum pill says WHOSE floor bound — the configured
  one or the app's — and derives that ONCE** (#1261). The
  remedy differs (a setting can be lowered, an app's own
  minimum cannot), so `.ownMinimum` and `.neighborMinimum`
  carry `appBound`, carried for the SENTENCE — a consumer that
  ACTS on it owes a ruling here first; the builders in
  `KiwiCore+SizeLimitPill` answer it through the one
  `minimumIsAppBound`, from the same `plannedMinSize` every
  clamp measured against — a floor a clamp adds beside the
  setting (the scrolling slot's `ScrollSize.minPoints`) rides
  `raisedBy`, never the verdict — and a call site never hands
  the verdict in, save macOS's statement that a size cannot be set
  (#2994), which `RefusalCueSeamTests` holds by spelling:
  every call site answering by hand is the #1258 shape one
  level down. The anchor's floor is the pair's verdict, since
  the anchor is the window whose floor bound; the learned
  maximum needs none, being only ever the app's. Accepted
  residue: the scrolling writer raises the verdict by the slot
  floor on BOTH domain arms, so a window drawn UNDER 100 pt
  (a `%` slot that small, `min_window_size` under 100) refused
  at an app floor under 100 reads the setting's sentence —
  wrong by name, right by remedy, and not worth a domain case.
  `ResizeRefusalAppBoundTests` builds the fixtures where the two
  terms disagree; the config-floor suites stamp the flag their
  fixtures earn. The trier's neighbour pill names the ANCHOR's
  app, never the trier's (#3067): a builder resolves it at cue time
  through the one `anchorAppName(of:)` and carries it on the
  case, and the renderer never reads state for it
  (`ResizeRefusalAppNameTests`, and the seam suites comparing
  whole refusals).
