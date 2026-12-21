---
paths:
  - "Sources/KiwiDeskCore/Borders/**"
  # The settle passes below are driven from App/, not Borders/ —
  # scoping this file to Borders/ alone would mean it never loads
  # for the exact file where someone would re-merge the two keys.
  - "Sources/KiwiDeskCore/App/KiwiCore+Borders.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BorderSettle.swift"
  - "Sources/KiwiDeskCore/App/DropSettleBurst.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Settle.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Borders/Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Marks.swift"
  # The state change's ring hold is armed from App/ (#2676).
  - "Sources/KiwiDeskCore/App/KiwiCore+StateChange.swift"
  # The one WindowServer stream every overlay hears through
  # (#2275), and its consumer order, live outside Borders/.
  - "Sources/KiwiDeskCore/OS/WindowServerWatch.swift"
  - "Sources/KiwiDeskCore/OS/SkyLightWindowEvent*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServer.swift"
  - "Sources/KiwiDeskCore/App/DeferredTasks.swift"
  # The marks' panel move is wired once here (#2531).
  - "Sources/KiwiDeskCore/App/KiwiCore+Bootstrap.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverlayLeads.swift"
  # The window stroke below is derived and stored beside the drag
  # markers, where a per-stroke store would be re-added.
  - "Sources/KiwiDeskCore/Tiling/WindowStroke.swift"
  - "Sources/KiwiDeskCore/Tiling/DragVisual.swift"
  # KiwiVision's plate stacks with the ring and rides its triggers.
  - "Sources/KiwiDeskCore/Vision/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+Vision*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp.swift"
---

# Focus ring & sticky mark overlays

Canonical for this subsystem (AGENTS.md §5 indexes it). Two
overlay families — the focus ring (#278) and the sticky mark
(#414) — track the same windows through the channels the
table below lists,
so they share their decisions rather than mirroring them.

A new `BorderStyle` field owes a look ruling (#1739) — styling
joins `LookKeys.styling`, anything else `LookKeys.leftOut` with its
reason; the obligation is [bars-fields.md](bars-fields.md)'s and
`LookKeysCensusTests` reds an unruled field.

The *product* rulings about these overlays (who gets a ring, why
the ring draws on an AppKit panel, why a fullscreen window gets
none) live in `docs/design-decisions.md`. This file is the
engineering side: which input owns an overlay's frame, and when.

**A ring or a mark stands aside on a window filling its screen
through the one `KiwiCore.screenFillers(of:)`** — a full Maximize,
KiwiVision's Full fill through the same verdict (#3064), and a
maximizing Monocle's tiled members (#2448, #3062, #2976) —
never the bars' Hidden reading, which reaches no overlay, nor a
Maximize or mode check beside it; a new kind of filling window
joins that helper (`MonocleMaximizeChromeTests`). A reader routing
beside it is review's, since nothing scans for one.

## One type owns "which frame does an overlay render"

`FollowSource` holds both decisions — `renderFrame` for a
*reported* frame (which also corrects a #677 size pin, below),
`syncFrame` for the steady-state rebuild — and the ring and
the mark call the same code for each. Do not re-implement either
beside a call site, and do not bolt a guard on next to one: that
is the drift the type exists to prevent, and it is invisible in
review because each manager reads fine alone.

**A new decision INPUT is what the compiler can enforce.** Adding
an input changes the signature and drags both managers through the
change. Adding an enum *case* does not — exhaustiveness fires
inside `FollowSource`, never at a call site, so wiring one manager
and forgetting the other still builds green. That is why
`syncFrame` is a whole-choice hoist (one body, called from both)
rather than a case on `applies`: `sync` asks a different question
and returns a frame, not a bool.

## The frame writers, in descending authority mid-animation

While *our own* animation drives a window, the commanded per-tick
frame is the leading truth — every other channel trails it, by
100–300 ms on slow-AX apps (Electron/WebKit). So:

| Writer | Mid-animation |
|---|---|
| `follow(.animationTick)` | always applies — it *is* the truth. One correction (#677): when the animation's target re-asks a size the app has twice refused, the tick renders the commanded origin at the learned answer (`SizePin`, computed by `TilingEngine.animationSizePin` — from the confirmed bound, or provisionally from the first refusal's candidate, because a render self-corrects at settle while geometry must stay confirmed-only), because the window performs our position sets and refuses the size — `FollowSizePinTests`. A second (#3809): on an ask KiwiDesk made itself, draw each axis at `min(commanded, observed)` at the commanded origin, the pin outranking it, only through `FollowSource.followed`, which the instant lead shares; a new window overlay takes `followedSize` beside `commandedFrame` in `wireOverlayLeads`, never a size read of its own (`FollowWindowTests`, `FollowWindowWiringTests` ▸ `ownAskFollowsWindow`, `FollowWindowCensusTests` ▸ `overlaysTakeTheSize`). Which asks are a user's is [state-and-layout-resize.md](state-and-layout-resize.md)'s (*A door running a user's resize retile*) |
| `follow(.axEcho)` | stands down (#594), and also while WindowServer-tracked (#285) |
| `reconcile` (WS bounds re-read) | stands down (#594) |
| `sync` (`updateBorders()` / `updateStickyMarks()`) | geometry stands down (#596); create, recolor and retire still run, and so does re-order where the section below says it does (#1925) |

`sync` is the easy one to miss, because it reads as a rebuild
rather than a move — its spec frame is `state.windows[id]?.frame`,
written only by AX echoes, so a retile burst or focus change
landing mid-flight snapped the overlay back to the pre-motion
frame (~31 pt on device) until the next tick dragged it forward.
Since #881 the steady state has a second input: a just-issued
`applyInstant` target leads the echo-fed spec while its echo is
pending (`syncFrame`'s `commanded`, stamped by the applier,
cleared by the first self-echo or the echo grace) — monocle
park's instant switch has no ticks, so without it the ring
drew a whole switch behind. The stash restore waits on the same
lead for its answer (#2881, state-and-layout-floating.md), so a new
`clearInstantTarget` site also ends that wait.

Whatever holds the frame must also resolve **`screen` from the
same rect**: it selects the backing scale, so a held frame paired
with the spec's screen rasterizes the ring at the wrong display's
scale during a cross-display move.

## Every window the anchor may yield has a ring slot

**The ring's slots take the active Space's own windows plus the
one `StateCoordinator.anchorVisitors(of:tiled:)` set, the same set
`focusAnchor` admits from outside the Space** (#2259). An anchor
with no slot draws no focused ring, and with unfocused rings off
every other ring goes dormant: that was a floating sticky window
the anchor admitted and the slots did not. A new class of window
the anchor may yield joins `anchorVisitors`, never the anchor or
the slot list alone (`BorderTravelerFocusTests` ▸
`floatingVisitorGetsFocusedRing`).

## Tiling off hides the rings only on its tick (#3008)

A Space with tiling off keeps its rings unless the
`tiling.off_hides_borders` tick resolves on — the profile's own
value, else the app-wide base, read through
`TilingToggleSettings.offHidesBorders(base:)` (#3089); then
`desiredBorderSpecs`
returns none for it, through the one named
`KiwiCore.tilingOffHidesRings(on:)` — never a read of the tick or
the toggle beside it. Sticky and floating marks stay: the tick
names the focus border.

## The focused ring consults the own-key-window seam

While the process holds an own key or modal window that is NOT
the focus anchor, the anchor is stale and the focused ring
stands down — the anchor draws an unfocused ring instead
(#933). A path deciding which ring is the focused one takes
that answer from the one `EventLoop.ownKeyWindow` seam. Since
#935 that seam returns ONE reading with three facets: the ring
reads the broad `number` — any own key window but a
`floatsOverWindows` panel stales the anchor — while the #929 close-return raise reads the narrow
`isDialog` facet. One closure resolves both, so the two
stand-downs can never disagree about WHICH window is key —
only about the ruled class. The why (Sparkle's alert flow, why
a number rather than a Bool, and the split's argument) lives
on that seam's own doc; the guard is
`BorderOwnKeyWindowTests`. **A non-modal own panel floating above
the normal level — KiwiHub — is looked past** by the ring and
KiwiVision's plate through the reading's `floatsOverWindows`
facet, a plate ordered under a `.floating` panel landing behind
the windows; the #929 raise and the #1532 reveal payment still
read the window (#2373, `FloatingOwnPanelConsumerTests`), and
hover focus stands down while one is key, since a focus moved
away closes it (#2378, `HoverFocusStandDownTests` ▸
`floatingOwnPanelStandsDown`).

## Two settle passes, two deferred keys

They do different jobs and want opposite timing, so they are not
one pass and must not share a slot — sharing let whichever landed
second cancel the other:

- **Visibility, early** (`scheduleBorderDropReconcile`,
  `.borderDropSettle`). WindowServer can order a ring out with no
  matching unhide; this pass's re-stack of every ring is what
  un-hides it, since a steady `sync` orders only a ring
  `needsOrder` flags (#1925). Landing mid-flight is safe *because* geometry
  stands down above — precisely, and only, for a window **our own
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
  panel ([os-private-apis.md](os-private-apis.md), #1962) — that
  it MOVES the ring is `BorderStackingTests` ▸
  `reorderMovesTheRing`, which reads the stack back. This orders
  the AppKit panel and draws nothing: the `.transient` section
  below still binds. A sticky mark stacks under the same rule —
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
  read below says of every cue. Both `makeTestCore` twins pin the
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

## A ring stays on its window's Desktop; the mark spans them

**A ring panel joins every Desktop only while its window is
carried, decided per ring from `stickyReachCarried()` and handed to
`sync` on its `Spec`** (#2149, `BorderDesktopSpanTests`,
`StickyOverlaySpanTests`). A spanning ring stood on screen through
every Desktop switch's slide until the switch handler hid it; a
single-Desktop ring slides away with its window. A carried window
changes Desktop under its overlays (#1145), so its ring spans, as
the sticky mark always does — a single-Desktop panel strands
either on the origin (device-observed 2026-09-01). Two
obligations:

- **Re-home a ring through `BorderOverlay`, and only where it must
  move Desktops** — it stopped spanning, since dropping the flag
  leaves a shown panel on every Desktop (device, 2026-10-10), or it
  returns from dormant on a screen showing another Desktop than the
  one it was last ordered on, read from `DesktopMemory.shownSpaces`,
  which the switch handler files at its HEAD. Never move a LIVE
  ring by the Desktop: its window may still be leaving with the old
  one, a slow app's vanish trailing the switch. The re-home owes an
  order-out and an order of its own; a reorder event or a settle
  pass never re-homes, and no WindowServer read decides it
  (`BorderDesktopSpanTests`).
- **A new overlay panel that follows a window states which kind it
  is** — on the window's Desktop, or on every Desktop because a
  carry moves its window — and `StickyOverlaySpanTests` gains its
  clause.

## An overflow mark follows its window like the sticky mark (#2235)

The "+n" on a run's edge window is a third overlay family, and
**it rides every channel the sticky mark takes, through the one
door per channel in `KiwiCore+Marks.swift`** — `updateMarks` for a
sync (the settle passes' `reassertOrder` included), `followMarks`
for the tick and the AX echo, `oweMarkOrder` for a carry — plus the
WindowServer bounds and restack through its own `WindowServerWatch`
consumer, its frame decided by `FollowSource` like the sticky
mark's. A channel the sticky mark gains is added through that door,
or as a twin spelling in the same file, or is ruled sticky-only
with its reason; `MarkFamilyParityTests` reads the members off the
source and holds the doors, the ruled single-family syncs and every
other member twinned file by file. **What it draws is derived from
`TilingEngine.runCovers` in the one `overflowMarkSpecs`, synced at
the tail of every `updateBars()`**, since it wears KiwiShelf's look
and the shelf repaints from many sites with no pass, and it stands
down on the stand-down set that same bar pass took, never a second
reading (`OverflowMarkPanelSeamTests`, `OverflowMarkWiringTests`).
Its overlay is keyed by the run END,
never the anchor, so a scroll step re-anchors one panel rather than
minting another. It stays on its window's Desktop, spanning only
while that window is carried — the off-transition's re-home is
`StickyOverlaySpanTests`' needle, its on-screen effect review's —
and its panels order in nowhere in a `makeTestCore` twin
(`ordersPanels`).

## A cell plate stands in its window's cell (#3808)

`CellPlateOverlay` draws one panel per plated window. **Which
windows plate, and where, is the engine's verdict, never the
overlay's**: the overlay draws what `updateCellPlates` hands it
from the pass, in the retile's tail, and decides no floor of its
own. [state-and-layout-plates.md](state-and-layout-plates.md)
(*In a layout that plates*) owns that verdict, the parking, the
opening and the plate-motion hold; it does not load under
`Borders/`. What binds here:

- **The panel stays on its window's Desktop**, never every
  Desktop (`StickyOverlaySpanTests` ▸
  `cellPlateStaysOnItsDesktop`).
- **A plate's buttons press through the window actions' doors,
  `pressClose` and `pressMinimize`** (#3854), never a seam call
  or an AX write of their own: the doors refuse KiwiDesk's own
  window and cue a refused press (`CellPlateButtonsWiringTests`,
  `CellPlateButtonsTests`).
- **A plate's buttons read Reduce transparency and Increase
  Contrast through `LiquidGlassGate` in their draw, and redraw on
  the pair's own observer**, which leaves with the window or the
  view: a face drawn otherwise — a glass view, a face cached at
  `dress` — owes the same solid stand-down and trigger
  (`CellPlateButtonsGlassTests` ▸ `solidFallback`, `flipRedraws`).
- **Play an opening at `BarPanel.belowShelf`**, above every
  window and under the shelf, since a raise landing mid-flight
  out-orders any order, and drop it to `.normal` at its landing.
  Write a plate's level only in `show` and at `make`
  (`BorderOrderCensusTests` ▸ `cellPlateOrderSitesAreCensused`). Its ring holds through
  `holdRingThroughLanding` until the window shows, never on the
  cell the plate grows out of.
- **Its motion names its Reduce Motion read at its own site**,
  as every cue's does (below); the file is a ruled entry in
  `BarMotionSeamTests`' `allowed` map.
- **A plate moving cells in a relayout rides the windows' spring,
  never a curve or duration of its own** (#4069): take the spring
  from `AnimationEngine.windowSpring` in the pass that moves the
  windows, never from a setting, since a pass may run at another
  pace; step it through `CellPlateSlides` on the plate's own
  screen's clock; and drop the slide wherever the plate is placed
  or played instead, or the next tick drags it back. The opening
  and the cover keep their eased `flight`. It rides the spring's
  position and size, not the window size channel's step or rate
  (`SizeStep`), so under a size rate a plate edge may still part
  from a neighbour's. Its panel resizes through AppKit each tick,
  as its eased slide did; it is no follower, so the SkyLight move
  above does not bind it (`CellPlateSlidesTests`,
  `CellPlateWiringNeedleTests` ▸ `movedPlateSlides`,
  `placeDropsTheSlide`, `windowsRideTheSharedSpring`).
- **Its panels order in nowhere in a `makeTestCore` twin**
  (`ordersPanels`), and it orders its panels out in its own
  `isolated deinit` (`OverlayPanelDeinitCensusTests`).
- **An overlay following a plated window rides the plate, decided
  in `FollowSource` by its `standIn` input** (#3814): a sync takes
  the plate's frame over every other input, a tick and an echo
  stand down, and a WindowServer bounds read takes
  `boundsFrame`'s answer unchanged. Every overlay reads the plate
  through the one closure `wireOverlayLeads` hands it, over
  `KiwiCore.overlayStandIn(of:)` and the engine's `plateStandIn`,
  which reads the plates the overlay draws (`standingPlates`) —
  never a plate read of its own; a mark stacks above the plate's
  panel (`OverlayStandIn.panel`), and a plate ordering owes the
  marks a stack (`onOrdered`). The ring takes the frame alone and
  stacks with its window, so its outer stroke stays visible
  beside the plate (`PlateOverlayFollowTests`,
  `OverflowMarkPlateTests`, `CellPlateWiringNeedleTests`). A new
  window overlay takes the same input. The stand-in is the
  settled plate's frame, never a play's flight — the residue
  #3814 records: an opening's overlays wait at the old cell until
  the hold releases, and a cover's move onto the cell as its hold
  releases, ahead of the plate's flight. Following the flight is
  a change of that record first.

## The pocket rides the bar pass (#2678)

**Sync the pocket only through `updatePocketPlate()`, inside
`updateBars()` with the pass's pinned slots, Auto mark centres and
stand-down, ahead of `syncShelves`**, so each shelf mounts this
pass's pocket; a path that changes what it shows without a bar pass
calls it, as an emptied pocket does, and a path that changes whether
it STANDS — a drag starting or ending, a play's hold — calls
`updateBars()`, since the bar pass refreshes what places it: the
slot, the strip it stands inside and the stand-down. **Whether it
shows is the one `pocketStands`** — `pocketRests` (its Show is not
Hidden, #2978), a drag, a play, or on one screen its list, open or
being opened by `pocket.toggle_list` (#2974, `PocketListKeyTests` ▸
`oneScreenStands`) — a drag counting only through the one
`pocketDragShows`, which `kiwishelf.pocket_drag_reveal` gates, and a
handle's approach standing down during a drag it holds back
(`pocketDragHeldDown`) (#3522, `PocketDragRevealTests`,
`PocketApproachTests` ▸ `dragHoldsTheApproachDown`); no reader
turns `pocketPlate.dragging`, which also tells the revealer a
window moves, into a standing pocket beside them, which is
review's — while the shelf's plan states the pocket by
`pocketRests` alone, so a drag, a play or the list moves no bar (#2793,
`PocketShelfWiringTests` ▸ `dragStandsThePocket`,
`PocketListKeyTests` ▸ `oneWindowStandsAndCloses`); it waits out a
Desktop switch's read, which holds that pass
(`PocketListKeyTests` ▸ `waitsForTheSwitchFold`). **A verb that
draws and moves no window returns ahead of the setters' forced pass
in `layoutCommand`'s dispatch**, as `toggle_reveal` does, or a press
re-lays the Space (`PocketListKeyTests` ▸ `runsNoPass`). **Where it is is the one
`pocketPlace(on:)`, which the drawing and `pocketLanding(on:)` both
read** (`PocketPlaceTests` ▸ `landingIsTheDrawing`): its slot on a
bar edge while it rests, read off `ShelfArrangement.arrange(…pocket:)`;
under Hidden just inside that edge's bar strip at Position, a
drawn one or an Auto bar's while it hides (`pocketStrip`), opening
no slot (#2793, `PocketInsideTests`); else the whole mark
(`pocketMarkFrame(on:)`) under Hidden, which draws no handle, or
where `TilingSettings.pocketRest` says `.mark` (#2784); else its
handle risen — on an Auto edge in its slot band, as the resting
arrangement places it (`ShelfMarkPlacement.pocketBand`,
`ShelfHandleStripTests` ▸ `pocketStandsOnTheSlot`), else at
Position — never a frame of its own beside them. A bar's reveal or
retract leaves that place alone, the handle and a risen pocket
included (#3432, `PocketHandleBesideRevealTests`). The Hidden
pocket slides out of its edge
(`BarMotion.playPocketEntrance`) and its panel orders out only at
the slide back's landing, through the overlay's `afterLeave`, a
return before it keeping the panel; every order-out drops its hover
through the one `orderOut(_:on:)` (`PocketPlaceTests` ▸
`leaveLandsOrReturns`). On a bar edge while it rests it is a shelf
section, its rules [bars-pocket.md](bars-pocket.md)'s.
**A handle rises through the revealer's one approach, never a delay
or push rule of its own** (#3368): `filePocketApproaches` files it
as the pocket's `ShelfRevealer.Key` through `Target.along`, the
approach across its band alone, and the panel hands it the moves
over itself through `onMove` (`PocketApproachTests` ▸
`viewIsWired`); what the pocket key shares with the bars and what
it does not is [bars-handles.md](bars-handles.md)'s. Whether it stands risen is the
one derivation in `pocketPlateSpecs`, and its rise before then is
the approach's fill read as a timeline through the one
`PocketRiseTimeline` — waited, scrubbed, hurried on the tab from
where it stands, and sunk back on a leave through
`BarMotion.playPocketScrub` and `playPocketSink`, never a clock the
view reads. Where the one `BarMotion.pocketScrubs` stands the rise
down, the same fill runs on the tab's core instead, through the one
`BarMotion.playHandleFill`, which Reduce Motion keeps and which
steps to full under Off or the Reveal off (#3471),
the pocket holding its resting room (#3368 amended;
`PocketApproachTests` ▸ `reducedFillsTheTab`,
`PocketRiseTimelineTests`). A sink keeps the risen room until its
landing, through the overlay's `afterLeave`, whatever shows meanwhile
(`PocketApproachTests` ▸ `leaveSinks`); that room takes the
pocket's clicks as the risen pocket does (owner, 2026-11-16), and
while the rise runs only the pointer on the tab lights it (`PocketApproachTests` ▸
`riseLightsOnlyTheTab`). Its hover lifts nothing: the tab goes to
the fill ink in place, through the one
`PocketHandleView.tabCore` (#3366, `PocketApproachTests` ▸
`hoverLightsInPlace`, `ShelfHandleDrawTests` ▸ `tabBrightens`),
and while the pocket holds something it rests there too (#3384,
`ShelfHandleDrawTests` ▸ `tabBrightens`); an empty pocket fades its
kiwis alone through `paintFade`, the whole mark its panel
(`PocketApproachTests` ▸ `kiwisFade`, `wholeMarkFades`); the tab
rests full from what the pocket holds (`PocketHandleView.holds`),
never from its light. **Every rise transition starts from where the
pocket is drawn and runs the distance left times its pace, through
`PocketRiseTimeline.progress(shown:start:)`**, the pace the spec's
`riseFast` names; the revealer's clock decides only WHEN it opens,
and `risen` arriving runs the damped spring from where it is drawn,
so the two may part without a jump. A risen pocket going to rest
sinks; whether a handle was up is read from the spec it last wore
(`PocketPlateOverlay.before`), never the view's own state; and the
view's `sink` token is the one owner of a sink, its landing ending
only its own (#3383, `PocketRiseSequenceTests`).
**What it counts and shows for is the one
`pocketPlateWindows`**, never `pocketedWindows` beside it: the
general list, then while it rests the apps' own pocket
windows, built from `generalPocket` and `keyedPocket` and never a
filter beside them (#2923). **What it lists is the one
`pocketListWindows`**, the same under Hidden too, where a key
can open it (#2974,
`PocketListKeyTests` ▸ `oneWindowListsKeyed`). A reader that means the
general list alone takes `generalPocket`. Its list is the bars' click-held peek, its panel
answering `shelfBeyondBars` (`PocketPlateTests`); the peek and its
VoiceOver menu set the keyed windows last, under the Pocket Keys
header, through `BarPeekSource.keysPocketWindows`
(`PocketListKeyedTests`). **VoiceOver's press on the plate opens
that menu, never the peek**, which is hidden from accessibility:
the plate's `onPress` takes the peek's one `openMenu` door, never
the click's list (#2936, `PocketPlateVoiceOverTests`) — save an
empty pocket, whose press and click both grow the empty state,
a peek body that speaks (#2941, `PocketEmptyPlateTests`). A
key-opened list speaks too, since no menu twins it: its `keyed`
anchor lifts the first window row (#2974, `PocketListKeyboardTests` ▸
`keyLiftsTheFirstRow`) and gives each row a button
(`PocketListSpeechTests` ▸ `rowsSpeak`).
**An empty pocket's content is `pocketEmptyState`, read when the
peek shows**: each chord through the one `pocketVerbChord` hook,
never `menuChord`, a line only while its key is bound, and `pocket`'s
line worded on the one `pocketPutBackNext` its verb steps by
(`PocketEmptyPeekTests`). **As a drop
target it acts through `pocket` naming the window and lights on the
one `pocketNamedRefusal`**, the bar menus' Pocket Window door, so
the light and the drop never disagree, and it takes a drop only where it is lit — a refused
window drops as it would anywhere else, told why. It shows for a
move alone, latched off once the gesture reads as a resize, ranks
after the Space Bar at move and drop alike, takes a drop only once
the pointer has been off it, so a drag that starts on its spot
never pockets its window (#2793, `PocketDropTests` ▸
`startOnThePocketArmsLater`), and every way a gesture
ends — a drop, a bar relocate, a cancel — goes through
`finishPocketGesture` (`PocketDropTests`).

## The ring's drawing has one home (#3777)

**Draw a ring's stroke, glow and sheen only through
`BorderRingLayers`, chosen by `KiwiCore.borderSpecs`** — the
panel's `AppKitBorderOverlay` and a look card's
`LookCardRingsView` alike; a second drawing, a SwiftUI sketch
included, drifts from it the day either changes.
`LookCardRingsTests` holds the card's rings to the look's glow and
unfocused rule; that no other host draws a ring is review's.

## The ring draws on the `.transient` panel, never a raw window

**A ring renders through `AppKitBorderOverlay` in both draw
orders, and a new drawing path for a window overlay keeps
`.transient`** (#1917). On macOS 27.0.1 (measured 2026-10-02) a
raw SkyLight window stays composited over the Mission Control
overview at its desktop frame, pinned to its target's Space or
not, with no window call found that hides it; `.transient`
does. Do not bring a private
drawing backend back for a crisper front order —
`BorderMissionControlTests` reds a non-AppKit ring or a panel
without the flag, and whether the flag still hides is a device
check no test can make.

**Every panel Core builds keeps `.transient`, not the ring's
alone** — the shelf, the Space slide stage and the drag ghost
included (#3995). A panel that must show in Mission Control joins
`OverlayPanelTransientCensusTests`' `allowed` map with its reason.

## KiwiVision's plate stacks with the ring (#2103)

One plate per screen dims everything below the focused window. It
is an AppKit `.transient` panel joining every Desktop, ordered
only through AppKit, so the `.transient` and #1962 sections above
bind it too (`StickyOverlaySpanTests` ▸ `plateJoinsAllSpaces`).
Obligations:

- **Stack the plate under the target's ring where the ring draws
  behind its window, and under the window otherwise** — the anchor
  is the one `BorderManager.ringPanel(of:)` reading, taken by the
  sync and kept for the restack, never re-derived beside either
  (`KiwiVisionCoreTests`).
- **The plate stays a child window of its `cornerPanel`, and every
  order and the hide's order-out go to that parent**, or macOS's
  window-sharing picker offers no window under the plate
  (`VisionPlateCornerTests`; the measurement and the routes that
  failed are in `docs/design-decisions.md` ▸ *KiwiVision's plate is a
  child window, so a window under it can be shared*). A new
  screen-sized panel that stands takes the same shape; one that only
  plays is on screen only while it plays
  ([input-and-animation-space-motion.md](input-and-animation-space-motion.md)). That the
  picker still skips a child is a device check.
- **The plates stand down while macOS's window-sharing picker is
  open, and the window list alone says whether it is** (#3968). A
  WindowServer create or destroy only owes a look at `listWindows`,
  through the one `noteVisionPickerChange`, and a create's only
  where a new window sits on the picker's layers: macOS repeats both
  for a window that stays, so never count them. Nothing looks while
  KiwiVision is off or no picker is open, and an open one is looked
  for again on its own, or a lost destroy leaves the plates down for
  good
  (`KiwiVisionPickerTests`). The sign itself — Control Center's
  windows on `pickerLayers` — is a device check on a new
  macOS.
- **Re-stack a plate only from the ring's triggers, through the
  ring's own `BorderManager.ordersOverlay` gate**: the sync at the
  tail of `updateBorders` (the focus moved, a settle pass, no
  WindowServer stream) and the watch's restack phase — a reorder
  event, or the float-tier raise's landing (#2284) — which runs
  the plate AFTER the ring's own re-order. Every plate order goes
  through `VisionManager`'s one ordering door, below or above, and
  a new caller of a plate's `order(below:` or `order(above:` owes
  its ruling in `BorderOrderCensusTests` ▸
  `plateOrderSitesAreCensused`, which also needles the hook's
  place.
- **Watch the target whatever the border setting**: the target
  joins the WindowServer request under KiwiVision's own consumer,
  so a plate re-stacks with borders off (`KiwiVisionCoreTests` ▸
  `targetWatchedWithoutRings`).
- **Floats are dimmed by the plate, never by panels of their own**
  (#2103 owner ruling 2026-10-15, withdrawing ruling 3's per-float
  veils): a raised float lands directly under the focused window
  (#2287), so while a plate shows, KiwiVision's consumer also hears
  the float tier and a float's own reorder event re-stacks the
  target's overlays through the one watch door, the plate landing
  above the float in that event's turn rather than at the raise's
  end. Gate it
  on a shown plate, since each call is a ring and mark order on the
  switch path (#1925) (`KiwiVisionFloatLandingTests`,
  `BorderOrderCensusTests` ▸ `watchRestackSitesAreCensused`).
  Re-adding a per-float panel needs a new ruling.
- **An overlay that hears WindowServer's per-window events
  connects to the one `WindowServerWatch` under its own
  `Consumer` case** (#2275), whose declaration position is its
  place in every phase's fan-out — the mark ahead of the ring so
  it stays above a front ring, the plate after it — and calls no
  `SkyLightWindowEvents` door itself; the watch owns the request,
  `isActive` and the one gated bounds read
  (`WindowServerWatchTests` ▸ `phaseOrder`,
  `WindowServerWatchSeamTests`). A new consumer rules its
  position in the change that adds it.
- **Read a screen's own stand-down from the shelf's**, filed once per pass by
  `updateBars()` through `noteVisionStandDown`, never a
  `shelfStandsDown` read of the plate's own: that read is a
  WindowServer round trip per screen on the switch path. It is a
  native fullscreen Space or a presentation alone, never a
  Maximize, which reads the bars Hidden (#3346): a screen showing a
  Maximize keeps its plate, so the menu-bar band beside the notch
  stays dimmed (#3061, `FullscreenStandDownTests` ▸
  `maximizeKeepsThePlate`). The sharing picker (#3968) is the one
  other source, for every screen; the two meet in `visionRequest`
  alone.
- **Stand the blur down under Reduce transparency at the one
  `KiwiCore.kiwiVisionDrawsBlur` door, keeping the dim, and read
  whether the blur draws through that door alone** — the plate's
  `visionRequest` and every Settings surface naming the drawn blur
  included, never the stored `visionBlur` beside it, which would
  draw or name the blur under the setting. The plate draws `hud`
  where glass cannot, so the door asks no platform glass
  (`OverlayGlassGateTests` ▸ `overlaysTakeTheGate`,
  `KiwiVisionCensusRenderTests` ▸ `pictureReadsTheDoors`,
  `KiwiVisionSettingsTests` ▸ `flipRedraws`).
- **Every change of the live app-wide values reaches the plate and
  the appearance ledger through the one `appWideLedger` `didSet` →
  `appWideLiveChanged`**, which compares the whole stored group, so
  a new plate input joins `AppWideSettings.Vision` rather than
  being compared beside it (`VisionAppearanceSeamTests` ▸
  `transitionIsWired`, `KiwiVisionStoredTests` ▸
  `valuesRedrawThePlate`).
- **Switch the system appearance only through the one
  `VisionAppearanceSwitch` seam, and move it only through the one
  `retargetVisionAppearance`** — on, off, a new ask, `stop()` and
  `start()` ahead of `loadConfig` — judged against the appearance
  the debt FOUND, never a read taken right after a switch, which
  may not have landed. Every writer of what KiwiVision draws goes
  through the one `setVision` — the public `setKiwiVision` is a
  gated pick over it — `stop()` pairing its clear with the
  transition (`VisionAppearanceSeamTests`). The debt is
  this Mac's state, so it waits in the app's defaults, never the
  config folder, stored BEFORE switching away and cleared going
  home only once a switch was taken; both `makeTestCore` twins
  pin the inert machine (`VisionAppearanceSeamTests`,
  `KiwiVisionAppearanceTests`).
- **A plate's mask never orders, and reads its windows through
  one list seam** (#2103 ruling 21). A mask is a `CAShapeLayer` on
  the veil's content, which clips the blur with the dim (v2 probe
  P8, `VisionMaskPlateTests` ▸ `realPlateTakesTheMask`); a re-mask
  sets a path only where it changed and calls no `order(below:`,
  since one routed through the order gate costs a WindowServer
  round trip per pass (`VisionMaskPlateTests` ▸
  `reshapeOnlyOnChange`). The windows run front to back in
  `VisionMask.Window`s, each hazed or a hole; a shown Space's
  member takes the frame the engine last sent, every other app's
  window the cached `VisionManager.listWindows` read — the one
  front-to-back read, `KiwiCore.liveFrontWindows`, its readers held
  by `ScreenCoveringCallerCensusTests` ▸
  `frontWindowSeamReadersAreRuled` — and a window tracked at the
  read never re-enters it as another app's
  (`KiwiVisionClearWallpaperTests`
  ▸ `departedTrackedWindowStaysOut`). A pass reads the cache; a new
  read is owed by a settle pass, an empty cache or an event that
  adds or removes a window, through the coalesced `oweVisionReshape`
  — never by the pass itself — and a listed window's own WindowServer
  event moves or drops its entry, its reorder re-masking rather than
  re-stacking the plate (`KiwiVisionClearWallpaperTests` ▸
  `listReadCadence`, `eventsKeepTheMaskFresh`). Both `makeTestCore`
  twins pin the seam empty. **Every Core read of a KiwiVision
  setting goes through the one resolver, `VisionLook`**
  (`KiwiCore.visionLook`, `AppWideSettings.look(lens:)`), never
  a flat `appWide.vision…` field beside it: a plain read is
  wrong only while a lens is on, which no plain-mode suite sees
  (#2103 v3, `VisionLookSeamTests`, `VisionLensTests` ▸
  `resolverAppliesEveryField`). **A window's clear verdict is decided
  once per pass, per process, in `KiwiCore.visionClearPids`**, and
  "the same app" is the one identity door,
  `EventLoop.names(_:appOf:lookingUp: false)` — never a bare pid
  compare, which drops #1785's sibling processes, and never a
  LaunchServices lookup on the pass (#1936) — so a further clear
  source joins that function, as Never dimmed did, keyed by
  `AppRef.listKey` — the bundle id read with the list, or the
  process name — whose LaunchServices read runs at a list read
  alone, only while the list is non-empty and only of a process
  the cache has not seen; a source that judges a window rather
  than its app — a lens member, whose title rule may clear some
  windows and not others — is read per window in the walk through
  the one `visionLensClear`, keyed the same way, and the pocket's
  clear windows (#2446) are the second per-window source, read
  through the one `visionPocketClear` by both the walk and
  `lensKeySkip`, so the plates and the lens's keys never disagree
  about them: every out pocket window, which asks for the mask
  itself, and behind a focused one the last window that is no pocket
  window, which a lens judges instead. `noteVisionLastWindow` files that
  window ahead of `updateVision`'s off guard. Never read it from a
  slot's `cameFrom`, which stays the put-back's, or from
  `focusRecency`, which would let another window stand in for a
  closed one
  (`KiwiVisionPocketTests`; `KiwiVisionClearAppTests` ▸
  `siblingProcessIsClear`, `KiwiVisionNeverDimmedTests` ▸
  `neverDimmedAreHoles`, `bundleLookupsAreBounded`,
  `KiwiVisionLensActivationTests` ▸ `membersAreClear`). The mask
  walks path booleans only down to the last clear window, its
  length the one `VisionMask.walkedCount` (`VisionMaskTests` ▸
  `walkedCountStopsAtTheLastHole`), and builds nothing for an
  unchanged input (`VisionMaskPlateTests` ▸ `reshapeOnlyOnChange`).
- **A lens override Settings draws no row for is listed in
  `VisionLens.luaOnlyOverrides`, cleared by the crossing and left
  out by every door that stores running lenses into a `gui.json`
  the GUI manages (#3246)**: the Lua-to-GUI adoption takes
  `VisionLens.settingsDrawn`, and a new such door takes it too
  (`KiwiVisionLensWiringTests` ▸ `overridesHaveRows`,
  `AppWideCrossingEndTests` ▸ `luaAdoptionDropsLensFade`).
- **What KiwiVision draws — off, plain or a lens — is one value
  with one writer, `setVision`, and the lens on follows the stored
  lenses through the one `followActiveLens`**: a write that removes
  or empties it turns KiwiVision off, one that stores it under
  another spelling re-keys it, and a write that renames a lens
  says so in `setAppWide(…renamingLens:)`, alive for that write
  alone, so it re-keys there, never beside it, the lens page's
  Save included (`LensPageSaveTests` ▸ `activeFollowsTheSave`,
  `VisionAppearanceSeamTests` ▸ `oneOnOffWriter`,
  `KiwiVisionLensActivationTests` ▸ `activeFollowsDefinition`,
  `KiwiVisionLensRenameTests` ▸ `activeFollowsTheRename`,
  `persistingRenameFollows`). **A lens is matched by the one
  `AppWideSettings.sameLens`**, never a case compare beside it.
  **Settings draws a lens row for every stored lens and every lens
  a binding names, through the one `KeybindingCatalog.lensOffer`**,
  never for a lens only a session `define_lens` holds, since a
  chord outlives the session; a row owns every spelling of its
  lens (`NavCommand.owns`), so no chord is hidden in any layer, and
  a row for a lens no store holds stays bindable, since a Lua-owned
  setup defines its lenses on every load (`ShortcutsLensNamingTests`). **A GUI write of the lenses seeds from
  and writes the settled list, never the live one**, so a session
  `define_lens` or `delete_lens` never reaches `gui.json` (ruling
  40): the lens page's draft is `LensEdits`, seeded from
  `kiwiVisionStoredLenses` and laid over each list it writes
  (`LensPageSaveTests` ▸ `sessionLensStaysSession`,
  `LensEditsTests` ▸ `appliedKeepsSessionLenses`).
- **A lens's reach is read from adoption state, and followed on
  every change of it** (#2103 rulings 16, 38). A profile leaves a
  lens out through its sparse `lens_reach`, keyed by
  `VisionLens.reachKey`; the live profile's marks ride
  `ActiveProfile`, refiled on every write of its file, and the one
  `profileLeavingOut` reads them over `liveHome` before the
  ownership read, which touches disk — never the profile file on a
  switch path (#1245). `ProfileManager`'s `active` and a config
  load re-judge the lens on through `liveProfileChanged`, and a lens
  turned off for reach says why through its `VisionChangeCause`
  (`KiwiVisionLensReachTests`). A path that moves who owns the
  setup — `gui.json` or `init.lua` written — without a config load
  owes the same `liveProfileChanged` call. **A lens rename or delete owes
  every profile's `lens_reach` a re-key or a clear, and every stored
  binding naming it the same** in the same write, or a later lens of
  that name inherits "left out" and the old chord — through the one
  `VisionLens.reach(_:renaming:to:)` / `reach(_:deleting:)` and
  `KeybindingCatalog.renameLens` / `deleteLens`, which compare names
  through `sameLens` (`KiwiVisionLensRenameTests`,
  `ShortcutsLensRowsTests`). The binding crossing rewrites the Lua a
  rule-reach key is built from, so the lens page's Save applies both
  crossings to the shared base, every profile file and the reach
  snapshot in the one layer pass ahead of the row encode
  (`lensPass`), every rename of a draft at once, as one stored →
  page name map, or a swap merges two lenses — the chords through
  `KeybindingCatalog.renameLenses`, the marks through
  `RuleReachSnapshot.renameLenses` — and an "Applies to" pick
  rewrites every saved profile's marks there too, its lenses
  written after that rule half lands and before any `gui.json`
  write of the Save, on every Save door (`LensPageSaveTests`).
- **A step KiwiDesk's own navigation takes skips what a lens leaves
  out, through the one `lensKeySkip`; a pick skips nothing**
  (#2103 rulings 35, 44, 45). `navigate` asks it once and threads
  it into every navigation model — the geometric search and its
  float tier, scrolling's and monocle's rows and track's index
  math through `Navigation.arrayStep`, whose wrap asks it too —
  and the scroll gesture's own-order step takes it beside. A
  navigation model takes `skip:` with no default, so a new model
  or caller threads it rather than inheriting "skip nothing" —
  review's, since nothing scans for a default. Membership is the
  plates' per-window `visionLensClear` and `visionPocketClear`,
  never an app-set test,
  while the window switcher's split stays by app (`lensHolds`,
  ruling 36). A click, a bar item, hover focus and the window
  switcher are picks and never ask it (`KiwiVisionLensFocusTests`,
  `KiwiVisionLensWrapTests`, `KiwiVisionLensGestureTests`,
  `KiwiVisionLensJumpTests`).
- **A lens's delayed clear is ONE hold, judged at every re-draw
  before its sync** (#2103 rulings 12, 14, 30, 34): `updateVision`
  asks `settleVisionHold` with the target it is about to draw, so a
  new target ends the old hold and may begin one, and a lens that
  stops asking — off, Keep focus off, a delay of 0 — ends it there.
  A hold begins on a CHANGE of target to a window the lens leaves
  out, after a sync that drew the mode on a screen not standing
  down — never KiwiVision turning on — through the one pure
  `VisionHold.begins` verdict; its exemptions — Never dimmed, an
  overlay, KiwiDesk's own window, the clear window's dialog, a
  fresh click that landed it — join that verdict, not a call site.
  It ends at its `.visionHold` deadline, on a press the stamp says
  reached the held window (`visionPressed`, beside `stampLeftClick`
  in the press fan-out), at a settle and at `stop()` — every end
  through `endVisionHold`, since its pill has no timer — and never
  on typing. The pill takes its own overlay, so a refusal flashed
  on the held window never replaces it, and follows the frame last
  sent at each settle, never a re-layout (`KiwiVisionHoldPillTests`).
  While a hold stands the plates order ABOVE the held window and
  its own reorder event re-orders them there, since an activation
  lifts it back (v3 probe P9), and the mask walks it hazed in front
  (`KiwiVisionHoldTests`, `KiwiVisionHoldExemptionTests`,
  `KiwiVisionHoldWiringTests`).
- **Only the window the focus stops keeping clear
  (`visionFocusClear`) fades, and its fade starts and
  commits through the one `fadeLeaving` ahead of the plate's order
  in `sync`** (#2417). Whether a fade is owed is the one
  `KiwiCore.visionLeaving` — a tracked window on a shown Space, so
  a Space switch fades nothing (#2228), never a window a lens held
  or an out pocket window, both ends read through
  `visionFocusClear` so a focus moving onto a pocket window leaves
  nothing (`KiwiVisionPocketFadeTests`)
  — and the plate never orders above the new focus for it. The
  fade's masks reach WindowServer before the order, or the window
  left is covered whole for a frame, and so does any changed mask,
  whether or not a fade is owed (`VisionLeaveFadeSeamTests`,
  `VisionLeaveFadeTests`, `KiwiVisionLeavingTests`).
- **A change of KiwiVision's maximize fill owes the plates one
  re-mask at the late resync** (#3064): the window left is still
  shrinking when its fade masks its slot. Flag it through the one
  `KiwiCore.retireEndedFills`, and route every new retire through
  it, never `retireEndedMaximize` direct; pay it through
  `payVisionSettleReshape` at the tail of `runBorderResync`, never
  a reshape of its own on the focus path (`KiwiVisionMaximizeTests`
  ▸ `settleReshape`).
- **Nothing focused shows no plate**, a standing one included, so
  no plate stays stacked under a window that left
  (`VisionManagerTests` ▸ `noTargetNoPlateShown`).
- **Its on/off is a session value, carried by no snapshot**: off at
  every launch, an in-place restart included, and off when the
  core stops — silently, since a stop is no toggle to announce
  (`VisionManagerTests` ▸ `clearIsSilent`).

## Never gate an overlay pass on the global animation count

`AnimationEngine.activeCount` is a poor proxy for "is *this*
window moving?", and the per-window predicate (`syncFrame`,
`isAnimating`) is always available. Two concrete reasons:

- A global gate discards a whole pass because of one window,
  stranding every window that did settle.
- The count has an **absorbing state**: an animation that never
  settles keeps the count above zero forever, and the settle
  signal dies with it — see
  [input-and-animation-animation.md](input-and-animation-animation.md), which owns
  that mechanism. Note what this does *not* mean: ungating a
  consumer does not rescue it, because the arming path is behind
  the same signal. The fix belongs in the engine and is there:
  #599 removed the known cause, and #611's watchdog force-settles
  an animation that outlives its age bound rather than letting it
  hold the count above zero for the session
  (`AnimationSettleWatchdogTests`). Netted is not the same as
  impossible, and the absorbing state is still the reason not to
  use the count as a per-window proxy.

This is scoped to using the count as a **proxy**. Waiting on it
for a genuinely global precondition is correct and stays —
`scheduleZOrderRestore` and the deferred focus raise both do,
because a raise issued while any frames are still landing arrives
late on slow apps.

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

## A cue's animation names its Reduce Motion read at its site

The cues honour the setting, and nothing holds them to it. The
bars next door were routed into one home so a scan could watch
them (#1078, [bars-motion.md](bars-motion.md) ▸ the bars start
motion in one home); the cues were left where they are, deliberately — they
already stand down, so a conversion would remove no defect and
buy churn. What that leaves is an obligation with no guard
behind it, which is exactly why it is written down:

**A cue that starts an animation names its Reduce Motion read at
the site that starts it**, and the read is `ReduceMotion.isOn`
(input-and-animation-animation.md, #3238) — read in the overlay
(`StickyMarkOverlay`, `SizeLimitOverlay`) or handed in as an
argument (the dead-end bump takes one from
`KiwiCore+DeadEndCue`). A new cue that names it in neither place
ships ungated, and no suite in the tree will say so; review is
the whole net.

One thing IS held, and it is narrower than it looks: the overlay
files that animate today are ruled entries in
`BarMotionSeamTests`' `allowed` map, which scans all of Core —
so a FOURTH file here that starts motion reds until someone
rules it, and a ruling whose file stops animating reds too. What
that map cannot see is a second ungated starter added to one of
the three already in it, which an entry exempts wholesale. So
the obligation above is the net for the inside of those files,
and the map is the net for the next one.

## A cue that pops past its resting size takes room for it

**A cue that scales its plate past the resting size hosts the
plate in a room `PopRoom.panelFrame` grows by the peak of the
scales it plays, and pops about the plate's centre through
`PopRoom.transform`** (#2033, the sticky mark's pill after it).
A panel sized exactly to its plate clips the pop at its edge, and
a view's layer keeps AppKit's corner anchor, so an unshifted scale
grows the plate up and to the right. A cue whose plate also
RESIZES while it pops sets the room for the whole resize at once
and animates only the plate inside it: the pop's matrices are
built for one size, and a room animating beside the plate gives
its margin at neither end. `SizeLimitPillPopTests` and
`StickyMarkPopTests` (which reads the transforms the expand
actually added) hold the two cues; a third owes the same clause,
and review is what notices one — no scan finds a new pop. The
principle is the moving ring's room (#1937, above) one level
down: a surface that changes size while it moves takes its room
once and moves inside it.

## A refusal pill says at its door whether VoiceOver hears it

**Both `flashRefusalPill` doors take a required `announce:`, and a
pill that speaks does so through the one `BorderManager.announceRefusal`
seam, which both `makeTestCore` twins pin inert** (#2480). A pill is
drawn for the eye alone, so a refusal that is ONLY a pill — the
Hyper key with nothing to do, whose beep it replaced — leaves a
VoiceOver user with nothing; a cue whose cause the GUI already
announces (KiwiVision's reach) passes `false` rather than speaking
twice. The argument is required so every caller writes the choice
down; an announcement posted beside a door, rather than through it,
is review's (`HyperBarePressCueTests`, `RefusalCueSeamTests`).

## A refusal pill wraps before it cuts

**A window's refusal pill wraps at word breaks up to
`SizeLimitPillPlate.maxLines` lines and truncates only past them;
its height is measured by the label's own cell, never a separate
text measure, and its hold grows by a second per extra line**
(owner, 2026-11-08: a Tile refusal on Calculator showed half its
words). A shelf pill keeps one line, because its band is one pill
deep. Setting the label back to one line, or measuring the height
apart from the cell that draws it, cuts the sentence again
(`SizeLimitPillWrapTests`).

## The sheen is one ramp, painted by the surface that owns the stroke

`border.sheen` (#1644) reaches the focused ring and the shelf's
highlight and border. **A surface paints it
from `BorderSheen`'s colours** — `SheenRimView` for a view, the
shared `BorderSheen.draw` for a context, a Settings picture
through `SheenPaint` — never a ramp of its own, and reads the
leaf as its only gate: the sheen is not glass, so it takes
neither `LiquidGlassGate` nor the platform floor. **While the ramp paints, the surface clears its flat
stroke or fill**, or a translucent colour stacks twice
(`BorderSheenSurfaceTests`). **The ramp's flat band stays the
configured colour**, which carries #578's contrast; only the ends
move (`BorderSheenFlatBandTests`).

## Every window stroke is the border's

**A stroke KiwiDesk draws around a window takes its width and
corner style from the focus border, and stores none of its
own** (#1742), save a line whose width a ruled design fixes —
the drag markers', which take the corner style alone through
`TilingSettings.windowStroke` (#2797); a new marker surface reads
the same. Do not re-add a per-stroke width or radius, in the
model, a verb or a look — the split drifted three times, each
fix a fan-out to keep the stores agreeing (#754, #1739), and the
store it drifts in is the defect. `WindowStrokeTests` ▸
`dragVisualStoresNoStroke` pins the stores and
`WindowStrokeTests` ▸ `dragPathsReadTheStroke` the two render
paths. The product
ruling is `docs/design-decisions.md` ▸ One width and one corner
style for every window stroke.

## A symbol name reaches AppKit through `SymbolImage` (#3284)

**An AppKit site — in either tree — building an image from a
symbol name it did not spell goes through `SymbolImage.named`**,
since the name may be a `ComposedSymbol` (for example
`StickyStyle.displaySymbolName`), which `NSImage(systemSymbolName:)` answers with nil. A
site taking only names it knows are plain symbols joins
`SymbolNameDoorTests`' `allowed` map with its reason. Where a
composed glyph sits and how its badge draws is
`ComposedSymbol.layout`'s, which the GUI's SwiftUI twin reads too;
the SwiftUI half of the rule is [gui.md](gui.md)'s.

## A state's colour paints its symbol, never the glass or a disc

**A template symbol's tint is read through `Glyph.symbolHex`,
never `Glyph.color`** (#2671, #2831): the pocket mark's colour is
drawn into its own image, opaque, so it takes no tint, while a
sticky or floating colour inks its symbol through
`StickyMarkPlate.paint`, which draws no disc. The mark's glass
stays untinted (`OverlayGlassTests` ▸ `stickyMarkTogglesGlass`), and
every Space Bar state badge keeps the count badge's own disc, its
symbol in the state colour or the disc's `contrastingGlyph` on
Automatic, in `applyStateBadge` (`PocketMarkColorTests`,
`SpaceBarStateBadgeInkTests`). Draw the on-window pocket in a mark
colour through the one `PocketMark.image(size:hex:)`, which
outlines the pocket in the colour itself, draws the slices with no
outline and inks only the stitch with `contrastingGlyph` (#2704).
The mark draws frosted glass on an `ActiveGlassPanel`, which wears
the key-window rim, and every window mark sits at the one inset
corner, the pocket's included (`StickyMarkCornerTests`); each Space
Bar state badge takes its own corner of the glyph
(`SpaceBarPocketBadgeCornerTests`).

## Exercising the fallback path

`KIWIDESK_NO_WS_TRACKING=<anything>` keeps `WindowServerWatch`'s
`isActive` false for the whole run: the subscription never
attaches and never watches, because a live one keeps feeding the
ring's frames, which heals
the very drift the fallback path exists to expose. The startup log
line names the lever, so a QA run cannot mistake it for a real
WindowServer failure. Device QA procedure is in
[tests.md](tests.md).
