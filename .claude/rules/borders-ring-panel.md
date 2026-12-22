---
paths:
  - "Sources/KiwiDeskCore/Borders/BorderManager*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderOverlay*.swift"
  - "Sources/KiwiDeskCore/Borders/PanelPlacement*.swift"
  - "Sources/KiwiDeskCore/Borders/MainRunLoopPass*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BorderSettle.swift"
  - "Sources/KiwiDeskCore/App/DropSettleBurst.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Settle.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StateChange.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Bootstrap.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServer.swift"
  - "Sources/KiwiDeskCore/App/DeferredTasks.swift"
  - "Sources/KiwiDeskCore/OS/WindowServerWatch.swift"
  - "Sources/KiwiDeskCore/OS/SkyLightWindowEvent*.swift"
  - "Sources/KiwiDeskCore/Borders/StickyMark*.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Borders/InertBorderBackend*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceTransition*.swift"
---

# Borders: the ring's panel, its moves, holds and settles

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

## Two settle passes, two deferred keys

They do different jobs and want opposite timing, so they are not
one pass and must not share a slot — sharing let whichever landed
second cancel the other:

- **Visibility, early** (`scheduleBorderDropReconcile`,
  `.borderDropSettle`). WindowServer can order a ring out with no
  matching unhide; this pass's re-stack of every ring is what
  un-hides it, since a steady `sync` orders only a ring
  `needsOrder` flags (#1925). Landing mid-flight is safe *because* geometry
  stands down ([borders-ring.md](borders-ring.md)'s frame writers) — precisely, and only, for a window **our own
  animation** is driving. It still re-reads state for every other
  ring, exactly as the `updateBorders()` at the end of each
  `retile()` does, and that includes the residual named below: a
  window the user is dragging under a live WindowServer stream is
  not guarded here either. **Time it through the one
  `DropSettleBurst`**, measured from the pass's last RUN and never
  its last ask, so the asks one gesture makes before the pass runs
  (a drop's retile and its own defer) keep the early wait; a burst
  waits its gap, and no ask waits past `maxWait` from the first
  one no pass has answered — every per-step pass was a
  no-op on device (#2659, `BorderDropSettleBurstTests`).
- **Geometry, late** (`scheduleBorderResync`, `.borderResync`).
  Rides `AnimationEngine.onAllAnimationsEnded`, never a duration
  guess — a spring's visual settle is ~2× its response, so
  `durationMS + 50` lands mid-flight. Then a grace sized to a slow
  app's post-settle catch-up, not to the animation: read sooner
  and it reads bounds the app has not reached yet, which is the
  same backward snap one moment later. This is the heal for a
  window whose app accepted no AX write at all — the ring rode our
  commanded frames to the target while the window never moved, and
  no echo and no WindowServer event is coming.

## An instant lead's lapse is the late resync's instant twin (#2882)

An `applyInstant` write starts no animation, so the late resync
never runs for it. **A lead that lapses with no echo (an app that
refused the write) owes one steady `updateBorders()` /
`updateMarks()` per lapse sweep, with no `reassertOrder`**, so the
switch path gains no round trip (#1925) and a pass of instant
writes costs one sync, not one per window. It runs through the
applier's one `instantLeadLapsed` seam, inert by default and wired
once in `KiwiCore+Bootstrap`, never from a call site; the lapse is
read from its own owed stamp, never from the lead's expiring read
(`InstantLeadLapseTests`, `InstantLeadLapseSeamTests`).

## The switch path adds no ring round trip beyond its ruled re-stacks

A WindowServer call a ring makes on the main actor waits for its
answer, and while WindowServer is GPU-bound one answer took
390 ms (#1925, 2026-10-03). A re-stack is such a call that a ring
cannot drop (#1962), so a change to the ring's switch path keeps
these:

- **A ring `sync` retires goes dormant, never ordered out** —
  alpha 0, still ordered in, its corner radius kept — and comes
  back for its window, its held frame dropped on retire or an
  animated return flashes it where it rested
  (`BorderDormantRingTests`). Only a window outside `alive`
  (state plus the away ledger; nothing while borders are off)
  drops its ring.
- **The WindowServer request names dormant rings too**, so a
  switch leaves it unchanged (`BorderDormantRingTests` ▸
  `watchRequestSurvivesSwitch`).
- **A steady `sync` orders only a ring `needsOrder` flags** —
  new, revived or hidden — unless no WindowServer stream reports
  its target moving; the two settle passes re-stack every ring
  (`BorderOrderReassertTests`, `BorderRestackTests`).
- **A ring re-stacks through AppKit's `order(_:relativeTo:)`, and
  only from a ruled trigger** — `sync`'s `ordersOverlay` gate
  (`needsOrder`, a settle pass, no WindowServer stream), the
  WindowServer reorder and unhide events, the unhide's restore of
  visibility, and the dead-end ring. The reorder event's fan-out
  has one door, `WindowServerWatch.restack`, which the float-tier
  raise's landing also takes for its anchor — a float the raise
  cannot lift over the frontmost window lands between that window
  and its ring, and the float's event re-stacks only its own
  overlays (#2284, `FloatRaiseRingRestackTests`,
  `FloatRaiseLandingWiringTests`); that landing pays one ring
  order per raise even where a front-order ring needed none,
  accepted. **An event's restack is owed to the run loop turn's
  end** and paid once per window there, skipping a consumer whose
  hide landed since, since one raise sends a reorder and an unhide
  and each ordered the ring again (#2659,
  `WindowServerTurnEndTests`, `WindowServerWatchSeamTests` ▸
  `eventRestackIsOwed`); a new event arm owes through
  `oweRestack`, never `restack` itself. A new caller of a ring's
  order is a new round
  trip on the switch path and owes its ruling in
  `BorderOrderCensusTests`' `allowed` map; a front-order ring's
  level read is a second one (`levelOf`). The order is AppKit's
  because WindowServer applies no SkyLight order to an AppKit
  panel ([os-private-apis-windowserver.md](os-private-apis-windowserver.md), #1962) — that
  it MOVES the ring is `BorderStackingTests` ▸
  `reorderMovesTheRing`, which reads the stack back. This orders
  the AppKit panel and draws nothing: the `.transient` section
  ([borders.md](borders.md)) still binds. A sticky mark stacks under the same rule —
  `sync`'s `ordersOverlay` gate and the reorder events'
  `reassert`, a carry owing its mark a stack — and a new caller of
  its `order()` owes its ruling in the census's mark clause (#2026,
  `BorderOrderCensusTests` ▸ `markOrderSitesAreCensused`,
  `StickyMarkOrderTests`).
- **A panel that follows a window and keeps its size moves through
  `SkyLight.moveWindow`, never AppKit's `setFrame`** — mid-animation
  too, so it takes no room — once WindowServer has its window and
  AppKit has not set its frame in the current main run loop pass
  (`MainRunLoopPass`). `setFrame` ties the move to the next commit
  with a fence, and while another app's window transaction held
  WindowServer up the ring's commit waited ~500 ms on it (#1956);
  a SkyLight move issued in a pass where AppKit set the frame, or
  first ordered the panel in, reaches WindowServer first and is
  overwritten at that pass's commit, while an alpha, level or
  order change in the pass leaves it standing (device-checked
  macOS 27.0.1, 2026-10-05). The first show, a size change and a missing symbol
  take AppKit (`BorderPanelMoveTests`; the move landing is
  `BorderPanelMoveLiveTests`', the seams `BorderPanelSeamTests`').
  **Keep `PanelPlacement.frame` the panel's frame of record, and
  read no decision off `panel.frame`**: AppKit's cache follows
  a SkyLight move only once WindowServer's moved event reaches its
  event loop, and a `setFrame` equal to a stale cache is skipped.
  A move check and every reader of such a panel's screen frame —
  a peek anchored on it included (`BarPeekMorphAnchor`'s
  `placedScreenFrame`) — read the frame of record
  (`OverflowMarkClickTests` ▸ `skyLightMoveCloses`).
  **A panel that follows a window takes a `PanelPlacement`** for
  its moves and its AppKit orders (`order(_:_:)`, which stamps the
  order-in that creates the window), never the move alone, which
  a same-pass `setFrame` or `orderFrontRegardless` loses. A
  follower that kept AppKit's `setFrame` paid the ~500 ms wait on
  every follow while an overflow scrolled (device, 2026-10-25,
  #2531). Its move is a closure over `BorderManager.movePanel`
  wired once in `KiwiCore+Bootstrap` and handed on by its
  manager, not a second live seam (`BorderPanelSeamTests` ▸
  `marksTakeTheRingsMove`, `MarkPanelMoveTests`).
- **An animating ring that changes size moves inside its panel
  rather than resizing it** — a panel resize hands WindowServer a
  fenced transaction the main actor waits on, every frame, GPU
  idle or not (#1937, device 2026-10-03). Every ring writer takes its
  room from the one `BorderManager.room(for:screen:)`: while
  `isAnimating` holds, the ring's screen outset by up to one
  screen plus the widest ring's reach per axis, capped by
  `roomLimit` points and `roomPixelLimit` pixels — so on a
  screen the caps leave whole, a ring parked in the stash corner
  or sliding in from it fits — one that also changes size, or
  moves where the SkyLight move is missing — whose exact-panel
  moves the main actor waited ~500 ms on mid-switch before the
  bullet above (#1956,
  `BorderMovingRoomTests` ▸ `roomHoldsParkedRing`); on a wider
  desk the caps cut first and a parked ring can fall outside.
  The panel takes the room once and the ring's layers move
  inside; a ring outside it takes an exact panel for those
  frames. A ring that took the room keeps it until the late
  resync runs (`roomsHeld`, armed by `scheduleBorderResync`), so a
  focus jump between scroll steps resizes no panel (#2531,
  `BorderRoomHoldTests`), and a ring that never animated takes
  none for it; a live ring's panel returns to the ring's own frame
  at the resync's first render, while a ring retired mid-flight
  keeps the room, alpha 0, until it returns, since shrinking it
  would put the resize back on the switch path
  (`BorderMovingRoomTests`). A
  room-sized panel spans its screen, so a reader of the front
  windows leaves KiwiDesk's chrome out — every own window but a
  tiled one (`FloatDetection.normalFrames`,
  `BorderMovingRoomTests` ▸ `ownChromeLeavesFrontFrames`).

The WindowServer `.hide` arm still orders a ring out. A
KiwiDesk Space switch parks windows by moving them, so it raises
no `.hide` (no order-out on the 1↔2 runs' panel polls, macOS 27,
2026-10-03); a minimize, a hidden app or a Desktop switch does,
and those stay off the path above until a measurement says
otherwise.

## After a Space switch the focused ring arrives with its window

The ring leads a focus move inside a Space — there the moving ring
is the cue for where focus went — but after a Space switch it would
sit on an empty spot while a slow app's window catches up (#1959,
owner ruling). So a switch that brings its anchor out of the park
holds that anchor's ring through `BorderManager.holdArrival`,
armed in the one door that knows it, `spaceSwitchRetile`
(`BorderOrderCensusTests` ▸ `arrivalHoldHasOneDoor`); a window
already shown — a focus follow onto a Space a screen shows, a
wake, a restore — keeps its leading ring, and native Desktop
switches never hold (`BorderArrivalWiringTests`). It keeps to
these:

- **The held ring is ordered in dormant and revealed, never
  created late** — `sync` orders it with `revealing: false`, so the
  reveal is an alpha change and costs no round trip. The hold
  lives on the overlay, so NO order shows it — the switch's own
  raise fires a reorder and an unhide, and on the device those
  showed the ring ~300 ms early — only `reveal` or a retire ends
  it (`BorderArrivalTests` ▸ `windowServerOrderKeepsTheHold`).
  Being ordered in, a held ring needs no further order, so a
  steady sync costs it no round trip (`heldRingTakesNoFurtherOrder`).
  A ring already showing (a window travelling with the user) is
  not held, and a hold a burst replaces RELEASES its ring rather
  than showing it.
- **Only the window's own report reveals it**: an AX echo
  (`.axEcho`) or a WindowServer reconcile landing within
  `arrivalTolerance` of the frame the switch sent, which the hold
  KEEPS from its first read: a stale echo from the corner retires
  the commanded frame before the window lands (device,
  2026-10-05). Our own animation ticks are not the window
  arriving. A window that never reports gets its ring at
  `arrivalCap` (`BorderArrivalTests`).
- **Never ahead of the slide's plates lifting**: the hold reads
  `spaceSlide.play?.liftAt` live, since a burst press moves it
  (`BorderArrivalTests` ▸ `liftGatesTheReveal`,
  `BorderArrivalWiringTests` ▸ `holdReadsTheSlidesLift`).
- **The reveal fades through `BarMotion.opacityFade`, handed the
  manager's `reduceMotion` read**, so Reduce Motion cuts it in —
  stated, not guarded, as the section on a cue's Reduce Motion
  read ([borders.md](borders.md)) says of every cue. Both `makeTestCore` twins pin the
  hold's clock, timer and that read.

## A state change holds its window's ring until it lands (#2676)

**Hold a state change's ring through the one
`KiwiCore.holdRingForStateChange`**, called after the write and
only for a window our spring now moves — `KiwiCore.retile` calls
it for the pass's `stateChange`, a held pass included, and a verb
writing outside a pass for its own write
(`StateChangeSeamTests` ▸ `doorIsCalled`). A take-out, whose one write
waits for the brief pocket, holds through the one
`KiwiCore.holdRingThroughLanding` beside it, which settles the hold
at the landing (#2680, `BriefPocketTests` ▸ `takeOutPlaysAndHolds`). The
`BorderManager+StateChange` hold reveals it once the spring has
ended and the window reports near the target kept at the arm, or
`arrivalCap` later, with `stateChangeBackstop` from the arm as
the net for a spring end that never arrives
(`StateChangeRingTests` ▸ `backstopReveals`); the end reaches it
through the one chained `animation.onAnimationEnd`
(`StateChangeSeamTests` ▸ `endChainIsWired`). It shares the
overlay's hold flag and reveal with the switch's arrival hold and
never calls `holdArrival` (`BorderOrderCensusTests` ▸
`arrivalHoldHasOneDoor`). The why is `docs/design-decisions.md` ▸
*A window changing state animates under its own switch*.

## No echo is suppressed to smooth the settle tail

The untreated case is the post-settle echo that arrives while the
app is still catching up: in principle it pulls the overlay
backward before later echoes walk it forward. Leave it alone.

It did not appear under `KIWIDESK_NO_WS_TRACKING` (the QA lever
that forces the AX-fallback path on a healthy Mac, since the
symptoms are fallback-only) at the default duration, at the
shortest, or with an app frozen across the whole flight and
resumed after settle — the harshest case the mechanism allows,
where its catch-up echoes walked the ring *forward* onto the real
frame. And the guard has a known cost: after an instant
`setFrame` the echo is the only carrier of overlay updates
under AX fallback once the commanded stamp clears
(`onFrameApplied` tees from inside `animation.apply` alone, and
`syncFrame`'s `commanded` lead lasts only until the first
self-echo or the grace, #881), so suppressing it freezes the
ring in a case that works today. Re-open only with a device capture of the
backward pull; if one arrives it is an
`docs/accepted-limitations.md` row before it is a new guard.

Caveat worth keeping: that observation was made *with* the grace
in place, so it partly measures the grace. An app whose catch-up
outlasts it would have the re-sync read a partly-caught-up frame —
the same pull, one step smaller. That is a reason to keep the
grace pinned by its test, not a reason to reopen.
