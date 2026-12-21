---
paths:
  - "Sources/KiwiDeskCore/AX/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+BootUnknownWindows.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+BootScan.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ProcessIdentity.swift"
  - "Sources/KiwiDeskCore/Events/ProcessIdentity+Table.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ShadowWindows.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tracking.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileAll.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileOffMain.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+SwitchReconcile.swift"
  - "Sources/KiwiDeskCore/Events/SwitchReconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+RemovalDistrust.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Heal.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FloatVerdict.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+PanelButton.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowServerWakeUp.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
---

# Accessibility (AX) bridge

Canonical for this subsystem (AGENTS.md §5 indexes it). When
editing AX code:

- AX calls are slow and can block. Never call them inside tight
  loops or layout math — snapshot state first, then compute.
- **The activation, focus, close and hide arms, and the
  #1157/#675 one-shots, read OFF the main actor (#1930,
  #1888, #2027).** `appActivated`,
  `handleFocusedWindowChanged`, the destroy/minimize arm,
  `appHideChanged`, `scheduleRemovalRecheck` and
  `scheduleTransientRetrack` reconcile through
  `reconcileOffMain` — an unhide that adopts a window of the
  active app then re-asks the activation's focus through
  `requestActivationFocus`, since the activation's own report
  can settle on the hide drop first, and lands it as the focus
  command (`onUnhideFocus`), since the unhide's retile just
  placed the window and a report would read as its #1161
  bounce (`ReconcileOffMainRecheckTests` ▸
  `unhideFocusesTheActiveApp`, `PlacementIntentTests` ▸
  `unhideFocusIsHonored`) —
  and the activation reads its focused window through
  `requestFocusedWindowID`; a new
  event-driven caller takes the same doors or joins
  `SyncReconcileCensusTests`' `allowed` map with its reason. The
  cost of these reads is the APP's: System Settings answered its
  window list in 100–157 ms idle and up to 745 ms under a
  saturated GPU, and its focused window in up to 120 ms (device,
  2026-10-03), on every Space switch that touched it; one
  Finder close cost up to 930 ms in the destroy arm's
  reconcile (2026-10-06). A close the arm DEFERS (a tab
  carrier, an expected absence) stays synchronous: its removal
  is the reconcile's and must land before the successor's
  focus report, or the close-return raise stands down (#936,
  `ReconcileOffMainTests`). An unnamed close's window was
  already swept, so it reads off main like a reported one.
  Three
  obligations come with an off-main read:
  - **The flight stays out of the sweep.** The list is up to one
    read old when it applies, so `PrefetchedWindows` keeps a
    window tracked during the read live and refuses to re-adopt
    one gone during it; one list read is outstanding per app,
    and what waits on it is owed by that read's one reconcile.
    A path that ends or minimizes a window notes it in
    `FlightDepartures`, and a reconcile adopts from a reading
    only through `adoptableArrivals`, so a window that departed
    during the read is read live rather than adopted from it
    (`ArrivalAdoptionTests` ▸ `closedDuringTheReadIsNotAdopted`,
    `serverDestroyedDuringTheReadIsNotAdopted`).
  - **A late report is judged at delivery**, by the gates
    [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s delivery
    clause owns; an untracked window waits for a reconcile begun
    after its event — the one parked behind a read in flight,
    else that read, else a fresh one.
  - **The app the user left lands after the new app's report**
    whenever its read is slower; what that means for the
    close-return raise is
    [state-and-layout-raise-order.md](state-and-layout-raise-order.md)'s
    (#1930).

  **A Desktop switch's bulk pass reads off the main actor as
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

  **What the apply needs of each window is read WITH the list
  (#1933)** — what `ListedWindow` and `TrackedReading` carry —
  through `ListedWindowReader`, built on the loop's own seams;
  before this, System Settings' `AXFullScreen` alone cost up to
  123 ms on the main actor (2026-10-03). A value the apply comes
  to need joins the reader rather than being read beside it, and
  a seam the reader captures reads no `EventLoop` state — it runs
  off the main actor; one that needs loop state is resolved at
  request time, as the tracked set is. A window untracked when
  the read began is read for its adoption too (`ArrivalReading`),
  and `track` takes that reading in place of its own AX reads, so
  a Desktop switch's arrivals cost the main actor no AX call per
  window (`ArrivalAdoptionTests`); the hidden refusal, the
  observer registration and every verdict stay on the main
  actor. A window the read did not cover is read the way the
  synchronous reconcile reads it.
  `ReconcileOffMainTests`, `ReconcileOffMainDebtTests`,
  `ReconcileOffMainRecheckTests` and `ReconcileSnapshotTests`
  hold the behaviour. **A list read, off the main actor or on it,
  takes each listed window's layer through
  `FloatDetection.layerReader`, never a public window-list read** —
  the instance of os-private-apis.md's WindowServer-read rule
  (#2531, `ListLayerReadSeamTests`). **`track` prefers the
  window's level, `EventLoop.readLevel`, over the public
  snapshot's layer, and takes no verdict on a raised window that
  snapshot does not list yet** — AX lists a window being ordered
  in first, and its nil layer, read as 0, tiled a raised launcher
  (#3443); the retrack judges it with its alpha and bounds read,
  and adoption returns the id's retry, since the launcher is one
  reused window (`ArrivalAdoptionTests` ▸ `raisedArrivalWaits`,
  `adoptionReturnsTheRetry`, `ListLayerReadSeamTests` ▸
  `trackPrefersTheLevel`). A fixture pins `readLevel` and the
  list read's `readLayers` to one answer: both read the same
  level in production, and a split reads as a changed layer.
- **Float detection reads one plain input, `WindowFacts`, and
  every live producer builds it through `WindowFacts.read`
  (#1883)** — `track`, the float recheck and the list read, held
  by `WindowFactsSeamTests`. A fact detection comes to need joins
  that value rather than being read beside it, because the
  recorded real-app dumps `AXDumpCorpusTests` replays can carry
  only what the value carries. A dump lacking a fact a rule reads
  leaves that rule's column "not decidable", never guessed, and
  the expected table is KiwiDesk's own: AeroSpace's recorded
  verdicts are never read (`AXDumpCorpusTests` ▸
  `readsNoVerdict`). A row starts `.frozen` — today's verdict,
  unjudged — and changing one is a ruling on that app, made in
  its own change, that marks the row `.ruled` with its issue;
  never an edit to make the suite pass. A dump KiwiDesk records
  itself goes under `AXDumpsKiwiDesk/`, never `AXDumps/`, which a
  refresh replaces whole (`AXDumpCorpusTests` ▸
  `oneRowPerDump` reads both).
- **Every reader of the ignore predicate states the title-bar
  button the #2072 escape decides on** — an accessory app's
  raised window with a button is admitted, not ignored, and so
  is Ghostty's among the layer-scoped bundles (#2067,
  `GhosttyButtonEscapeTests`) — and Ghostty's window at the
  modal-panel level with or without one, since its quick
  terminal never takes that level (#2200). An accessory app's
  buttoned `AXSystemDialog` takes no escape, since the process drawing a
  launcher is not stable across releases (#2239). A buttonless
  one on a raised layer is ignored for a regular app too,
  Ghostty's aside, since an app's policy flips while its
  Settings are open (#4082); widen a regular app's ignore past a
  raised, buttonless `AXSystemDialog` only with a ruling on the
  issue (`SystemDialogEscapeTests`). The condition is the one
  `FloatDetection.needsTitlebarButton`, handed the one
  `isRaisedSystemDialog` reading of the window's subrole, which
  every reader asks (`TitlebarButtonWiringTests` the census);
  `FloatDetection.shouldIgnore` and `isBuiltInIgnoredPanel` take
  both with no default, so a new caller decides them, and the
  untracked-focus classifier reads it from the report's element.
  A reader of the visible-panel distrust asks the one
  `EventLoop.showsIgnoredPanel`, which leaves out the gate's
  admitted ids and hands the scan an untracked window's button
  and subrole readers, never `FloatDetection.hasVisibleIgnoredPanel` beside it
  (#2344, `VisiblePanelWiringTests` the door,
  `VisiblePanelButtonTests` the verdict; `CommandBarIgnoreTests`,
  `AXDumpCorpusTests`). The escape
  stops at the screen-saver level (#2069), whose arm takes no
  button, arms the ignored-panel distrust for any app, and
  refuses ADOPTION only: a tracked window rising to it is judged
  through the one `FloatDetection.judgedLayer`, since its sweep
  removal would read as a close (`ScreenSaverLayerWiringTests`).
  A fixed size (#2070) is judged at adoption: a recheck never
  floats a tiled window on a disabled zoom button alone, since a
  sheet can grey it for a moment. The latch is keyed on the
  reason, so every fact folded into `.fixedSize` — Cancel in
  place of close (#2653) among them — is judged at adoption
  only; a fact that must float a tiled window on a recheck takes
  a reason of its own. Judge a raised layer at
  adoption too (#2572): a recheck may keep a raised-layer float
  floating, but must never float a tiled window — or one whose
  verdict a changed guess forgot — on `.raisedLayer`, and
  structure keeps outranking a Float rule, whose label would
  take a raised window's overlay status (#300,
  `RaisedLayerLatchTests`).
- **A window let go because it became ignored owes a second
  reading and a way back on screen** (#4082). Queue the removal
  recheck on a tracked window's first ignored reading, since
  nothing else may read the app again (`RaisedDialogReleaseTests`),
  and where the ignore gate or `detach(as: .unmanaged)` releases
  a window, call `EventLoop.onWindowLetGo` before dropping the
  element, so a parked one can still be written
  (`LetGoWindowTests`). A new release path for a window that
  stays open and unmanaged calls it too; a shadow's hand-back
  does not, a contentless shell being nothing to bring back.
- **A float or titled Space rule is read only through
  `AppTitleRule.parse` and spelled only through
  `AppTitleRule.rule(app:title:)` (#2345, #3341).**
  The engine, the profile reach and the Settings lists all
  read the same `app` / `app:title` grammar, and every split or
  colon test written beside that reading has disagreed with it on
  some input — a mixed-case app, a bare trailing colon. So a
  reader asks `app(of:)`, `title(of:)` or `parse`, a key folds
  through `appKey`, and a writer spells through `rule(app:title:)`;
  `FloatRuleGrammarSeamTests` counts every colon split, colon test
  and `\(…):\(…)` spelling in both trees against its register,
  and `FloatRuleGrammarTests` holds the grammar itself.
- **A user rule names an app by `AppRef.listKey`, never by its
  bundle id (#3211).** A float, Tile, ignore or Space rule matches
  the key — the bundle id, or the lowercased process name where the
  app has none — so a matcher takes the key or the `AppRef`, never
  a bare bundle id, and a process with no key matches nothing, a
  guard that lives in `listKey` alone. Only the built-in lists
  (`isBuiltInIgnoredApp`, `ignoresRaisedWindows`) stay keyed by
  bundle id (`AppRuleProcessNameTests`).
- **Every AX message to another app runs inside
  `WorkMeter.shared.ax { … }`** (#1508) — the attribute reads
  and writes, the actions and the multi-attribute read, wherever
  in Core they are spelled. The per-switch AX count is what a
  performance change is measured by (the `measure-work` skill),
  and an unmetered call makes that count lie in the change that
  adds it. `WorkMeterAXSeamTests` reds a bare call. **A change
  that adds AX messages on the Space-switch path states how many
  per switch, and why, in its PR and at the read's docstring**
  (owner, 2026-10-17): a release comparison that finds the count
  grown then reads a decision, not a bug to chase — 3.0.0's +14 on
  bsp ↔ scrolling was left unattributed for want of that line.
- Electron/WebKit apps answer AX queries lazily (100–300 ms).
  `AXEnhancedUserInterface` is set to `true` on managed apps to
  keep their AX tree warm; do not remove it without a replacement.
- `AXObserver` callbacks arrive on the run loop of the thread that
  registered them; keep observer registration on the main thread.
- **Register the OWN process's observer in the event-tracking
  mode as well as the default one, and never widen it to
  `.commonModes` (#953).** Those callbacks arrive on OUR run
  loop whichever app they are about, so a source registered in
  `.defaultMode` alone is deaf while that run loop runs a
  tracking loop. For a third-party app that costs nothing — its
  gestures run a tracking loop in ITS process while ours is
  idle. Our own window's live resize or move runs one in THIS
  process, for exactly the seconds the gesture exists, so the
  tiled Settings window resized with no `windowResized` ever
  reaching the drag pipeline and its neighbours never moved.
  That AppKit runs a live frame resize in
  `NSEventTrackingRunLoopMode` is a macOS observation no guard
  can hold — seen working on macOS 26.6.2, 2026-08-24, on the
  narrowed two-mode shape. It is what stands between this and a
  silent return to #953: a source added to the common modes
  would join any mode AppKit tracks in later, and the named
  pair would not, with only the symptom to say so. Re-verify a
  drag on device when this registration changes.
  Two obligations, one guard each:
  - The widening stays the own process's alone
    (`OwnWindowGestureDeliveryTests`) — every other observer
    keeps the default mode, or a third-party AX storm re-enters
    our own menu and slider tracking loops.
  - **The add and the remove iterate one stored list, and no
    registration site names a mode of its own**
    (`ObserverRunLoopModeSeamTests`). Getting the CHOICE right
    guards nothing on its own: hardcoding the default mode back
    at the `CFRunLoopAddSource` call restores the whole defect
    with the chooser still correct (guard-prover, 2026-08-24),
    and an add and a remove covering different modes leave the
    source installed past `invalidate()`, which nothing
    observes.

  Name the two modes rather than taking `.commonModes`: the
  common set additionally carries `NSModalPanelRunLoopMode`,
  which delivers own-pid callbacks — the create fold included —
  inside every `runModal()` session, with the action that
  opened the panel still suspended on the stack. Reading
  `isOwnProcess` here is not the per-window widening
  [input-and-animation-pointer.md](input-and-animation-pointer.md) bans: a run
  loop mode is a property of this process's main run loop,
  which every own window shares, and what each of them then
  does with a delivered notification is still decided per
  window, by the mark. The press half of the same defect is
  that file's.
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
  `EventLoop.bootAppBudget` against the band in this file's
  second bullet and `EventLoop.axMessagingTimeoutSeconds`; read
  it there rather than quoting a number here. What the user
  is told while this runs is `BootPhase`'s (#802), and the
  publications no test can drive are needled by
  `BootPhaseWiringTests`.
- **Boot replays the previous session before its first pass
  draws (#930).** The scan files what it finds in AX order into
  the active Space, remembering nothing, so a retile ahead of the
  replay tiles every hidden Space's windows on screen and parks
  them again — and the strand net re-centres a parked float
  before its capture is seeded. So nothing in `finishBoot` ahead
  of `arrangeBootDesk` issues a pass, and a new boot-time restore
  source joins `CrashRecovery.takeBootSnapshot` rather than
  replaying after it, as the crash autosave once did from
  `crash.start()`. The one ruled second door is the cross-session
  candidate (#1385): `arrangeBootDesk` takes
  `takeCrossSessionCandidate` — produced by that same
  `takeBootSnapshot` — only where the session is nil, and its
  late phases, the arrival claim and the title pass, run after
  boot by design, since macOS reopens windows for a minute
  (`CrossSessionRestoreTests`). `BootArrangeWiringTests` needles the tail;
  `BootArrangesAfterRestoreTests` and
  `InPlaceRestartNoMotionTests` drive `arrangeBootDesk` over a
  scanned desk and read every frame it issues through
  `FrameApplier.issued`. File a window that is up before the
  scan and outside `StateSnapshot.filedWindows` — "What's new"
  after an update (#3840), or any app's window opened while
  KiwiDesk was not running (#3852) — in the restored active Space
  ahead of `activateSpaceOfFocusedWindow`, which follows that
  filing (`fileUnknownWindowsInFront`). A window `filedWindows`
  names is known and keeps the replay's Space, and so does one
  an app rule filed, a sticky or full-screen one, and one whose
  app `CrossSessionMatch.mayStillPair` (`BootOwnWindowSpaceTests`,
  `BootUnknownWindowTests`). A new snapshot list that files
  a window joins `filedWindows`.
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
  row. The sibling link below is no longer in that state —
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
  [os-private-apis.md](os-private-apis.md)'s. Residue: a window
  created hidden and ordered in later (Electron's `show: false`)
  is not on the census when the sweep runs, so it waits for the
  heal's next tick, as before.
- **Every pass that attaches apps reads `liveApps`, and a pid
  ≤ 0 never attaches (#1785).** The raw running-app list has no
  entry that could adopt a LaunchServices child — listed with
  pid -1, the measurement is
  [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s — and an
  observer keyed on -1 names every such process at once.
  `liveApps` adds each window owner the list lacks, resolved by
  the WindowServer's pid through `ProcessIdentity.appAt`, and
  prunes its register of a pid that stopped running;
  `syncObservation` and `attach` refuse an unnamed pid; and a
  terminate announced without a pid retires the observed
  processes that are gone — gone by the process table
  (`ProcessIdentity.runs`, a `sysctl` read where a zombie is gone
  too; `proc_pidinfo` answered ESRCH for one and `kill(pid, 0)`
  still 0 on macOS 27.0, 2026-09-30), never by a record
  LaunchServices may have lost (`ProcessIdentityTests`,
  `ProcessPolicyReadingTests` ▸ `unnamedExitReadsTheProcessTable`,
  `ProcessIdentitySeamTests` ▸ `rawListHasItsReaders`). The one
  pass reading the raw list is `reconcileAll` before `start()`,
  where nothing attaches (#672); its branch says so.
- **A missing LaunchServices record is not a prohibited process
  (#1785).** `NSRunningApplication(processIdentifier:)` answered
  nil for a RUNNING process for tens of milliseconds as its app
  activated (device, 2026-09-30, the listed process too), and
  `?? .prohibited` at an ownership gate detached it with every
  window it held. So a process's activation policy has ONE
  reading, `EventLoop.policy(of:)`: for an observed process the
  policy last FILED, else LaunchServices' answer; and one door
  files it, `notePolicy`, which keeps the policy last read
  while `ProcessIdentity.runs` says the process is alive and
  files `.prohibited` once it is gone. An observed process's
  policy is read through `policy(of:)` on every notification
  path, never from LaunchServices, which is a synchronous XPC
  round trip that an app activation re-arms even on a retained
  `NSRunningApplication`: 1.2 s of main thread in 30 s of Space
  switching (#1936, device 2026-10-03). A fresh read is filed
  only where one is already in hand or is worth its one read —
  the off-main window-list read, a pass that walked the list,
  and a created or returning window through `refreshPolicy`,
  since an app flips its policy without activating — and a new
  filer joins `ProcessIdentitySeamTests`' census with its
  reason. For the round-trip reason the heal sweep walks the
  running-app list only for an unwatched app its gate lets in
  (`ProcessPolicyReadingTests` ▸
  `healWalksTheListOnlyForAnUnwatchedApp`). The reading's hidden
  state is one read old, so only the live `appIsHidden` may
  drop an app's windows (`ReconcileSnapshotTests` ▸
  `unhideDuringTheReadKeepsWindows`). The reconcile and
  notification ownership gates, the boot sweep's step and the
  float and overlay verdicts take `policy(of:)`, and a new
  reader of a policy takes it too (`ProcessPolicyReadingTests` ▸
  `lostRecordKeepsARunningProcess`, `lostRecordDetachesAGoneProcess`,
  `keptPolicyFollowsTheLastRead`,
  `observedProcessAsksNothing`, `freshReadsAreFiled`;
  `ReconcileSnapshotTests` ▸
  `readingCarriesPolicyAndHidden`; `ProcessIdentitySeamTests` ▸
  `policyHasOneReading`).
- **A shadow window never becomes a tile (#1785).** A window
  with no title-bar button and no AX child beside a buttoned
  window of its own process (Orion's "Orion Preview") is refused
  at `track`, whatever its subrole reads — its own title element
  counting as no child, since NoMachine's twin lists nothing else
  (#2346, `ShadowRuleTests` ▸ `titleChildIsNoContent`,
  `WindowFactsSeamTests` ▸ `traitsTakeTheFold`). Six
  obligations. **Ask the verdict of every window `track`
  offers, in ONE batched round trip** (`AXHelper.windowTraits`,
  the four buttons, the children, the title element and the
  frame in one call): the twin read `AXUnknown`
  as often as `AXStandardWindow` (device, 2026-09-30), and a
  subrole gate let it in as a float; only a shell reads its
  siblings, since `track` runs inside the boot scan's budget,
  and a sibling's children are read, never consulted. **A lone
  shell waits `ShadowWindows.hostWait` for a host only while its
  process shows no tracked window** — a fresh Orion listed the
  twin over a second before the real window (device,
  2026-09-30) — and tiles at once beside a tracked window of its
  app, so a decoration-less app's next window pays nothing, save
  beside a sibling in a fullscreen transition (#2935, the
  fullscreen arm below), where it is asked again next pass; the
  launch-time wait is `docs/accepted-limitations.md`'s row.
  **A tracked window that reads as a shell beside a buttoned
  sibling is handed back at the reconcile that lists it**
  (`retireShadows`, one round trip per tracked listed window,
  none for a pass listing one window, and a queued boot step
  whose budget runs out between its reads deferred and completed
  after the pass, #803's shape), as a HIDE and never a close: no
  close-return raise and no closed-return mark for a window
  nobody closed. **A read that fails takes no verdict back**: a
  known shadow stays one, and only readings with no verdict
  between them count toward the wait — a twin whose element died
  mid-read was tracked for a third of a second that way (device,
  2026-09-30). **A record dies with its host**, pruned at that
  same door, so a window judged a shadow beside a sibling that
  then closed is asked again. `ShadowWindows.judged` outlives that
  prune on purpose, for a twin whose host is on another Desktop:
  end it with every verdict that makes the window one, or a
  Desktop move takes it along uncounted (#3943,
  `DesktopAppMoveTests`). **A shadow is never a tab**: the
  re-key's `appeared` skips what the rule holds, or a carrier
  vanishing at the twin's frame is re-keyed onto it
  (`ShadowRuleTests`, `ShadowWindowTests`,
  `ShadowWindowReconcileTests`, `ShadowWindowFocusTests`,
  `ProcessIdentitySeamTests` ▸ `trackAsksTheVerdict`,
  `reconcileReasksAfterTheSweep`, `tabRekeySkipsShadows`). What a
  focus report naming a shadow does is
  [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s.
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
  short, so the abort-before-sweep obligation above is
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
- **A hidden app contributes NO live windows, and the read is
  `appIsHidden` rather than anything in the AX list (#913).**
  ⌘H — and an app hiding itself as its last window closes,
  which is Discord's red X — leaves every window in `kAXWindows`,
  un-minimized, at its last frame, and sends no AX notification
  at all (probed on device 2026-08-21, macOS 26.6.2), so a
  reconcile that only reads the window list keeps tiling windows
  nobody can see. Four obligations.

  **The drop reaches the sweep with an empty `live`** — the one
  path in `reconcile` that does so without reading the window
  list, which does not weaken the abort-before-sweep rule
  above, because an abort holds a PARTIAL list while "hidden"
  is a total answer about the app. **Adoption refuses a hidden
  app at `track`**, the one door every caller comes through —
  attach's scan, reconcile's sweep, and the created and
  deminiaturized arms — because a rule enforced at three of
  four doors is not a rule; a new adoption site takes that door
  rather than restating the refusal beside itself. **A hidden
  app is still WARMED** though never adopted: #662's promise is
  that a following reconcile warms what attach skipped, and
  both hidden paths return before that warm, so an app hidden
  across boot would meet its first unhide with a cold AX tree —
  which for an Electron app is an empty window list. And **the
  drop reports `.windowHidden`, never a destroy**: the window
  was not closed, so the public `window_destroyed` reason must
  not say it was, and the close-return raise must stand down
  rather than race the frontmost app macOS itself picks
  (`HiddenAppRaiseTests` holds the event classification; since
  #935 the hide is one arm of
  `EventLoop.closeReturnRaiseStandsDown`,
  whose raise site `CloseReturnStandDownWiringTests` pins — a needle,
  because no decision line names which site asked the predicate).

  Do not re-base the drop on the WindowServer's on-screen
  census: it omits a window on another Desktop exactly as
  readily, so it would untrack every window parked on a Desktop
  the user is not standing on (`docs/design-decisions.md`
  ▸ *A hidden app holds no tiles* argues the choice). Note too
  that the backstops differ by direction — `healSweep`'s gate
  opens on that same on-screen census, so it can only ever
  catch a missed UNHIDE, while a missed hide is caught by
  `appActivated`'s reconcile of the app just left.

  **A hidden app's windows are not counted alike everywhere,
  and that is deliberate.** `KiwiCore.readAppWindowCensus`
  (`Commands/KiwiCore+LaunchRestore.swift`) counts them as UP,
  and its docstring argues why at length for #673: it answers
  "what will `activate()` bring back", where a hidden app's
  windows are exactly what is about to reappear, while this
  bullet answers "what occupies a tile", where they are not.
  Do not route Open-or-Focus through `appIsHidden` to make the
  two agree — that re-breaks #673.

  `HiddenAppWindowTests` pins the drop, its `.windowHidden`
  reporting, the warm-while-hidden, the hide/unhide arm and its
  observer guard. The `track` refusal is pinned in
  `HiddenAppTrackNeedleTests` (`SourceScan`), because no behavior
  test can reach it without live AX.
  What `HiddenAppWindowTests` cannot reach is the pair of
  workspace notifications that fire that arm at all: it drives
  the arm directly, with `registersWorkspaceObservers` off so no
  live observer outlives the test, and stays green if either
  registration is deleted. Keep those pinned in
  `HideObserverWiringTests`.
- **A sweep removal distrusts one missing AX read while the
  WindowServer still shows the window (#1157).** Under fast
  focus churn a lazy-AX app transiently UNDER-reports its
  window list — the #913 defect's mirror image — and the sweep
  took that absence as a close: a never-closed window lost its
  slot, close-return raise and all, until the ~20 s adoption
  heal re-tracked it (log-proven, 2026-08-31); under a locked
  session a pause ahead of this gate refuses every non-hidden
  removal (the #1285 bullet's #2538 clause). So a non-hidden,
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
  off-main batch (the second bullet's #2347 paragraph),
  requested after the filing and applied up to
  `SwitchReconcile.bound` later, so this arm is closed when it
  lands and the CARRIED arm must keep the window: keep
  `SwitchReconcile.stragglerLimit` under `KiwiCore.inFlightWindow`
  (`SwitchReconcileTests` ▸ `boundsAreOrdered`), and re-read a
  straggler past it rather than apply it — that branch has no
  test. **A bound Desktop's apply leaves its window-rule sweep to
  the switch's own batched sweep** (#2347):
  `EventLoop.desktopChanged` requests it right after the handler,
  the handler has that one caller,
  and the deferral is raised only around the binding apply
  (`DesktopSwitchRuleSweepSeamTests`; `DesktopBindingRuleSweepTests`
  holds the skip). A new path into `handleDesktopChange` owes the
  switch's sweep after it. No behavior test drives that
  sweep, so `ReachFilingOrderSeamTests` pins the order and the
  store's one writer beside the boot seed. Residue, recorded in
  `docs/accepted-limitations.md`: a reach-enabled sticky window
  closed in the beat before the handler files a switch is carried
  and stamped like a live one, so it takes its removal one
  recheck budget late; one the switch cannot carry (its screen on
  a fullscreen Space, a refused bridge move) is dropped at the
  sweep that follows the filing.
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
  exactly "can never attach", which no warm is owed. Re-timing is still yours to
  weigh: the needle sees the call, never the latency, so re-time
  it only alongside the ceiling `docs/accepted-limitations.md`
  accepts for the user-visible residue. **Re-timing includes
  making the sweep
  take longer**: it is chunked now (#801), so the last app in
  its queue is warmed at 1 s plus the sweep's own duration
  rather than at 1 s — and a sweep-budgeted app later still.
- **Boot's and the wake replay's layout passes wait for the
  hand to rest (#804)**: their state lands at once, the pass is
  owed — state-and-layout-passes.md ▸ Window motion says whose it is.
- **#309's invisible-helper refusal stays a raised-layer rule.**
  A layer-0 window announced at no drawable size waits until it
  draws, at most `DrawWait.cap`, then is adopted, and is left out of
  the float raise (state-and-layout-focus-handover.md, #2840, #3828). Ask that
  wait through `EventLoop.awaitsDraw`, and judge "drawn" in it and
  in the poll through the one `EventLoop.drawnBounds` and the one
  `FloatDetection.drawsVisibly`, never a size test or a second
  reading of their own. Set a window's deadline once: a handover
  never restarts it, and the entry past it is the window's spent
  mark, never `transientRetried`, which is #675's. Keep the poll to
  WindowServer reads, with no AX message, and hand a settled
  window to its app's reconcile, whose `track` judges it
  (`DrawnSizeSeamTests`, `ArrivalAdoptionTests` ▸
  `undrawnAtTheCapIsAdopted`, `handoverKeepsTheDeadline`).
  Refusing such a window at adoption outright is a ruling, since
  KiwiDesk parks windows off-screen there.
