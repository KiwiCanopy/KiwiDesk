---
paths:
  - "Tests/**"
---

# Tests

Canonical for this tree (AGENTS.md §5 indexes it). This file holds
the rules any suite can break, whatever its name, and the index of
its siblings below.

## Which file owns this

Read the sibling before you do what its row names. A sibling loads
only for a file its `paths:` match, and a suite's name does not say
what it reads, so go by the act. When a file starts doing what a
sibling governs, add it to that sibling's `paths:` in the same
change. A suite joins only when its subject is what the sibling
governs; one that merely does the act reads the sibling and stays out.

| File | Read it before you |
|---|---|
| [helpers](tests-helpers.md) | add a file under `Tests/` that is not a suite, share a helper between suites, walk a source tree, make a scratch folder or `UserDefaults`, quit an app, test a script's timeout, ask a hosted field to commit, or measure a colour pair |
| [machine](tests-machine.md) | inject an AX element, invent a pid, set a seam a `makeTestCore` twin pins, build a type whose initializer reaches the OS, read the WindowServer, spawn a process, measure a real control's text, leave any other touch on the host, or add a default that reads host state |
| [timing](tests-timing.md) | read anything that ages (`isRecent`, a stamp, a grace), await a handle that clears, reschedules or is cancelled, or add a ledger or a handle |
| [guards](tests-guards.md) | write a source-scanning clause, pin a drawn value, run the `guard-prover`, or delete a test |
| [device-checks](tests-device-checks.md) | run a build on a device, use a QA env lever, or open a test desk |

## Every test

The rules that bite large test PRs:

- **Pin the display, never inherit it** — a geometry fixture sets
  `core.tiler.visibleBounds = { _ in rect }` (#531), and pins any
  default it reasons from (`#expect(minWindowSize == 300)`). A
  test that lets the layout resolve the host's real `NSScreen`
  asserts whatever that machine is, and a narrow CI runner builds
  a different arrangement from identical code (#523). The hook
  pins bounds only: screen *existence* and topology are still the
  host's, and a fixture driving a whole `retile` is only half
  pinned (parking and bar geometry run against the real display).
  A fixture needing a topology the host lacks feeds fake screens
  through `ScreenList.override`; a fake answers its display
  number and name, never a frame (#4005, `MinSizeFitTests`).
  A fixture driving a reader `VisibleBoundsRoutingTests.allowed` exempts
  also gives its fakes `frame` and `visibleFrame`: AppKit traps on an
  undrawn screen's (#4137, `HeldSpaceHomecomingTests`).
  Take the host's screen as `NSScreen.screens.first`, the primary at
  the origin: `NSScreen.main` follows keyboard focus, so with a
  second screen attached a fixture lands on whichever one the
  developer is typing on (#4228, `PrimaryScreenCensusTests`).
  `makeTestModel()` seeds its draft's Spaces from those host
  screens, and a display upserted after it re-seeds nothing, so a
  fixture that reasons about the Space list pins `config.spaces`
  first (#3773, `ScreenAreaEditTests`).
  Reproduce a CI-only geometry failure by raising
  `min_window_size` until the same threshold trips — below
  `2 * min_window_size` BSP scrolls the whole Space (#2542), and
  below `min_window_size` it falls back to an `OverlapStack` pile;
  the pile is how three reachability assertions failed on a
  narrow runner and passed on a dev Mac (#523). A pile's signature is
  equal `minX` with midYs exactly `OverlapStack.offset` (40 pt,
  vertical-only) apart; a scroll's is one window across the
  region and the rest parked at the hide corner.
- **A test that needs a screen skips without one** — gate it with
  `.enabled(if: NSScreen.main != nil)` on the `@Test`, or on the
  `@Suite` when every test needs one, and `try #require` what it
  reads: an `NSScreen` or `ScreenList` binding, and a helper's
  answer that is nil or false without a screen. A `guard` on any
  of them that returns bare passes having checked nothing (#4035,
  `ScreenGuardCensusTests` ▸ `noEmptyPass`).
- **Split suites early** — the 79-char limit and 350-line ceiling
  bite large test files. Break a suite into focused files *before*
  it approaches the ceiling.
- **Per-file private helpers are the convention** — small
  duplication across suites is fine; no shared test harness. The
  ratified exceptions, and the bar for a new one, are in
  [tests-helpers.md](tests-helpers.md).
- **What a test takes on the machine is unique to its process.** CI
  runs the GUI target as two processes at once (#4511), so take a
  folder from `testTemporaryDirectory`, defaults from
  `makeScratchDefaults` and a pasteboard under a fresh name.
- **A test that touches process-global state proves itself alone
  AND in a full run.** The bar in
  [tests-helpers.md](tests-helpers.md) governs what suites share on
  purpose; this governs what they share without meaning to. A scratch
  suite does not isolate a test that registers defaults, sets an
  environment variable or writes a shared domain — the worked case is
  `UserDefaults.register(defaults:)`, which writes the process-global
  registration domain whatever suite it is called on, so a test
  asserting the key absent beforehand passed locally and red on CI
  (2026-08-03). A static that a production refresh writes is the second
  shape: every test core's `updateBars()` rewrites `BarMotion`'s lengths
  from its own settings, so a suite reading one pins it in its body
  (`pinRevealLength`, `pinShelfGlide`) rather than inheriting what the
  last core left, since any core at Off or an instant pace is a writer
  and none can be listed (#3307, `ShelfRevealStartTests`). An event
  posted through `NSApp.sendEvent` is the third: every live local
  monitor in the process hears it, another suite's `ChordRecorder`
  included, so a test drives a recorder through a seam of its own, never
  a posted key (#3258, `ShortcutKeyRowOfferTests`). A test seam every
  fixture pins is the fourth: `LiquidGlassGate.override` is only ever
  pinned off — a clear or a restore hands a neighbour the machine's
  setting — and a test wanting Reduce transparency or Increase Contrast
  on pins it through the task-local `LiquidGlassGate.pinning`, read
  inside its body (#3898's 6.2.0 release-run race, `GlassGatePinTests`).
  A seam `makeTestCore` memoizes is the fifth: a test that sets
  `ScreenList.override` or `PositionalDisplays.mainIDOverride` saves the
  value it found and restores it, never clears it, since a nil sends
  every later test back to a live WindowServer read (#1894, #4005,
  `DesktopOverviewTests`). Save it in a local or a stored property, read
  before the set: a `static let`, a file-scope one or a `lazy var` is
  first read at the restore, so it saves the test's own fake and leaves
  it installed (#4222, `SavedOverrideGuardTests`). A process-wide
  override other suites set is the sixth: a suite that sets one and then
  suspends leaves its answer live for every test that runs in the gap,
  synchronous ones included, so a test that depends on the answer — nil
  included — pins it on its own core, or on the `SpaceTopology` value it
  reads, never through the global. For the user-Desktop verdict that is
  `desktopMemory.userSpaceVerdict`, for the active Space's
  `desktopMemory.readActiveSpaceIsUser`, for a display's UUID
  `desktopMemory.readDisplayUUID`, for a topology fact its
  `desktopMemory.topology.pinned*` field, and for a `self_test` probe
  its `PrivatePathContext`, never a process-wide override of any of them
  (#4055, #4056, #4156, #4171, `UseCurrentDrawingTests`;
  `SpaceReadSeamGuardTests` ▸ `topologyKeepsNoGlobalPin`). Build a
  `SpaceTopology` of your own as `.pinnedOnly`, whose unpinned reads are
  empty: `SpaceTopology()` reads the host (#4216,
  `TestTopologyHostGuardTests`). The setting side holds too: an async
  test clears every process-wide override Core declares that it set,
  before any `await` that follows the set — a `defer` runs too late —
  and a topology goes on its own core instead (#4171,
  `AsyncOverrideLeakGuardTests` ▸ `noOverrideHeldAcrossAnAwait`; the
  fourth and fifth classes' overrides keep their own rules). On the
  reading side, neither a `--filter` run nor a `guard-prover` mutation
  can reach this class: both observe the test on its own, which is the
  state it passes in. CI's full run on the PR is the full run this needs
  — a PR-gated change leaves it there (the `verify-gate` skill owns when
  a local one is owed).
- **A test asserting localized output pins the locale first.**
  `L()` routes through `LocalizationManager.shared`, whose
  "System default" resolves the *host's* preferred languages, so
  a suite comparing against English asserts whatever the
  developer's Mac happens to be set to — #740's failures were a
  German machine rather than a defect, and they blocked
  `scripts/release.sh` on it. Pin with
  `LocalizationManager.shared.select("en")` as the first line of
  each test **body**, never `init`: suites interleave on the main
  actor at the init→body hop and another suite's `select()` lands
  in that window. `ScreenReadoutTests` owns that argument and is
  the worked example.

  **That pin does not outlive an `await`.** An async test that reads
  a hosted page after one hosts it in `LocaleScopedRoot` and checks
  the language again at each reading, or it measures rows another
  suite's language drew (#4334, `ShortcutKeyColumnTests`).

  **It is not only English literals.** An assertion on argument
  *order* reads a localized frame just as much, and positional
  specifiers exist so that a locale may reorder them
  ([localization-call-sites.md](localization-call-sites.md)) —
  `PageSummaryTests`' gaps case asserts outer-before-inner and passed on
  a German host for no better reason than `de` keeping English's order.
  Ask what the assertion *reads*, not whether it looks like prose.

  **Nothing enforces this, and that is a ruling rather than an
  omission.** The one candidate signal — a test literal that is
  verbatim an `en.json` value — cannot discriminate in either
  direction: the localization guard suites read catalog values as
  data because that is their job, ordinary identifiers collide
  with catalog values by coincidence, and substring or
  interpolated assertions never match at all. The exemption map
  would be larger than the thing guarded, which is not the
  `allowed`-map idiom. So this row is the enforcement and review
  is where it bites. Re-opening it needs a *new* signal, not a
  re-run of that one.
- **A test that reads anything that ages pins its clock**, never the
  wall clock: a starved runner ages the stamp, so only CI reds. How is
  in [tests-timing.md](tests-timing.md).
- **Discardable results express side-effect intent** — a command
  or setup helper whose primary job is mutation may use
  `@discardableResult` when callers commonly ignore optional
  convenience data. Pure queries stay non-discardable, and tests
  about command success/failure still assert the response; never
  remove coverage merely to silence a warning.
- **Leave no compiler warning in `Tests/`**: the test steps carry
  the Build step's ratchet (#1596, `WarningRatchetWorkflowTests`;
  argued in [packaging-and-release-ci.md](packaging-and-release-ci.md)),
  so run the `verify-gate` skill's local ratchet check before pushing.
- Config/profile shape is pinned by `SettingsCodingTests` — extend
  it when adding a setting (Lua name → JSON key via `CodingKeys`;
  see [config-vocabulary.md](config-vocabulary.md)).
- A renamed stored value owes a one-shot migration and a test
  that reds without it, at every reader of that file shape — see
  [profiles-migrations.md](profiles-migrations.md).
- Mirrored field lists need a forget-proof parity test — see
  [parity-tests.md](parity-tests.md).
- **A fixture whose test spawns a process that can outlive it ends
  that process in its teardown, whatever the test's outcome**: a
  failing run, or a parent that died first, otherwise leaves it
  running for hours (#4162, `ExecTestsGateLockStop` ▸
  `removalEndsOrphans`).

## What a change owes

What no test is owed, how the `guard-prover` runs, and when a test may
go are in [tests-guards.md](tests-guards.md). The prover breaks source
on purpose: spawn it isolated or run it alone.

- **A behavior change owes a test that fails without it.** Not a
  test that exercises the new code — one that reds when the
  change is reverted. Those differ more often than they sound.
- **A test whose assertions are new or changed owes a
  `guard-prover` run** before the PR: mutate the thing each one
  watches and watch it fail. Keyed on what the assertions claim
  and on what feeds them, never on their text: renaming or
  reflowing the test itself owes nothing, but a split that
  repoints a test at a different fixture, fake or helper — or a
  rename sweep that moves a scan guard's needle — changes what
  it claims with its bytes untouched — that is how a canary ends up aimed at a
  fixture no longer feeding the consumer. Why the run is owed at
  all is
  [rule-authoring.md](rule-authoring.md)'s ("Prove a new guard
  reds") and is not restated here; what this row adds is *who*
  runs it and *when*.

  The *when* is the change, not the test's shape — guard, canary,
  parity test and plain behavior suite alike — because the bullet
  above cannot stand in for any of them. A
  behavior suite over a fake reds on a reverted change whatever
  its assertions do, so a revert-red proves the test **reads**
  the feature, not that it discriminates the behavior it names.

  What has slipped through that gap here was always a sub-diff
  mutation — the smallest edit that violates the invariant, which
  is what the agent designs for and a revert never is.
  `TeardownRestackTests` shipped a draft that could not tell a
  `return` from a `continue`, and another whose silence passed on
  a run that did nothing; `FullscreenLayoutExemptionTests`'
  fixture never reached the filter term it named;
  `ShortcutsFamilyRowsTests` read a `nil` the same as an empty
  list. `ZOrderSequenceWiringTests` is the outer case — its two
  catches were *production* decisions no unit test could reach,
  found by removing them and watching the whole suite stay green.
- **A perf change owes the correctness half.** A skip, a cache or
  an early return whose safety rests on something else running
  later pins that dependency with a test, never with a comment —
  three prose copies of a promise is three places to forget it,
  not fewer (#662).
- **A default that other tests reason from owes them a pin.** A
  fixture that inherits a default silently re-derives its
  expectations when that default moves. Moving the Space Bar's
  default edge for #660 shifted a stack-resize cliff by exactly
  the bar's thickness, in a suite that pinned the display (#531)
  and not the bar — the strip is carved off the display frame
  before any layout sees it, so pinning one without the other
  buys half a fixture.

## Async tests: a generous hang-guard, never a tight deadline (#344)

A test that waits on something it holds no handle to, such as a
**main-actor callback**, cannot use a
sub-second or few-second poll deadline. swift-testing runs suites
concurrently, so under full-suite load the shared main actor is
starved for seconds and the tight deadline trips spuriously (the
callback landed, just late) while the suite passes in isolation.

**A test that sleeps between its looks takes `pollUntil` and
expects its answer, never a clock deadline of its own.** Its guard
counts the poll's own sleeps (`PollUntilTests`): one read off the
clock runs out while other suites hold the main actor, and reds a
wait that had barely begun (#4123, #4134). The poll exits the
instant the condition holds, so a passing run is never slowed. A
poll **off** the main actor for something that lands **on** it
passes a `sleep` that also takes a main-actor turn
(`await MainActor.run {}`), since its own sleeps finish on time while
the main actor starves; show first that the condition needs the main
actor. A run-loop spin holds the main actor itself, so its guard may
read the clock. A synchronous Core test that polls for a process it
spawned takes `pollBlocking` (`PollBlockingTests`), on the same terms
(#4114).

Prove the *behavior* by the gap (a short watchdog against a much
longer sleep), never by a tight wait.

**Where the thing waited on IS an awaitable handle, await it
rather than polling for its effect.** A wall-clock deadline
bounds a hang the test caused *and* starvation it did not: under
a full concurrent run one 10 ms `Task.sleep` resumption measured
65 s (#791), after which the poll exits on a stale deadline
without giving the pending continuation a turn, and the result
comes down to which continuation drains first. Reach for a poll
only when there is nothing to await — a `DisplayLink` callback.
When a `Task`, a `DeferredTasks` slot or a reap handle exists,
take it: `await core.deferred.task(for: .startupSweep)?.value`,
`await manager.pendingReplay?.value`,
`await core.exec.untilIdle()` — the last because a 30 s poll
over a real subprocess expired on a single 21–37 s main-actor
turn in a full run (2026-09-28, `ExecTests`). A gap proof
against that backlog sizes its long side past it
(`execStarvationGap`). **Expose such a handle with
a doc comment barring production from reading it, and say what it
does NOT mean.** `pendingReplay` is not an in-flight predicate —
the task is never cleared — so awaiting it after a leg that
early-returned awaits the *previous* cycle's finished task and
asserts nothing. A handle whose staleness goes undocumented is a
vacuous await waiting to be written. The other ways an await goes
vacuous, and the `#if DEBUG` wrap a new handle takes, are in
[tests-timing.md](tests-timing.md).

**The main actor is a budget shared across suites, and a new
`@MainActor` suite says what it spends.** Heavy synchronous
`@MainActor` work — a source scan, a filesystem walk, an AppKit
measurement per row — backs the main actor up past 30 s in a full
run, which is where the starvation above comes from. Measured
twice: the mode-reveal timeline's 0.3 s clear missed a 30 s
deadline (2026-08-09), and the presets grid's floor suite went
`@MainActor` wholesale and timed a suite out against a 120 s
guard while passing in 1.3 s alone (2026-08-17). Two
obligations: keep off the main actor everything that does not
need it — the fix in that second case was to run the catalog
reads and the source scans off it and memoize the AppKit
measurement — and state the spend in the new suite's own
docstring, the shape `UpdateStateTests` uses. Sizing
a deadline against the backlog instead is what the clause above
forbids; #979 is where that was paid on the mode reveal.

The tell that a suite is on the wrong side of this: a green that
takes the *whole* hang guard. `SleepWakeManagerTests` was
reported as failing only while KiwiDesk itself ran, which read as
shared state and was not — it was CPU contention against that
deadline, and no amount of injection-seam hardening would have
touched it. The measurement behind that is argued once, on
`SleepWakeManager.pendingReplay`; do not copy it here.

Most of the main-actor budget sat in few suites when they were timed
one at a time (2026-12-30, #4478: twelve of 636 main-actor GUI
suites, about two thirds of 512 s). So:

- a randomized or exhaustive suite switches off the work its checks
  never read (`suppressDirty` took the two `RuleMove` suites from
  68 s to under 6 s with every case kept);
- an exhaustive suite skips a case that repeats another and pins how
  many distinct cases it ran, derived from what makes them up. A floor
  on the runs passes on repeats: `KeyReachModelTests` looped 1,728
  starts of which 729 differed (#4499);
- a new suite that measures whether views fit in a window, across
  languages or pages, takes the fit window
  ([tests-helpers.md](tests-helpers.md));
- a new test that takes more than about 5 s alone says why in its
  suite's docstring, and its review asks for that reason. The
  `profile-tests` skill ▸ *Rank tests by cost, serially* times one.
