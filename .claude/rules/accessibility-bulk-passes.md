---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileAll*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileOffMain*.swift"
  - "Sources/KiwiDeskCore/Events/OffMainReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+BootScan*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Apps*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/AXReadCoalescer*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSettle*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopEvents*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopBindings*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Desktops*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StructuredRules*.swift"
---

# Bulk passes over every app

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **A Desktop switch's bulk pass reads off the main actor as
  ONE batch (#2347).** Between two busy Desktops its synchronous
  list reads held the main actor 90–100 ms per switch (device,
  2026-10-18). `desktopChanged` opens the batch before the
  handler and requests the gated apps' lists after it, on each
  app's list lane; they apply in one switch fold once every read
  lands or `SwitchReconcile.bound` passes, a straggler alone
  after. The obligations, each the place an inline pass once
  ordered things for free:
  - **An app's readings apply in read order, stamped when the
    read RAN** — a read queued behind another runs after one
    asked later — and a reading older than one applied sweeps
    nothing (`SwitchReconcileTests` ▸ `appliesInReadOrder`,
    `SwitchReconcileTests` ▸ `queuedReadOrdersByWhenItRan`).
  - **A per-app read landing for an app the batch still awaits
    applies inside its fold**, newest reading first, so the
    batch's one pass places every arrival
    (`SwitchReconcileTests` ▸ `perAppReadIsHeldForTheFold`).
  - **Whatever reads the switch's result in the same turn waits
    for the fold**: the Desktop settle in one latest-wins slot a
    newer switch empties (#49, `SwitchReconcileTests` ▸
    `settleTakesOneSlot`), the `desktop_change` event through
    `afterSwitchReads`, and every bar refresh through the hold
    in `updateBars` — save a shelf stand-down for a fullscreen
    arrival, which passes `holdingForSwitch: false`
    (`SwitchReconcileBarsTests` ▸ `barsWaitForTheFold`); the
    settle's arrival sweep skips an app whose switch read is
    still owed (`SwitchReconcileTests` ▸
    `arrivalSweepSkipsAnOwedRead`), and a window the fold
    reveals claims no launch follow (#1599).
  - **A stop drops the batch** with every debt
    (`SwitchReconcileTests` ▸ `stopDropsTheBatch`).
  `SwitchReconcileSeamTests` pins the wirings no behaviour suite
  reaches. #2347 added no AX message to the switch path; it
  moved the reads off the main actor.

  **A bound Desktop's apply leaves its window-rule sweep to the
  switch's own batched sweep** (#2347): `EventLoop.desktopChanged`
  requests it right after the handler, the handler has that one
  caller, and the deferral is raised only around the binding apply
  (`DesktopSwitchRuleSweepSeamTests`; `DesktopBindingRuleSweepTests`
  holds the skip). A new path into `handleDesktopChange` owes the
  switch's sweep after it.
- **A config load's and a rule write's bulk pass reads each app off
  the main actor, and returns before any window is judged again**:
  `reconcileAll` asks `reconcileOffMain` per app, so an app that
  does not answer holds back its own windows alone
  (`RuleRereadTests` ▸ `slowAppWaitsAlone`). Until an app's read
  lands, its windows keep the verdict the old rules gave, so a reader
  after that call hears the old answer, never none
  (`AutoFloatLiveTests` ▸ `installRejudges`). New float rules reach the loop through
  `KiwiCore.installFloatRules` alone, which outdates every reading
  begun under the old ones: none is applied, and the app is read
  again, by the read parked behind it or a fresh one. Ask
  `OffMainReconcile.outdated(since:)` before you apply a reading at a
  new door (`RuleRereadTests` ▸ `arrivalIsJudgedByTheNewRules`,
  `arrivalWaitsForTheParkedRead`, `switchReadingIsReadAgain`). A
  callback can change the rules while a reading is applied, so judge
  no tracked window by it after that, and where the guess for its app
  changed, owe an adopted one a judgement through `oweAdoptions`, which
  leaves out a raised float (`RuleRereadTests` ▸
  `midApplyChangeJudgesTheRest`, `midApplyKeepsARaisedFloat`,
  `midApplyKeepsATile`, `midApplyNamesTheNewReason`).
- **A bulk pass asks the WindowServer before it asks AX
  (#1037).** Every bulk pass — `reconcileAll` (the config
  reload's and a rule install's) and the Desktop switch's batch
  (#2347) — takes the gate through the one `bulkTargets()`
  prologue, which reads one on-screen census and skips an
  observed app that tracks no window and shows none: it has
  nothing to remove and nothing to adopt, and if it is not
  servicing AX (App-Napped with its windows on other Desktops, a
  headless agent) the list read costs the whole messaging
  timeout. Device-traced 2026-08-26: eight such apps × ~1 s, in
  series, on EVERY switch — an empty target Desktop included —
  with the arrived window's ring, retile and raise queued behind
  them. The gate skips whole apps and never cuts a reconcile
  short, so the abort-before-sweep obligation in
  [accessibility-boot-scan.md](accessibility-boot-scan.md) is
  untouched. What the census cannot see at the notification is a
  window still compositing (the #1023 measurement), so the
  Desktop settle sweeps arrivals — `reconcileOnScreenArrivals`,
  the heal's gate WITHOUT its quieting ledger, because quieting a
  window whose app has not re-listed it yet is what left the
  #1023 window unmanaged. A bulk pass reads the gate through
  `EventLoop.reconcileAllTargets` rather than re-deriving it,
  and `ReconcileAllPrefilterTests` pins the gate's verdicts,
  `reconcileAll`'s reading of it, the sweep's three arms and
  the settle's call — not who calls `reconcileAll`, which the
  suite enters directly. A new bulk pass over every observed
  app takes the gate too, or argues on its own doc why it must
  read a silent app: `beginSweep` is the one that does, because
  its warm is the #662 promise and the boot prefilter it
  answers counts windows on EVERY Desktop. The follow's own
  700 ms reap (`departEagerly`) and this sweep both adopt the
  followed window ungated; each doc names the other.
