---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceDesk.swift"
  - "Sources/KiwiDeskCore/Tiling/EffectiveFloat.swift"
  - "Sources/KiwiDeskCore/Tiling/Float*.swift"
  - "Sources/KiwiDeskCore/Tiling/TravelerRehome.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+EffectiveFloat.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+LateFlick.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Stash*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+KeptIntents.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+FloatMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Intents.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+FloatFocus.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowDestroyed.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Float*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AutoFloat.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DetectedFlip.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Float*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TileOverRule.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TravelerRehome.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TrackSeed.swift"
  - "Sources/KiwiDeskCore/Models/AutoFloatReason.swift"
  - "Sources/KiwiDeskCore/Models/WindowModel.swift"
  - "Sources/KiwiDeskCore/Layouts/FloatingLayout.swift"
  - "Sources/KiwiDeskCore/Layouts/QuitLayout.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+ScreenHome.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Minimize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveWindow.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Restore.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Rekey.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Pocket.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SwapFloatTrade.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FloatVerdict*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Queries*.swift"
---

# Tiled or floating, and where a float sits

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A window is tiled or floating, and detection's verdict is
  read through ONE door (#1810).** The float verbs and the bar
  menu's Float/Tile row ask `KiwiCore.tileRefusal(of:)`, never
  `detectionVerdict(for:)` or the detection beside it, and the
  verdict is composed only in `EventLoop.autoFloatVerdict` —
  `TileRefusalSeamTests` holds all three by census, so a new
  reader names itself there. `tileRefusal` lays one state verdict
  ahead of detection: the pocket window answers `.pocket` (#2446),
  a reason detection never composes, so a new STATE reason joins
  it there and never `autoFloatVerdict`. A user-float record never stands on
  a window detection floats, from any door (`userFloated`'s
  fold, the kept record and the reopen memory through the one
  `refloat`, the in-place restore; `TileReturnsToRulesTests`,
  `KeptIntentTests` ▸ `ruleFloatTakesNone`); the argument is
  `docs/design-decisions.md`'s.
  **A Tile over a float rule is a per-window record, never a user
  float (#2975).** Whether a reason refuses a Tile is the one
  `AutoFloatReason.refusesTile`, asked by the verb, the menu row
  (`tileRefused`), `explain_window` and the pocket's unmark, never
  a comparison with `.rule` beside them to decide a refusal; a
  `.rule` comparison decides only whether the record applies. The
  record is `StateCoordinator.tiledOverRule`, keyed by id with its
  pid, and never stands beside a user float: `setFloating` and the
  pocket's writes end it, `refloat` refuses beside it, and
  a new writer of `userFloated` joins `TileRefusalSeamTests`'
  census of them with its answer. A new ender of `floatFrames` ends it through
  `endWindowRecords`, which is review's, since nothing counts the
  enders; a re-key moves it with them. Its one applier is
  `KiwiCore.applyingTileOverRule`, at the head of `handle` ahead of
  the fold, which keeps a re-adoption or a rule's float tiled and
  ends the record on any reason that refuses a Tile — so the event
  loop emits a reason change leaving `.rule` over a record, and the
  #2572 latch keeps the rule's verdict over one, both through
  `EventLoop.tilesOverRule`. A record outlives a rule removed while
  the window stays tiled, so that rule re-added is not obeyed until
  the window closes (the ruling's residue). The in-place capture
  alone carries it, for windows tracked at the replay
  (`WindowSession.tiledOverRule`, key `tiled_over_rule`, a stored
  shape;
  `TileOverRuleCarryTests` ▸ `keyIsPinned`), so a crash re-floats; and
  `TileRefusalSeamTests` holds the predicate's callers and the
  reader's place ahead of the fold.
- **A hand float, a sticky scope and a reach pin are kept by window
  id until the window ENDS, and the app-and-title memory is written
  only there (#3846).** A destroy fold does not know the reason, so
  it parks the window's `KeptIntent` through the one `parkIntent`
  and writes no title memory (`KeptIntentTests` ▸
  `changedTitleKeeps`); the create fold pays it back through
  `restoreIntents`, on a matching pid (▸ `otherPidTakesNothing`).
  File it into `rememberedFloating` / `rememberedSticky` only from
  `fileIntent(of:)`, reached through the two `endWindowRecords`
  doors, which every gone-for-good ender takes: the `.closed`
  verdict, `forgetGoneForGood` and the app's exit (▸ `closeFiles`,
  `awayCloseFiles`, `exitFiles`). Those doors file, so never call
  one as a cleanup. Of namesakes the last to LEAVE wins the sticky
  scope, never the last to end, since an app's exit closes its live
  windows ahead of `.appTerminated` (▸ `exitKeepsTheLiveScope`,
  `leavingOrderDecides`). Keep the record on a returned window with
  nothing parked: it keeps a closed namesake's memory off it, at its
  arrival, at a retitle and at a Tile (▸ `namesakeKeepsItsMemory`,
  `tileLeavesTheNamesake`), so a new reader of the title memory goes
  through `restoreReopenMemory` and a new writer asks `returnedOnce`.
  A window re-shown after a `.closed` verdict is a NEW window here
  too (#1414): its record was filed. A question about an AWAY
  window's sticky scope reads `keepsSticky(_:pid:)`, never the title
  memory (▸ `awayReadsTheRecord`). A new per-window flag the user
  sets by hand that the destroy fold would drop joins
  `KeptIntent.Parked`, and says whether `fileIntent` files it; the
  reach pin is not filed. A test that means a close folds
  `StateCoordinator.close(_:)` or drives `KiwiCore.handle`; a bare
  `.windowDestroyed` is a departure. A window closed while hidden or
  minimized is the accepted residue in
  `docs/accepted-limitations.md`: a change that acts on that close
  ends the record through `endWindowRecords(of:)`. No scan counts
  the title memory's readers and writers or the enders, so a new one
  is review's.
- **A float safety NET asks `EffectiveFloat.applies`, never the
  flag alone** (#1178). `FloatingLayout` assigns no frames, so a
  `.floating` space's members are unmanaged in exactly the way a
  flag-floating window is — the bar clamp asked the flag, and
  those windows got neither a layout frame nor the correction,
  permanently. A net is a correction that places a window
  nothing else will (the clamp, the stash capture, the
  display-crossing re-anchor); a VERB is the user's own ask, and
  **a verb — or a reader that is no verb, a ring or a raise —
  the `EffectiveFloat` docstring does not name as ruled asks the
  flag until it is ruled the same way** — one at a time, that
  docstring being the one roster. The reason a verb
  crosses at all is that a
  floating-mode member has no layout answer to give and a frame
  of its own to change, so refusing it while resizing its
  flag-floating neighbour is a difference with nothing behind it
  (#1184, `FloatingResizeCommandTests`). A native-fullscreen
  focus never reaches the float route — that is the `resize`
  clause of the #670 bullet (#1298,
  [state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)),
  and a guard inside the float
  branch alone leaves the tiled paths writing. #1286 swept the
  flag's readers (the census is the comment on the issue): the
  float-tier raise crossed — its focus guard and its FLOOR
  alike, since standing down the per-focus arm and leaving the
  switch-time arm a plane of floating-mode members is the
  one-arm trap — while the raise's TARGETS did not (no tiled
  plane to lift over); the unfocused ring asks NEITHER, reaching
  every float by owner ruling; and the Space Bar badge with its
  group-breaking stays on the flag by ruling — it marks the
  exception to a layout, and a floating-mode space has none
  (`FloatingModeRingTests`, `FloatingModeRaiseTests`,
  `SpaceBarBadgeTests`; the argument is
  `docs/design-decisions.md`'s). What the sweep leaves is a
  RULING per reader, and `FloatFlagReaderCensusTests` is the
  census that makes a new bare `.isFloating` read red until it
  is classified — identity, routed, a "tiled member" negation
  the docstring refuses, or ruled to stay, which is where
  `screenHome`'s float stand-down (#1010) went with #1362
  ([state-and-layout-snapshots.md](state-and-layout-snapshots.md)). Nothing scans for a
  bare-flag NET beyond that count, so a new net still routes
  deliberately. **The mode arm
  names the
  space whose SCREEN the
  correction targets** — the TARGET for a move, the space a drop
  LANDED in, the RENDER space for the traveler re-home whose
  destination is that screen, the active space for a raise on a
  MEMBER, through the one `isEffectiveFloatOnActiveSpace` door
  the drop clamp shares — and a correction whose strips
  are the HOME space's passes nil for a window that is not a
  member there, or a tiled sticky traveler is clamped against a
  screen it is not on. The predicate must be the
  DECISION rather than a decoration beside a hand-spelled
  `.floating` check; `EffectiveFloatTests` holds the algebra and
  the consumer suites — `FloatingModeBarClampTests`,
  `TravelerRehomeConsumerTests`
  — hold the nets, each blind to the algebra by construction. The
  traveler re-home (#1217): `FloatingLayout` draws nothing, so a
  tiled sticky traveler rendering on a floating-mode space of
  ANOTHER display kept the frame its previous space gave it —
  `KiwiCore+TravelerRehome` moves it onto that display from the
  retile, through the one `FloatReanchor.target` and the one
  `GeometryUtils.rect(mostlyContaining:among:)` it shares with
  `screen(containing:)`, from the COMMANDED frame (never the
  in-flight echo), fitted and clamped through the render-space
  arm of the one float region (`floatBounds(on:)`, since the
  home-keyed nets never see a traveler); a
  same-display floating target moves nothing and a tiled target
  keeps the layout's placement (`TravelerRehomeTests`,
  `TravelerRehomeSeamTests`). The frame is transient by ruling:
  the next tiled space on that screen re-tiles the traveler.
- **A corner is never a float's original (#1352).** A parked
  float's capture can be lost while it still sits at the corner
  — a late echo, a relaunch, a profile switch — and the next
  stash then captured the corner as the place it belongs. So
  `stash` refuses to capture a frame that `looksStashed`, and
  `KiwiCore.recoverStrandedFloats` seeds a centred capture for
  an effective float on a shown space that has none, ahead of
  the retile whose restore delivers it — one delivery path, so
  a new way to lose the capture needs no new arm. A consumer
  asking "is this frame parked" takes the ONE instance
  `TilingEngine.looksStashed(_:)` over the `allScreenBounds`
  seam, never a screen enumeration of its own; its lift band
  is derived from `visibilityFloor` and argued in that
  docstring, the one home of the measurement. A window that
  left WITH ITS DESKTOP keeps its capture — the restore sweep
  spares every id the away ledger knows — so it comes back to
  its place, not the middle. And a `captureState` consumer
  takes `sessionSnapshot`, never `state.snapshot()`, which
  writes a parked float's corner into the session file. Held by
  `StashCornerLiftTests`, `FloatStrandRecoveryTests` (the
  decision) and `FloatStrandSeamTests` (every consumer above,
  the `captureState` wirings included). A float with NO
  original — stranded at a corner, or a tracked window replayed
  from a corner record wherever the boot pass or its app left
  it — takes the one `seedWithoutOriginal` door, never a
  placement of its own (#2130, `CrossSessionCornerRecordTests`).
- **A capture the restore has SENT is consumed at its origin;
  the size is never a delivery condition (#2129).** The app may
  refuse the size, and a capture held for it re-sends on every
  retile. A capture not yet sent is delivered only by the whole
  frame, through the one `stashSent` record
  (`StashRefusedSizeTests`). **A refused ORIGIN is sent twice,
  then consumed** where the window answered, with a log line
  naming the window and both origins (#2881): a new restore arm
  counts its answers in that record, never a re-send per retile,
  and a frame at a stash corner (`looksStashed`) is never an
  answer (`StashRefusedSizeTests` ▸ `lostSetRetries`,
  `cornerIsNoAnswer`). While the last send's instant lead (#881)
  stands, the restore neither re-sends nor counts: its answer
  may still be on the way (`StashRefusedSizeTests` ▸
  `lagIsNoAnswer`).
- **Let a float's move inside the echo grace past the drag's
  echo guard only as an answer to a press newer than our last
  write (#1798, #2087).** A move is `late` (after the release,
  or with its release still in flight) or `answersPress` (the
  button still held), each read in `KiwiCore+LateFlick` and each
  asking `pressFollowsOwnWrite`; a new reason for a move to pass
  the guard joins that file, never a flag at a call site. Floats
  only, per the #1798 ruling; the trailing press both late
  gestures share stays the one `recentSinglePress`
  (`FloatFlickHeldTests`, `FloatFlickDropTests`).
- **A space entering floating mode gathers by REACHABILITY
  (#1177), and an entry is a change in what was DRAWN.** A
  floating layout assigns nothing, so the switch inherits the
  last layout's frames — scrolled-out columns, a parked
  monocle pile. `KiwiCore.gatherIntoFloating` seeds EVERY
  member a `QuitGridLayout` target — the exit gather's own
  function and depth, never a second grid — through the stash
  seed once any member is partly or fully outside
  `floatBounds(on:)` OR piled — its frame contained by another
  member's, the monocle stack — and nothing otherwise (owner
  rulings 2026-09-14: the visible members staying put laid the
  gathered ones behind them, and a stack piles the same); the
  pile test is containment, never overlap or z-order, and no
  previous-mode list may enter the decision (`FloatGather` is
  pure and holds the algebra).
  The JUDGMENT takes that correctness bound — a float flush
  with a bare screen edge, where no clamp pushes, is inside —
  while the GRID is laid in `floatGrowBounds(on:)`, the ring
  reserved on every edge, so the clamp has no push left to
  make on a cell flush with a strip (`FloatGatherRegionTests`);
  an UNSHOWN space paints no strips, so its grid meets the bar
  at the activation's clamp, which is the stated residue.
  `SpaceForwardingSeamTests` holds forwarding to one home by
  the Space DROP's spelling, so a copy that moves windows and
  leaves the Space alive is review's. The seed lands AHEAD of
  `recoverStrandedFloats`, which defers to a pending capture,
  so a shown corner pile takes the grid and never a second
  centring (`FloatGatherEntryTests` ▸
  `shownCornerPileTakesTheGrid` holds the order). **Two
  entry seams now exist, and an entry-time effect picks by
  what it READS**: one that reads FRAMES judges
  `drawnSpaceModes`, the mode each space was last drawn in,
  since the frames on screen are that layout's; one that seeds
  STATE (#437's track partition) judges the write in
  `setSpaceMode`; and a replay that re-states modes with no
  pass between settles the drawn ledger rather than arming it
  (`restore` → `settleDrawnSpaceModes`). So a space no pass has
  drawn (the boot's) and a snapshot replay gather nothing, and
  a config reload's reset-and-redeclare gathers nothing for
  the reason that matters — the passes between (Lua's
  `set_mode` retiles per call) leave in-region frames or kept
  captures — while a RE-FILE into a floating space IS an
  entry: a profile switch's partitioning restore and a prune's
  forwarding (#1230) each record the WINDOW they moved at the
  primitive (`refiledWindows`, never at the apply, since the
  Settings-Save deletion prunes with no switch at all), and
  the pass gathers the floating space each one SITS in — never
  a space it merely passed through, which a prune's fallback
  is when the restore moves the window on — so a member's
  frame is the layout's of the Space it came from whatever the
  receiver's own drawn mode was. A forwarding out of a dropped
  Space goes through the ONE `forwardWindows(of:to:)`, which
  the prune and `delete_space` share and which carries the
  record — `SpaceForwardingSeamTests` holds the Space drop to
  that one home, since a hand copy of the step list is how the
  delete verb shipped without it; a re-file primitive of a NEW
  shape records into the same set, and `refiledWindows`' own
  docstring is where the doors ruled OUT (the move verb, the
  away re-file) are named (`FloatGatherRepartitionTests`
  drives the doors, the receiver-only scope and the transit; a
  float parked half-off by hand beside a re-filed window is
  gathered with it, the priced trade). The move verb's entry is
  the float PLACEMENT's instead (#1708): a tiled window a verb
  files into a floating Space is placed, cascaded, inside the one
  `fileMembership`, so a membership route filing beside it owes
  the same placement (`FloatMovePlacementTests`,
  `PendingSpaceSeamTests` ▸ `filingReanchors`). A member's frame
  is the one it WOULD show, `wouldBeFrame`'s four rungs, stated
  there once. And `clampFloatsClearOfBars` judges the frame the
  window WOULD show, through `wouldBeFrame`, never the state
  frame it is leaving: a pending capture, corrected WITH the
  window, or a frame sent and not yet echoed (#3157), since a
  push of the stale frame lands after the delivery and undoes it
  (`FloatClampPendingCaptureTests`, `FloatNeverResizedTests` ▸
  `sweepJudgesTheSentFrame`). A
  NEW writer of the seed states what it seeds, why it is no
  corner and where in the pass it lands, and joins
  `StashSeederCensusTests`' map, which reds an unclassified
  `seedStash(` in Core. Held by `FloatGatherTests` (the
  decision), `FloatGatherEntryTests` (the ledger, the seed, the
  order, the unshown arm), `FloatGatherRegionTests` (the two
  regions and the strip), `FloatGatherRepartitionTests` (the
  re-file arm), `FloatClampPendingCaptureTests` and
  `MaximizeFloatBarReturnTests`.
- **Derive where a float may sit in ONE place** (#1091).
  `KiwiCore.floatBounds` is that derivation — the
  display's visible bounds with every PAINTED strip carved off
  its own edge — and a new consumer takes it rather than
  re-deriving a boundary beside a call site. It carves painted
  chrome rather than routing through `layoutBounds` for the
  reason `LayoutBoundsRoutingTests`' `allowed` map records
  against the float region: an empty bar is suppressed while
  `layoutBounds` still reserves its strip, so routing would bound
  a float out of a region no bar occupies. Fold both strip lists
  — a space shows one bar or two, on any edge — and rely on
  `AppBarGeometry.regionClear` being monotonic rather than on an
  ordering rule.
  Three obligations fall out. **Never resize a float to fit, and
  move one only off a TOP bar** (#3163, owner ruling 2026-11-10):
  a path that corrects a placed float's frame — a net, a drop, a
  re-home — never writes its size. Its one bar correction is
  `floatFrameClampedClearOfBars` (verdict `floatBarPush`), a push
  down clear of a reserved, painted top strip, and no other edge
  moves it; a stranded float with no original is re-centred at its
  own size (`FloatRecovery.centredAtSize`). A new correcting door
  takes one of those two. The region bounds `center_floating`,
  `make_floating`'s derived size and the gather, never a float the
  user placed; `move_floating` and the grow side of `resize`
  reach `floatReachBounds`, the screen less a top strip, as a drag
  does — a step to the bare edge, a grow with the ring held clear.
  A reader of the strips that stop or push a placed float takes
  `floatStoppingStrips`, so the push and the reach never part
  (`FloatVerbReachTests`, `FloatNeverResizedTests`,
  `FloatingModeBarClampTests`, `FloatStrandRecoveryTests` ▸
  `recentresAtOwnSize`). `FloatRegionSeamTests` ▸
  `noFloatFitInCore` bans only the retired names, so a new fit
  spelled otherwise is review's. The argument is
  `docs/design-decisions.md` ▸ *A float is never resized to fit*.
  **A float's aspect lock is
  judged apart from `SizeBoundLearner` (#2973)**, through the one
  `floatAspects` record, which a close, a gone-for-good retire and the
  app's exit end as they end `floatFrames`, so a new such ender takes
  both (`FloatAspectJudgementTests`). And
  **a resize that cannot
  deliver its whole ask owes a cue** — blocked or merely
  TRUNCATED, which is #933's own rule
  ([state-and-layout-resize.md](state-and-layout-resize.md)) at the other end and was
  missing on the grow side; route it through `cueResizeRefusal`
  like every other (input-and-animation-resize-glide.md's funnel rule), which
  is also what ends a held glide at the wall instead of pilling
  per frame.
  The keyboard resize itself is symmetric with pinned edges, and
  **the pinning binds shrink as well as grow** — pin only on grow
  and grow/shrink stops being reversible at exactly the edge
  people park windows against. `FloatSymmetricResizeTests` holds
  the reversibility table, the both-pinned refusal and the
  accepted contact residue at half a step; the product argument
  is `docs/design-decisions.md`'s.
