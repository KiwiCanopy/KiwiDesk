---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+Boot*.swift"
  - "Sources/KiwiDeskCore/Events/BootScan*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileAll*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Lifecycle*.swift"
---

# The boot scan

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **Keep the boot's process-global AX messaging timeout.**
  `EventLoop.beginScan()` bounds every AX message at ~1 s
  (`AXHelper.setGlobalMessagingTimeout`) before its first
  per-app call — without the bound, an unresponsive app costs
  the ~6 s system default per call, and the scan's serial
  main-thread calls turned one stopped helper into a ~60 s boot
  (#672). `StartupAXTimeoutTests` pins the wiring and the
  value. Red-prove the stall itself on-device (`kill -STOP` any
  GUI app, then boot), never with a real SIGSTOP in CI —
  tests.md's hang-guard rule.
- **Boot may not hold the main actor, and one app may not spend
  the whole budget (#801/#803).** The scan's AX calls are serial
  and blocking, so it runs as a queue drained a chunk at a time
  (`EventLoop+BootScan`) with the run loop handed back in
  between — that run loop is what serves the menu-bar item and
  the ⌃⌥K panel, and an accessory app the user can see must
  answer. Three obligations fall on a change here. **A new pass
  over every app takes the chunked path** rather than a bare loop:
  the startup sweep already did this to itself once, blocking
  5285 ms one second after boot and re-breaking the menu the scan
  had just freed. **A pass that budgets drains the deferral
  ledger in its own epilogue** — the sweep budgeted and did not,
  so an app it cut short sat there until `stop()` discarded it,
  abandoned to #675's heal, which is the outcome deferral exists
  to spare it. And **any abort added inside `reconcile` returns
  before `reconcileTabsAndSweep`** — that sweep derives destroys
  from the live list, so a mid-read exit with the sweep still
  running untracks every window the abort never reached.
  `BootScanChunkTests` pins the queue and its once-only epilogue;
  `BootAppBudgetTests` pins the per-app bound, the abort-before
  -sweep pair, and the scoping that matters most: the budget is
  raised for a queued STEP, never for the pass, because the run
  loop is live between chunks and an activation reconcile or a
  Desktop switch's batch apply landing inside a pass must never
  be cut short. The budget's value is argued on
  `EventLoop.bootAppBudget` against the Electron band in
  [accessibility.md](accessibility.md) ▸ Every AX call and
  `EventLoop.axMessagingTimeoutSeconds`; read
  it there rather than quoting a number here. What the user
  is told while this runs is `BootPhase`'s (#802), and the
  publications no test can drive are needled by
  `BootPhaseWiringTests`.
- **The startup scan may skip the AX warmup only for an app the
  WindowServer reports windowless, and only because a following
  reconcile warms whatever was skipped (#662).** Four links
  carry that promise, and all four are pinned now: the skip
  gate and the reconcile-warms retry by
  `StartupWarmupSkipTests`, the scheduled sweep's task actually
  opening its pass and reconciling by `StartupSweepTests`, the
  boot tail still *calling* `scheduleStartupSweep()` by
  `StartupSweepWiringTests` — which #836 added, having made a
  second skip rest on the same call — and the boot queue's own
  admission (`EventLoop.bootPassAdmits`, pinned by
  `BootScanEligibilityTests`): an app dropped at queue build is
  never warmed by the sweep either, so the admission must stay
  exactly "can never attach", which no warm is owed. **The scan's
  queue leaves an app the WindowServer reports windowless to the
  sweep, attach included**, so the first arrangement waits for no
  app it cannot place; keep that test beside the admission in
  `beginScan`, never in `bootPassAdmits`, which the sweep asks too,
  and queue every app where the census names nobody
  (`BootScanEligibilityTests` ▸ `windowlessAppWaitsForTheSweep`,
  `BootScanEligibilityTests` ▸ `emptyCensusQueuesEveryApp`).
  Re-timing is still yours to
  weigh: the needle sees the call, never the latency, so re-time
  it only alongside the ceiling `docs/accepted-limitations.md`
  accepts for the user-visible residue. **Re-timing includes
  making the sweep
  take longer**: it is chunked now (#801), so the last app in
  its queue is warmed at 1 s plus the sweep's own duration
  rather than at 1 s — and a sweep-budgeted app later still.
- **A sweep chunk lays out only where a retile was skipped during
  it.** A door that stands down for `defersEventRetiles` sets
  `deferredEventRetile` as it does, or what it skipped waits for the
  sweep's end (`SweepChunkPassTests`,
  `EventRetileDeferralCensusTests` ▸ `skippersOweThePass`).
