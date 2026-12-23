---
paths:
  - "Sources/KiwiDeskCore/AX/AXApplicationObserver*.swift"
  - "Sources/KiwiDeskCore/AX/ObserverRegistrationLedger*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Heal*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowServerWakeUp*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+LockedRemoval*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Notifications*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Lifecycle*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayWindows*.swift"
  - "Sources/KiwiDeskCore/Power/SleepWakeManager*.swift"
---

# The adoption heal, the locked session and the WindowServer wake

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **Never assume an installed observer delivers (#675).**
  `AXObserverAddNotification` can refuse a fresh-launch app whose
  AX tree is not ready, and the refusal used to be discarded —
  the observer then sat installed and deaf (no `windowCreated`,
  no `focusedWindowChanged`) while its non-nil `observers[pid]`
  entry blocked any re-attach, which is how a Spotlight-launched
  app's windows were never adopted. `AXApplicationObserver`
  records the failed adds; every reconcile touchpoint and the
  adoption-heal sweep call `repairRegistration()`, and the sweep
  (`EventLoop.healSweep`) is the pass *guaranteed* to come —
  census-gated so a healthy tick costs one WindowServer snapshot
  and no AX. The scheduled sweep reads that snapshot off the main
  actor: it waits for WindowServer to take this process's pending
  window updates, ~340 ms when a tick met a Space switch (#1956,
  `AdoptionHealScheduleTests` ▸ `healReadsCensusOffMain`).
  `AdoptionHealTests` pins the gate and both repair
  funnels; `AdoptionHealScheduleTests` pins the scheduled tasks.
  Nothing machine-checks that the boot tail (`finishBoot`, in
  `KiwiCore+Boot`) still calls `scheduleAdoptionHeal()`, so do
  not drop or re-time that call without adding the pin and
  re-deriving the `docs/accepted-limitations.md` heal-latency
  row. The sibling link, the startup sweep's
  ([accessibility-boot-scan.md](accessibility-boot-scan.md)), is no
  longer in that state —
  `StartupSweepWiringTests` needles it — and pinning this one
  takes the same shape: a needle anchored to `finishBoot`'s own
  closing brace, since the tail is not test-drivable but a call
  MOVED out of it heals nothing.
- **An AX verdict read while the session rested is no evidence
  (#1285).** A locked session lists an app's windows but every
  element answers as the application, so a boot under the lock
  tracks nothing and the heal quiets every census id. A ledger
  that latches an AX failure is forgotten on every return leg
  through the one `EventLoop.sessionDidReturn`, which
  `SleepWakeManager.onReturn` calls ahead of the wake-restore
  gate (`HealReopenOnReturnTests`); a new such ledger joins that
  function. The heal's next tick then asks again, so a desk
  booted under a lock fills within one heal interval of the
  unlock. **No reading under the lock is a close (#2538):** a
  display waking behind it dropped every window from the census
  for a moment (field log, 2026-10-28), so the sweep and the
  eager destroy arm — which then reads off main, no order being
  owed for a refused removal — refuse every non-hidden removal
  while `lockedRemovals.isLocked` reads locked, and the apps refused are reconciled through
  `reconcileLockRefused` on the return leg and on every heal
  tick, since the unlock can announce itself before the flag
  clears (`LockedRemovalTests`; the wiring,
  `LockedRemovalSeamTests`). A new removal path joins the
  pause, or argues on its doc why a locked reading may close —
  review's, since nothing scans for one.
- **A WindowServer window create or destroy only WAKES the AX
  path (#1877); it never tracks, files or removes a window.**
  KiwiVision's look for the sharing picker hears both too, and
  touches no window either ([borders-vision.md](borders-vision.md), #3968). A
  destroy also notes the departure an in-flight reading must not
  adopt from, which changes only where `track` reads from. A
  create runs one wake sweep after a 300 ms grace, once per grace
  however many creates arrive (`WindowServerHealPullTests`); a
  create of KiwiDesk's own window wakes nothing — review's, as
  no fixture builds the real window `EventLoop.ownWindow` reads —
  and the sweep never re-reads KiwiDesk's own process, whose new panels
  would open the gate on every wake (`WindowServerWakeUpTests` ▸
  `wakeSweepSkipsOwnProcess`): the heal's census and gate,
  read off the main actor, and every re-read through
  `reconcileOffMain`. It reads the quiet ledger and NEVER writes
  it — a window not listed yet 300 ms after its create would be
  hushed for every later tick, the #1023 shape
  `reconcileOnScreenArrivals` refuses for the same reason — and
  it leaves the heal's own cadence alone. A destroy re-reads only
  the app still tracking that window (`WindowServerWakeUpTests`).
  Neither path reads WindowServer inside the drain: the notify
  callback runs inside the event-port drain the border pump's
  flush waits on. **One ruled exception: a destroy of an AWAY id
  may prune that away-ledger entry (#2660)** — never a tracked
  window — only on the per-window `readWindowSpace` answering
  `.gone`, read on the main actor after the wake grace through the
  one `.awayDestroyCheck` slot (`AwayDestroyPruneTests`), which
  KiwiHub's ⌘W may feed too (#3951, `JumpActAwayTests`). The
  symbol and payload facts are
  [os-private-apis-windowserver.md](os-private-apis-windowserver.md)'s. Residue: a window
  created hidden and ordered in later (Electron's `show: false`)
  is not on the census when the sweep runs, so it waits for the
  heal's next tick, as before.
