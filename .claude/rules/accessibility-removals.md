---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+RemovalDistrust*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ShadowWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Notifications*.swift"
  - "Sources/KiwiDeskCore/Events/SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Lifecycle*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyReach*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Desktops*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch*.swift"
---

# Distrusting a window's absence

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **A sweep removal distrusts one missing AX read while the
  WindowServer still shows the window (#1157).** Under fast
  focus churn a lazy-AX app transiently UNDER-reports its
  window list — the #913 defect's mirror image — and the sweep
  took that absence as a close: a never-closed window lost its
  slot, close-return raise and all, until the ~20 s adoption
  heal re-tracked it (log-proven, 2026-08-31); under a locked
  session a pause ahead of this gate refuses every non-hidden
  removal (the #2538 clause in
  [accessibility-heal.md](accessibility-heal.md)). So a non-hidden,
  non-minimized close candidate is checked against ONE
  on-screen census before its destroy is emitted, and a listed
  window is refused. The asymmetry is the rule: **the census
  may REFUSE a removal, never cause one** — a listed window is
  composited on the current Desktop, so it exists, while an
  unlisted one may merely be on another Desktop, which is
  exactly why #913 bars the census from the hide drop. Keep the
  hide drop AND `detach` census-free — each is a total answer
  about the app, not an inference from one missing read (the
  hide arm is pinned; `detach`'s routing is review's, since the
  gate lives in the sweep it never reaches). One
  continuous-absence episode
  (`removalDistrusted`) logs once and queues BOUNDED follow-up
  reconciles on the distrust's own one-shot — never the
  transient-retrack slot, whose part-spent deadline a refusal
  must not ride, and with `coalesceTabs: false` on the drain
  (#308's safe direction) — so a TRUE close still compositing
  at sweep time converges instead of polling. The re-queue
  bound is argued on `EventLoop.removalRecheckCap`, the delay
  on `KiwiCore.timings.transientRetrackDelay`. The gate also stands
  down inside the Desktop-switch grace, where the census is
  double-exposed (#1023) and would refuse every departed
  window. Residue, accepted — and recorded in
  `docs/accepted-limitations.md` in the same change set: the
  census is layer-0 only, so a raised-layer window keeps the
  pre-gate behavior; an under-reported window the census also
  omits is still lost to the heal; a FLAPPING list re-opens the
  episode per flap, so the log line recurs while the reconcile
  cost coalesces; and a census that kept listing a truly closed
  window would keep its tile silently past the first line — the
  census is trusted as ground truth. `RemovalDistrustTests`
  pins the refusal, the exempt arms, the switch-grace
  stand-down, the episode ledger, the one-census cost and the
  convergence. **The per-Desktop census (#1146) does not change
  this rule** — it is DOWNSTREAM of the removal: the destroy
  handler classifies `vanished` / `closed` on it and files the
  away ledger from it after the sweep decided, and no arm of the
  sweep, the heal or the carried gate reads it
  (`DesktopCensusSeamTests` ▸ `sweepStaysCensusBlind`, a textual
  scan of `Events/`). An arm that reaches the compositor
  through a closure — which that scan cannot see — may only ever
  REFUSE a removal, never cause one, and owes two guards: a seam
  whose default is closed, and a pin on its one wiring. The
  fullscreen arm (#1272, `FullscreenSpaceSeamTests`) and the
  reach-departure arm (#1215, `ReachAwaitsCarrySeamTests`) are
  the instances, and a third owes the same. A window
  the sweep removed and the census still hosts on an unshown
  Desktop is exactly the `vanished` that rule promised; one it
  hosts on a SHOWN Desktop was a close in teardown or the
  under-report the gate already refused.

  **The gate has three expected-absence arms — carried (#1145),
  reach-departure (#1215) and fullscreen (#1272) — which never
  read the switch grace; inside it only the census clause stands
  down, and a new arm joins `CarriedRemovalTests`' grace clause
  CLOSED**, so a vanish no arm expects is still removed there. A sticky window the
  Desktop reach carries is EXPECTED present after a switch —
  the bridge MOVE puts it on the arriving Desktop — but for the
  transition's beat it is on no reading at all: its AX element
  dies as it leaves the visible Space (TextEdit, device-traced
  2026-09-01) and the census has not composited it yet, so the
  pre-#1145 sweep read the carry as a close and the window came
  back as new, scope and pin gone. The obligations: the arm
  reads the carried set through the `EventLoop.carriedWindows`
  seam, never the sticky flag — the core's verdict includes the
  toggle, the pin and the bridge, so a flag read would distrust
  windows nothing is carrying. A census that shows the window
  refuses outright (#1157's own rule); a census that shows
  nothing refuses census-blind on the SAME episode ledger and
  the same cap (`removalDistrusted`, `removalRecheckCap`, whose
  doc argues the budget against the measured beat) — never a
  second ledger, or one cap stops arming the recheck the other
  still counts on. The arm opens only for a window the carry
  holds IN FLIGHT — moved within `KiwiCore.inFlightWindow`, the
  seam's own reading, the one `carriedRemovalArmIsOpen` the
  sweep and the destroy deferral share — and NEVER on the
  switch grace: a slow app's element dies ~2 s after the switch
  (Claude, device 2026-09-02 — gating on the 0.75 s grace read
  that as a close and the window came back unsticky), while a
  sticky window nothing moved is a close like any other, so ⌘W
  outside a carry never waits out the budget
  (`CarriedRemovalTests` ▸ `notInFlightIsAClose`,
  `armIgnoresTheSwitchGrace`). A switch WE dispatch promises the
  flight before the OS says a word (#1213): a native app's
  element dies ~250 ms BEFORE the switch notification on a
  bridge-driven switch (TextEdit, device 2026-09-02), so
  `switchDesktop` stamps every window the carry will move — the
  switched screen's, by #445's render screen, read off the verb's
  own topology and never re-read (profiles-desktops.md) — behind the
  accepted set, and only there (`StickyReachDispatchStampTests`,
  `StickyReachDispatchSeamTests`).
  The refusal keeps the STATE AND THE REGISTRATION — the dead
  element stays in `elements` — and the destroyed notification
  for a carried window defers to the sweep exactly as a tab
  carrier's does, because releasing the registration makes the
  window's return a `track`, which emits a create for an id state
  never lost and re-folds it as new.
  What makes keeping the corpse safe is the reconcile's
  re-element: a live id listed under an element not `CFEqual`
  to its registered one swaps the element in and observes it,
  with no event (`EventLoop+Reconcile`). Hide and minimize stay
  exempt — each is a total answer no carry explains.
  `CarriedRemovalTests` pins the sweep's clauses,
  `CarriedDestroyArmTests` the notification's.

  **The reach-departure arm (#1215) refuses a reach-enabled
  sticky window's vanish on a GESTURE switch, on the compositor's
  per-window host and never the on-screen census.** A gesture
  promises nothing — no dispatch of ours precedes it — and its
  destroys land 30–130 ms BEFORE the handler that would carry the
  window (owner's swipe, TextEdit and Claude, 2026-09-21, 2 of
  2), so the pre-#1215 fold removed the window from state, the
  carry found nothing to move and the window stayed behind. The
  on-screen census is a coin flip at that instant — measured
  dropping 70 ms BEFORE TextEdit's destroy and 12 ms AFTER
  Claude's — so the candidate that deferred to the census alone
  would have failed on the app it was measured on. The reading
  that holds is "the carry OWES this window a move": the enabled
  set (`stickyReachCarried`, the core's verdict — toggle, pin,
  bridge, fullscreen) AND the compositor hosting the window on
  the user Space the switch handler LAST FILED for its display
  (`lastDisplaySpaces`) while that display now shows another — a
  switch the handler has not run for. **"Unshown" alone is not
  the reading** (review, 2026-09-21): a move verb's hand-off and
  a Mission Control drag park a window on an unshown Desktop with
  no switch pending, and an arm that opened there would refuse
  the verb's own reap and let the next retile re-place the
  departed window on the origin — the race `departEagerly`'s doc
  records. A shown host is a close in teardown — it lingers there
  (#1272's finding) — and opens nothing; `gone`, an unreadable or
  unlisted host and a display the handler never filed never
  refuse. The obligations are the carried arm's exactly: one
  closed-by-default seam (`EventLoop.reachAwaitsCarry`, wired
  once in `KiwiCore+Bootstrap` to `KiwiCore.stickyReachAwaitsCarry`,
  pinned by `ReachAwaitsCarrySeamTests` because the false default
  keeps every gesture departure a close with every other suite
  green), refuse only, census-blind on the SAME episode ledger
  and cap, the destroy notification deferring through the one
  `expectedAbsence` reading, so the handler — 30–130 ms later —
  finds the window in state, MOVES it, stamps it in flight and
  only THEN files the switch (`fileDisplaySpaces`, at the
  handler's tail), after which the carried arm takes over and
  this one is closed. **The filing must follow the carry**, so a
  sweep run inside the handler finds the arm open: filed at the
  top, a bound Desktop's in-handler sweep found every arm closed
  and removed the window the carry was about to move (device,
  2026-09-21, Desktop 2 bound). The switch's own sweep is the
  off-main batch (#2347, [accessibility-bulk-passes.md](accessibility-bulk-passes.md)),
  requested after the filing and applied up to
  `SwitchReconcile.bound` later, so this arm is closed when it
  lands and the CARRIED arm must keep the window: keep
  `SwitchReconcile.stragglerLimit` under `KiwiCore.inFlightWindow`
  (`SwitchReconcileTests` ▸ `boundsAreOrdered`), and re-read a
  straggler past it rather than apply it — that branch has no
  test. No behavior test drives
  the switch's own sweep, so
  `ReachFilingOrderSeamTests` pins the order and the store's one
  writer beside the boot seed. Residue, recorded in
  `docs/accepted-limitations.md`: a reach-enabled sticky window
  closed in the beat before the handler files a switch is carried
  and stamped like a live one, so it takes its removal one recheck
  budget late; one the switch cannot carry (its screen on a
  fullscreen Space, a refused bridge move) is dropped at the sweep
  that follows the filing.
  `ReachDepartureRemovalTests` pins both halves — the sweep's
  clauses and the notification's deferral.

  **The fullscreen arm (#1272) refuses the beat a native
  fullscreen transition orders the window out for, on BOTH
  ends.** #670 rests on "moved off the Desktop without a
  destroy", and neither AppKit's transition (below) nor Zen
  (Firefox) keeps that: for a beat on ENTER and on EXIT alike the
  real window is absent from the app's AX list AND the on-screen
  census while the compositor keeps it — already on the
  fullscreen Space on ENTER, already back on the Desktop on EXIT
  (device log, 2026-09-05, four cycles). A targeted reconcile in
  that beat swept it, the census had nothing to refuse on, the
  switch grace had not opened because the switch notification
  lags the compositor (#1207's ordering), and the gone
  classifier — hosted on a SHOWN Space — could only say
  `closed`: the slot lost, the close-return raise moving the
  user to a neighbor, the window back as new. The obligations:
  the arm opens on the loop's OWN last reading for the EXIT
  (`detectedFullscreen`, true only for a window listed in
  fullscreen since) and on the compositor's word for the ENTER
  through the ONE `EventLoop.fullscreenSpaceHosts` seam, wired
  in `KiwiCore+Bootstrap` to `windowIsOnFullscreenSpace` — the
  gone classifier's own door (`desktopMemory.readWindowSpace`,
  #1146) judged by `NativeSpaces.isUserSpace`, a Space the
  topology does not list reading as a user one
  (`FullscreenSpaceSeamTests` pins the wiring, since the false
  default keeps every ENTER a close with every other suite
  green). **"Still hosted" alone is never the signal**: the
  same `gone: … still hosted on shown space — closed` line
  fires for ordinary closes across Finder, TextEdit, VS Code and
  qemu in that log, because a closed window lingers on its
  Desktop's Space — for a window still hosted, only the FULLSCREEN
  half of the reading tells the transition from a close, and a
  compositor read may
  still only refuse (#1157). The refusal is the carried arm's
  exactly — outright while the census shows the window,
  census-blind on the SAME ledger and cap otherwise, the destroy
  notification deferring to the sweep on the one
  `expectedAbsence` reading, state and registration kept — and
  the re-listed window's exit is a `.windowFullscreenChanged`,
  never a create, so #670's exit path re-places the kept slot.
  Hide and minimize stay exempt. **AppKit's transition hosts the
  window on NO Space for a beat at both ends (#2935):** unlisted,
  then hosted nowhere within 0–25 ms, for 350–670 ms, before its
  next Space hosts it. A close reads hosted when its removal is
  judged: nowhere comes 260–270 ms after it is unlisted, 34 ms with
  no animation, and an `orderOut` stays hosted (device, Finder,
  TextEdit and a test app, separate Spaces off, 2026-11-06). So
  hosted nowhere opens the arm through the one
  `EventLoop.compositorHostsNowhere` seam (`FullscreenSpaceSeamTests`),
  believed for `EventLoop.hostedNowhereBeat` from the episode's
  opening, whose first recheck therefore ends a close, and never for
  a window adopted with no title-bar button. AppKit lists a
  button-less placeholder for the same beat, and the arm is also
  read at adoption, for this one verdict: a shell beside an unlisted
  sibling the arm holds open is that sibling's shadow, since a tile
  draws a phantom slot and its leaving misranks the stayer through
  `rememberDepartedSlot`, which cost the slot the arm kept
  (`ShadowWindowTests` ▸ `shellInATransitionIsNoTile`). A reading
  of `.gone` elsewhere is no close during that beat either: the
  away prune still takes it for one (#2949 owes the second read).
  Residue, recorded in `docs/accepted-limitations.md`: a window
  closed WHILE fullscreen takes its removal one recheck budget late,
  and a close first judged after it reads nowhere one recheck late.
  A sweep inside the 0–25 ms before nowhere with no census to refuse
  it still removes the window, and a shell adopted in that gap
  tiles. `FullscreenRemovalTests` pins the
  sweep's clauses, `FullscreenBeatRemovalTests` the nowhere beat's,
  `FullscreenDestroyArmTests` the notification's.
