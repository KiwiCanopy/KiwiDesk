---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+StateChange.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MotionCause.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FloatPlacementHold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RestoreHold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenCovering.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+UnsolicitedResize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ResizeEvent.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ApplySettlePass.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ReduceTransparency.swift"
  - "Sources/KiwiDeskCore/App/ConfigIssues.swift"
  - "Sources/KiwiDeskCore/App/DeferredTasks.swift"
  - "Sources/KiwiDeskCore/Tiling/MotionCause.swift"
  - "Sources/KiwiDeskCore/Tiling/MotionGate.swift"
  - "Sources/KiwiDeskCore/Tiling/RetilePass.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCoordinator.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatMove.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceTransition.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Maximize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FloatPlacement.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FloatClamp.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Gestures.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GestureRunner.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HoldGlide.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ButtonGestures.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarMenus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarWindowMenus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollPan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Execute.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatSize.swift"
  - "Sources/KiwiDeskCore/Tiling/FloatMove.swift"
  - "Sources/KiwiDeskCore/Tiling/FloatPlacement.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Maximized.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Lifecycle.swift"
---

# State changes, window motion and corrections

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A window changing state — float, tile, maximize and its end,
  pocket in and out — is named on its pass through
  `retile(stateChange:)`, never by a pass-wide `animated:` (#2676).**
  The pocket's window parks and returns in one write, its motion
  drawn by the brief pocket (input-and-animation-space-motion.md ▸ Pocketing's
  motion is DRAWN too).
  The named windows alone follow `animations.on_state_change` and
  spring their size where no newcomer shares the pass; their
  neighbours keep the pass's toggle. A pass names every window whose
  state changed — a follow's re-point names the window left and the
  one arriving (#3063) — and the ring's hold takes the focused one.
  A door whose own pass draws a
  maximize's return passes the ended window (`retireEndedMaximize`
  returns it, `retileEndingMaximize(_:)` requires it); a maximize
  a rearranging write ends returns inside that write's pass. The
  float verb's own placement, outside a pass, takes
  `placeFloating(_:asStateChange: true)` while a detected float
  keeps `on_relayout` (`StateChangeAnimationTests`); `center_floating`
  writes the same way (#3007, `FloatCentreCommandTests`). A verb moving
  a float at its own size resolves it through `floatMoveFocus` and
  clamps through `floatMoveFrame`, never the raw clamp, which reads a
  traveler's home (`FloatCentreRenderSpaceTests`); one stepping by a
  delta also takes
  `FloatMove.holdingTheAsk` against that clamp's push
  (`FloatNudgeRenderSpaceTests`). A float's DEFAULT size — the centred
  placement's and `size_floating`'s — is read through the one
  `defaultFloatSize`, over the `floatGrowBounds` of the Space the
  window renders on and floored at its `plannedMinSize` inside it,
  so `float_size` and the derived size mean one thing to both
  (#3554); a caller passes no floor of its own. A verb that resizes
  a float on the user's own ask fits an aspect-locked app to its
  ratio and writes it at once, and cues the limit
  `FloatPlacement.defaultSize` names; a correcting path never sizes a
  placed float through it, which #3163 forbids
  (`FloatSizeCommandTests`, `FloatSizeSettingTests`).
- **A tracked window's "is it presenting" is asked through the
  one `KiwiCore.presents` door (#1788)**, which rules the float
  gate once — a tiled slot a gapless layout sizes to its screen
  is no show. A CANDIDATE frame whose float ruling its caller
  already made (the fit, the gather) takes `coversAsShow`, the
  one composition of the frame verdict with the subrole's
  `mayPresent`, and the raw `covers` / `coversAScreen` stays in
  the verdict's own home; `ScreenCoveringCallerCensusTests` reds
  a new raw caller, and a `mayPresent` or `coversAsShow` read
  outside its census, until it routes or names its reason. The
  subrole is the event loop's, refreshed change-only like the
  fullscreen flag on every recheck and re-read on a cover
  crossing (`PresentingSubroleWiringTests`). A reader of the verdict that
  draws refreshes on the cover CROSSING too, since a move or
  resize may retile nothing (`PresentingReaderTests` ▸
  `crossingRefreshesRingAndMark`); the readers ruled so far are
  the door's docstring. Which window a screen shows in FRONT is
  read through `shelfStandsDown` or its covered half,
  `overlaysStandDown` (#2348, #3061), never off
  the raw `KiwiCore.frontStack` seam, its live default or the
  CGWindowList read beneath it; a new z-order need reads that one
  seam's `FrontWindow` element rather than adding a second
  front-to-back read, and is ruled as a reader there — hover
  focus's hit test at the pointer is one (#1869)
  (`ScreenCoveringCallerCensusTests` ▸
  `frontWindowSeamReadersAreRuled`).
- **Window motion says whose it is (#804 ▸ Ruling).** An entry
  point a KiwiDesk control drives — a Settings action, the quick
  menu, the tour, a bar click, menu row or drop, a window drag, a
  scroll gesture — runs its work inside `withUserMotion`, and a
  new one joins `MotionScopeCensusTests`' map with its reason; a
  hotkey and a hold-glide step read as user motion through their
  own flags, and the CLI/IPC socket stays ambient by ruling. An
  app event the user's own press caused — a removal that lost
  the active Space's focus (a hide or minimize included, never a
  window that left with its Desktop), a window the frontmost app
  opened, inside `LaunchFollowIntent.recentPress()` — is user
  motion through the one `withAppActMotion` at the event retile
  (`MotionScopeCensusTests` ▸ `scopeHasOneHome`), never a
  keypress alone (#2187, `AppActMotionTests` ▸
  `unfocusedCloseWaits`, `backgroundOpenWaits`). A
  new `DeferredTasks.Key` states in `carriesCause` whether its
  body carries its scheduler's cause, late, or runs ambient —
  the switch is exhaustive, so the compiler asks. The scope is
  entered only in `KiwiCore+MotionCause` (the census's one-home
  clause). **Ambient motion and a late user tail wait for the
  hand to rest** — buttons up and the mouse quiet, past the
  patience bound buttons up alone — in the one `MotionGate`,
  asked by `KiwiCore.retile` alone: what waits is the PASS, owed
  and re-run against the state as it then is, never a stored
  frame, so a held pass sends, stamps and asks nothing, and a
  pass that runs carries the debt merged in (so a run may draw
  a stronger pass than its caller spelled; the meter files the
  caller's). A switch the user watches is never held, and every
  `spaceSwitchRetile` caller states `asSwitch`, boot, wake and a
  sweep stating false; a z-order restore waits for an owed pass
  as for an animation. State, bars and rings move at once; the
  pre-render heals ride the pass. An ambient frame written
  outside a layout pass waits by owing the WINDOW through the one
  `oweAmbientWrite`, a `MotionGate.OwedWrite` case carrying no
  frame, paid by `payOwedWrites` ahead of the pass's layout and
  re-derived there, and forgotten by a drag or by any frame written
  under user motion (`MotionGate.frameWritten`) (#2627,
  `DetectedFloatPlacementHoldTests`); a new ambient direct writer
  owes through that door, and one left ungated is a ruling. One is
  ruled: a write no pass can re-derive, the float aspect probe and what
  answers it (#2973), waits out `holdsNow` instead of owing, re-checks
  that the window has not moved before writing, save a read with no
  answer, which restores the probe's frame, and abandons a written
  probe on a button down (`FloatAspectJudgementTests`). The
  snapshot restore owes its tracked-window writes there too, paid
  from the replay's record only while the screens it was owed
  under (#633) and the Space it filed the window in still hold —
  a float's seed rides the held pass instead, so its owe files
  nothing to pay — and a newer replay, a rest, a stop or a discarded
  arrangement voids it (#2626, `RestoreWriteHoldTests`). A new `OwedWrite` case takes
  its place in the declaration order the payer ranks by, and its
  payment says
  whether it wrote, so a write no longer due falls through to the
  next (`MotionGateOwedWriteTests`, `MotionScopeCensusTests` ▸
  `directWritesOweThroughTheDoor`). The
  engine's pass is driven only from that door
  (`MotionScopeCensusTests` ▸ `passesAskTheGate`,
  `MotionGateTests`).
- **A resize nobody asked for is corrected on its own event
  (#1358)** — the `.windowResized` arm's outcomes are four and a
  new arm keeps them so: our ask's ECHO goes to the #677 answer
  channel, a LATE echo the ledger explains is left alone, a hand
  GESTURE goes to the drag pipeline, and what is none of those
  (a title-bar zoom, an edge double-click's expand, an app
  re-sizing itself) to `KiwiCore.correctUnsolicitedResize`. That
  door retiles only where the window is off the frame a SHOWN
  space gives it, and asks the owners rather than copying them:
  `calculatedFrames` for a tiled slot (every display's shown
  space, beyond `retileTolerance`), `floatBarPush` — the
  bar sweep's own per-window verdict, one copy for both — for a
  float. It stands down while `defersEventRetiles` holds (#672)
  and past `UnsolicitedResizeMemo`'s bound, since a correction
  wipes the #677 ledger and an app reverting past the echo grace
  would otherwise be corrected forever. The gesture reading
  refuses a press whose `clickCount` is 2 unless `drag.hasGesture`
  already holds that window — asked FIRST, so the verdict does
  not ride the release's main-actor hop — because an edge
  double-click is the one OS resize that looks like a fast
  drag's trailing event from inside; `recordDown` takes the
  count with no default and both monitor arms pass the event's
  (`OwnPressProvenanceSeamTests`). `UnsolicitedResizeTests`
  drives the arm; its echo control asserts on the log, since the
  #677 channel retiles on its own and a frame sink cannot tell
  the two apart; a secondary display's shown space is placed by
  the same frame set and is not pinned, since every fake display
  resolves to the one host screen.

- **A Config Issue derived from live state is re-derived, never
  handed in (#1681, #2544).** `setConfigIssues` owns every kind
  `ConfigIssue.Kind.isDerived` names and recomputes it on each
  publish, so a new live-derived kind joins `isDerived` and its
  source calls `syncDerivedIssues()` wherever it changes — the
  shelf's at `updateBars()`, the shortcut symbols' at every
  keybinding install (`ShortcutMetaCarryTests` ▸
  `issueSurvivesRepublish`, `ShortcutIssueSourceTests` ▸
  `installNamesItsOwnProfile`).

- **A new raiser of `defersEventRetiles` shows that it cannot
  overlap the boot scan or the startup sweep, or the flag takes
  named holders (#4017).** The flag is a Bool, so the first lower
  ends every raiser's batch (`EventRetileDeferralCensusTests` holds
  the writers).
