---
paths:
  - "Tests/**"
---

# Tests

Canonical for this tree (AGENTS.md §5 indexes it). The rules that
bite large test PRs:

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
- **A WindowServer read on a per-retile path answers from a
  `makeTestCore` seam, never live in every fixture** (#1868). A
  live read is a round trip whose replies slow by orders of
  magnitude under load, and the main-actor suites queue behind
  it; AppKit's screen area takes
  `GeometryUtils.appKitVisibleFrameOverride`, memoized in both
  twins with the #1386 correction over it still live
  (`DrawnMenuBarsWiringTests` ▸ `twinsMemoizeTheAppKitRead`),
  and a Core read of the screen list or the main screen goes
  through `ScreenList`, never `NSScreen.screens` / `.main`
  beside it, so both twins' memo answers every reader alike
  (#1894, `ScreenListSeamTests` ▸ `coreReadsThroughTheDoor`). When a target's
  time grows or turns bimodal, measure through the
  `profile-tests` skill (`.claude/skills/profile-tests/SKILL.md`;
  the `test-profiler` agent runs it) before tuning parallelism.
- **Split suites early** — the 79-char limit and 350-line ceiling
  bite large test files. Break a suite into focused files *before*
  it approaches the ceiling.
- **Per-file private helpers are the convention** — small
  duplication across suites is fine; no shared test harness.
  The ratified exceptions are the bullets below, none with
  setup/teardown coupling or assertions of their own — save the
  one non-vacuity check the build-script reader keeps, named
  below — and all but the
  fake WindowServer *stateless primitives*:
  - *structural-parity primitives* (reflection helpers backing
    the field-list guards) in `ReflectionParity.swift` — a
    divergent copy would silently weaken a guard, the exact
    drift those guards prevent;
  - *script-spawn primitives* in `ScriptFixture.swift` — spawn
    a `scripts/*` tool and drain its pipes, plus the
    repo-shaped temp tree the `__file__`-rooted scripts need
    (the env-var-scoped `extract-keys` suites still lay out
    their own flat dirs, and that duplication is fine).
    Extracted at the **fifth** copy (#252's merge-keys suite,
    per the #249 architect review); a divergent copy silently
    changes what a suite observes (an undrained pipe, a missed
    `stderr`) without failing anything. **Its `ScriptFixture+*`
    extensions are covered by this same bullet** — they are the
    one fixture split across files by the §2.1 ceiling rather
    than a second concern, and each states its own subject in its
    docstring: `+Worksheets` the third tree `extract-keys`
    writes outside every shipped directory, `+Unreleased` the
    docs corpus `scripts/unreleased-strip` sweeps (#1232),
    `+Source` an inline Python source run from a directory
    holding only it, since Python lists the script's directory
    on every import (#2518, `PythonSourceIsolationTests`). The
    harm is the family's: `+Unreleased` hands back the pages it
    RE-READ from disk, and a copy that returned the fixture it
    was given instead would leave every corpus assertion in two
    suites comparing a page against itself.
  - *the packaged-bundle plist reader* in
    `BuildPlistValue.swift` — one `Info.plist` value from
    `scripts/build-app.sh`, spawned through `read-plist-key`
    rather than parsed again. `build-app.sh` is the one owner of
    what every shipped bundle declares, and the guards that
    assert on the feed URL, the public key and the deployment
    floor all have to agree with it; a per-suite copy of the
    parse would keep agreeing with the shape the plist USED to
    have, which is the drift those guards exist to catch.
    Extracted at the **third** caller (#874), and it re-uses
    `ScriptFixture.swift`'s spawn primitive rather than
    duplicating it.
  - *the build-script reader* in `BuildAppScript.swift` —
    `scripts/build-app.sh` with its comment lines blanked, plus
    the needle-offset lookup, read by `SparklePackagingTests`
    and `LicensePackagingTests`. Admitted on `WorkflowSource`'s
    ground: the STRIP is the load-bearing part, since a
    commented-out signing entry satisfied every needle before
    it existed, and a second copy that stripped less would
    leave one suite silently weaker than the other while both
    stayed green. Extracted at the **second** caller (#1407).
    It keeps ONE assertion — that the stripped script is not
    empty — because a scan over an empty string passes every
    ordering check by finding nothing; that is the non-vacuity
    clause every scanning guard owes, homed once rather than
    per suite, and it is the one exception to "no assertions
    of their own" above.
  - *the appcast fixtures* in `AppcastFixture.swift` — release
    dictionaries, notes files and the spawn of
    `scripts/appcast-sync` itself. Extracted at the **third**
    consumer (#874: the offerability, mode and notes suites),
    which is where parity-tests.md puts the line; two copies is
    the duplication §2.4 prefers, three is a shape that drifts,
    and a suite asserting over a release the others no longer
    produce stops guarding what its name claims while staying
    green.
  - *the fake offer* in `AppcastItemFixture.swift` — one
    `SUAppcastItem` read by Sparkle's own appcast reader from a
    small XML, for the update-window suites (#3614). Admitted on
    the divergence ground: a copy on the deprecated dictionary
    initializer restates Sparkle's keying by hand, so a bump that
    keyed `kiwidesk:notes` another way would empty every shipped
    window while that suite stayed green.
  - *the scratch release desk* in `ReleaseCutDesk.swift` — a
    throwaway repository the real release scripts run in, with a
    fake `gh` (#4101: `CiPassedTests`, `ReleaseCutTests`,
    `CiTreeTestedTests`, `CiTreeTestedWorkflowTests`). State is per
    instance. Admitted at the **second** consumer on the
    divergence ground: its `gh` refuses any endpoint it does not
    know, and a laxer copy would keep one suite green while
    `ci-passed` asked GitHub the wrong question. Its `git` requires
    a clean exit, a setup check rather than an assertion about the
    subject.
  - *the issue desk* in `IssueStateDesk.swift` — a scratch
    repository with real tags and a fake `gh` that keeps issues,
    for `IssueStateScriptTests` and `IssueStateVerdictTests`
    (#4310), one subject split by the file ceiling. Admitted on the
    release desk's ground: its `gh` refuses a call it does not know.
  - *the stalling command* in `StallStub.swift` — a stub that
    records its pid and sleeps, for the two prune scripts' timeout
    suites (#4114). Admitted at the **second** consumer on the
    divergence ground, with the harm on record: the copy without the
    pid check stayed green on a round whose stub never ran. So a
    timeout suite runs its rounds through `firstThatRan`, which
    retries a missed one with a longer timeout, and judges the stub
    it answers.
  - *the blocking poll* in `PollBlocking.swift` — `pollBlocking`, the
    prune and mutate suites' wait for a spawned process (#4114),
    extracted at the **third** file that polled for one. Its guard counts
    its own sleeps, as `pollUntil` does: a loaded
    machine spends a clock guard before the process has started.
  - *the workflow-source reader* in `WorkflowSource.swift` — a
    workflow's YAML with comments stripped and `\`-continuations
    joined. The STRIPPING is the load-bearing part: a suite
    scanning raw YAML has needles satisfied by the comments that
    argue for the very mechanism they watch, which happened
    three times in #874 before this existed, and a second copy
    that stripped less would leave one suite silently weaker
    than the other while both stayed green. Extracted at the
    **second** caller (#874), when the signing and publishing
    guards split. It also owns **step scoping**
    (`workflowStep`), on the same ground one level in: a needle
    read against the whole file can be satisfied by a step that
    is not the one under test, which #968 shipped and
    `guard-prover` caught — so where a needle is read is as
    load-bearing as what was stripped from it. And, since #1232,
    **shell-array reading** (`workflowArray`), one level in
    again: two clauses had anchored on an array's closing paren,
    which pinned its FORMATTING as a side effect of pinning
    membership and went red on a third entry being appended —
    a copy that parsed the array less completely would leave one
    suite's membership check passing on a list it only half
    read.
  - *source-scanning primitives* in `SourceScan.swift` and its
    `SourceScan+*.swift` extensions — the walkers, matchers and
    file enumeration shared by the parity guards that scan Swift
    source. Deliberately **not** enumerated member by member
    here: the family grows a helper whenever a second guard
    needs the same walk, and a list in this file went stale
    within two additions. Extracted at the **second** copy, on
    drift risk alone: harden a walker in one copy and not the
    other and the over-matching copy swallows the very call
    sites its guard exists to catch, so the guard passes for
    the wrong reason. `SettingsCatalogFiles.swift` belongs to
    this family rather than counting as a further exception —
    it is the *which files* half of the same machinery, and the
    named harm is identical: narrow the predicate in one copy
    and not the other and the wider copy silently exempts a
    file from a fail-open guard (#573 proved that exact bug
    with a one-file probe that passed every check). Its file
    enumeration throws on a missing root, and no caller swallows
    that with `try?` (#4006, `SourceScanSourcesTests`). A test
    that walks a source tree goes through `SourceScan.censusSources`
    (or `targetTrees`), the Core target's through its twin
    `CensusScan.swift`, and its suite carries `.tags(.census)`, so
    the local gate runs it beside the filtered suites through
    `scripts/census-filter`; a walk by hand names its file and what
    it walks in `CensusTagTests`' `walkers` (#4013,
    `CensusFilterScriptTests`). The twin is admitted on the OMISSION
    ground: a tree walk outside the door escapes the tag,
    and the PR that breaks it goes red only in CI. A primitive
    that decides what a scan SEES owes a whole-tree canary
    measured from OUTSIDE its walker — `SourceScanCommentTests`
    ▸ `nothingGoesDark` for the stripper, `SourceScanBlankerTests`
    ▸ `nothingGoesDark` for the blanker — because a scan handed
    less source than it thinks cannot red on its own (#1320
    found 264 dark lines under a green family that way).
  - *the schematic placement promise* in
    `SchematicPlacementPromise.swift` — the four-arm statement of
    where a preview's `+` lands, read by
    `LayoutSchematicPlacementTests` and
    `LayoutSchematicScrollingTests`. Admitted on the divergence
    ground in its sharpest form: the copies would be of **the
    rule under guard**, so retuning it in one suite leaves the
    other green on the retired rule while both read as covering
    the same promise. The two suites cannot simply be one — the
    350-line ceiling is what split them. Only the statement is
    shared; each suite keeps its own `check` wrapper, so no
    assertion lives here.
  - *test-core construction* in `TestCore.swift` — the
    `makeTestCore` factory and its `NoopHotkeyRegistrar` (#565),
    one copy per test target since test targets cannot see each
    other; `MachineTouchTests` pins the twins identical and pins
    every `KiwiCore(` in the test trees to them. A file split from
    the factory at the §2.1 ceiling is the same admission, twinned
    alike; `MachineTouchTests` ▸ `testCoreTwins`' argument list is
    the register of those files.
    It clears the statelessness bar (a per-instance id counter, no
    assertions, no setup/teardown coupling), but it is admitted on
    a **second, distinct ground** from the four above. Their risk
    is *divergence*: a drifted copy silently weakens a guard or
    changes what a suite observes. This one's risk is *omission*:
    every copy is identically harmless, but a **forgotten** copy
    re-enables a dangerous production default — the live
    `CarbonHotkeyCenter` (and the real `~/.config/KiwiDesk` and
    `MachineLocation` folder, #2324) seizing the developer's
    global chords and live config, 2414 conflict lines a run.
    Forget-proofing every one of those call sites — well over a
    hundred, and the count climbs with
    each new suite, which is the point — is a legitimate basis
    for sharing; it is simply not
    the divergence-weakens-a-guard basis the closing paragraph
    below names. The admission gate therefore has two grounds, not
    one — state both when weighing a further one.
  - *the async poll* in `PollUntil.swift` — `pollUntil`, one copy per
    test target under `testCoreTwins`' register (#4134), admitted on
    the **divergence** ground: a drifted copy would put the clock
    guard back in one target only.
  - *the main-actor seam* in `OnMain.swift` — `onMain`, which hands
    a closure over main-actor state to an event-loop seam that is
    `@Sendable` (#4015). Admitted on the divergence ground: it traps
    where the seam runs off the main actor, and a copy that only
    silenced the compiler would let a fixture race unseen.
  - *test scratch* in `TestScratch.swift` —
    `testTemporaryDirectory`, the run's private temp root, and
    `makeScratchDefaults`, both named by the run's pid, removed
    at its exit and swept by the next run when the process died
    first. Twinned like `TestCore.swift` and admitted on its
    OMISSION ground: one test reading the user temp dir or
    minting its own defaults suite leaves litter every run, which
    once slowed the Core target 7–15× (#2518).
    Its state is per process and every name carries the pid
    (each root a random suffix too, since a build system may load
    both test modules into one process), so nothing couples one
    suite or one run to another.
    A test takes its scratch folder and defaults domain from it,
    and the two script-spawn primitives hand their children its
    root as `TMPDIR` — `TestScratchCensusTests` holds
    the spellings, and its `literalTmp` map names the `/tmp`
    paths a socket root keeps short for `sun_path` —
    `MachineTouchTests` the twins.
  - *the fake WindowServer* in `ZOrderDrainFake.swift` — the late-
    landing, fake-clock window server the drain suites run
    against, shared by `ZOrderDrainTests` (#684),
    `ZOrderTeardownDrainTests` (#688) and, through
    `KiwiCore.zOrderMachine`, the suites driving a whole sequence
    (#3826, `ShownAreaRaiseSequenceTests`). Admitted on the
    divergence ground, with the harm already on record rather
    than hypothesized: a fake that models every raise as reaching
    index 0 makes a landing condition no real raise can satisfy
    look reachable, and that is what hid an unachievable check
    under twelve green tests until `pinned` was added. #688's
    suite is built on that property, so a second copy is a place
    to lose it again in the suite that needs it most.
    **It is the one entry here that carries state**, so it is
    also the case that says what the statelessness bar was
    protecting: cross-suite coupling. Each test builds its own
    instance and the state is that instance's clock and window
    order — nothing is shared or carried between tests, so the
    isolation the bar stood for holds. Weigh a further stateful
    helper against that, not against the word.
  - *painted bar fixtures* in `BarTitleFixtures.swift` — the
    `paintedAppBar` / `paintedSpaceBar` builders the title-refresh
    suites hand to `AppBarManager.sync` / `SpaceBarManager.sync`,
    with the `makeBarCore` / `titledWindow` factories beside them.
    Admitted on the divergence ground, and the harm is specific
    rather than tidiness: the gate under test reads only what
    `sync` ACCEPTED, and `sync` silently drops a bar with no items
    or a sub-1x1 strip. A drifted copy that falls under either
    filter builds a bar the manager never paints, so every "arms
    the refresh" assertion in that suite would pass against
    nothing — the vacuity class this area has already shipped
    twice, both times as a test that read the feature without
    reaching the branch it named. Stateless: pure builders, no
    assertions, no setup or teardown.

  - *the app quit* in `AppExitFixture.swift` — `KiwiCore.quitApp`,
    which registers an app's windows and quits it through
    `EventLoop.appTerminated`. Admitted on the OMISSION ground: a
    suite folding `.appTerminated` alone over live windows passes on
    an order production never sends (#4002). Stateless, no
    assertions.
  - *the clipboard desk* in `ClipboardFixture.swift` — a scratch
    folder with an in-memory key store (#4167). Admitted on the
    OMISSION ground: a suite that built its own store with the live
    key store would read or delete the developer's own key
    (`ClipboardKeychainSeamTests`). Its state is per instance.
  - *the hold-glide production fixture* in
    `HoldGlideFixture.swift` — a live `KiwiCore` with a real Lua
    binding body and a real release-reporting registrar, wired so
    that only the pre-glide wait and the frame clock are
    captured. Admitted on the DIVERGENCE ground, and the harm is
    the vacuity class this area has already shipped: what the
    fixture shares is precisely which seams are NOT stubbed —
    `applyGlideStep` is deliberately live, so a driven frame
    reaches the real `resize` — and a copy that stubbed one more
    would leave its suite reading the hold ladder instead of the
    feature under test, with every assertion still green.
    Extracted at the **second** consumer (#1082, when the arming
    and refusal suites split at the file ceiling); the third is
    `FloatGlideAccumulationTests` (#1090). Its state is
    per-instance — each test builds its own, nothing is carried
    between tests — so it clears the bar the fake WindowServer
    entry above says the statelessness rule was protecting.

  (Colour-vision maths is not a test helper: it lives in Core
  as `ColorVision`, so the app and the guards measure from one
  copy (#1857). A guard measuring a colour pair reads it there
  and never re-derives the transform or restates
  `separationFloor`.)

  (The status-item seam deliberately does NOT add a shared
  factory here: its fake is a per-file `StatusItemHandle`
  stub, because the live wrapper is sealed file-`private` and
  `StatusItemSeamGuardTests` pins every construction route —
  the omission risk the `makeTestCore` factory carries is
  closed by the seal instead.)

  **The drift risk is the bar; the copy count is only the
  evidence that prompted the look.** Each case above happened
  to be caught at a threshold, but "we're at three copies" is
  not on its own an argument — a further shared helper needs a
  named way that a divergent copy would weaken a guard or
  change what a suite observes, plus statelessness. Duplication
  that merely costs lines stays duplicated (§2.4).
- **A test that touches process-global state proves itself alone
  AND in a full run.** The bar above governs what suites share
  on purpose; this governs what they share without meaning to.
  A scratch suite does not isolate a test that registers
  defaults, sets an environment variable or writes a shared
  domain — the worked case is
  `UserDefaults.register(defaults:)`, which writes the
  process-global registration domain whatever suite it is
  called on, so a test asserting the key absent beforehand
  passed locally and red on CI (2026-08-03). A static that a
  production refresh writes is the second shape: every test
  core's `updateBars()` rewrites `BarMotion`'s lengths from its
  own settings, so a suite reading one pins it in its body
  (`pinRevealLength`, `pinShelfGlide`) rather than inheriting
  what the last core left, since any core at Off or an instant
  pace is a writer and none can be listed (#3307,
  `ShelfRevealStartTests`). An event posted through
  `NSApp.sendEvent` is the third: every live local monitor in the
  process hears it, another suite's `ChordRecorder` included, so a
  test drives a recorder through a seam of its own, never a posted
  key (#3258, `ShortcutKeyRowOfferTests`). A test seam every
  fixture pins is the fourth: `LiquidGlassGate.override` is
  only ever pinned off — a clear or a restore hands a neighbour the
  machine's setting — and a test wanting Reduce transparency or
  Increase Contrast on pins it through the task-local
  `LiquidGlassGate.pinning`, read inside its body (#3898's 6.2.0
  release-run race, `GlassGatePinTests`). A seam `makeTestCore`
  memoizes is the fifth: a test that sets `ScreenList.override`
  or `PositionalDisplays.mainIDOverride` saves the value it found
  and restores it, never clears it, since a nil sends every later
  test back to a live WindowServer read (#1894, #4005,
  `DesktopOverviewTests`). Save it in a local or a stored property,
  read before the set: a `static let`, a file-scope one or a
  `lazy var` is first read at the restore, so it saves the test's
  own fake and leaves it installed (#4222,
  `SavedOverrideGuardTests`). A process-wide
  override other suites
  set is the sixth: a suite that sets one and then suspends leaves
  its answer live for every test that runs in the gap, synchronous
  ones included, so a test that depends on the answer — nil
  included — pins it on its own core, or on the `SpaceTopology`
  value it reads, never through the global. For the user-Desktop
  verdict that is `desktopMemory.userSpaceVerdict`, for the active
  Space's `desktopMemory.readActiveSpaceIsUser`, for a display's
  UUID `desktopMemory.readDisplayUUID`, for a topology fact its
  `desktopMemory.topology.pinned*` field, and for a `self_test`
  probe its `PrivatePathContext`, never a process-wide override of
  any of them (#4055, #4056,
  #4156, #4171, `UseCurrentDrawingTests`; `SpaceReadSeamGuardTests`
  ▸ `topologyKeepsNoGlobalPin`). Build a `SpaceTopology` of your own
  as `.pinnedOnly`, whose unpinned reads are empty: `SpaceTopology()`
  reads the host (#4216, `TestTopologyHostGuardTests`). The setting side holds
  too: an async test clears every process-wide override Core
  declares that it set, before any `await` that follows the set —
  a `defer` runs too late — and a topology goes on its own core
  instead (#4171, `AsyncOverrideLeakGuardTests` ▸
  `noOverrideHeldAcrossAnAwait`; the fourth and fifth classes'
  overrides keep their own rules). On the reading side, neither a
  `--filter` run nor a `guard-prover` mutation can reach this
  class: both observe the test on its own, which is the state it
  passes in. CI's full run on the PR is the full run this needs —
  a PR-gated change leaves it there
  (the `verify-gate` skill owns when a local one is owed).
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

  **It is not only English literals.** An assertion on argument
  *order* reads a localized frame just as much, and positional
  specifiers exist so that a locale may reorder them
  ([localization-call-sites.md](localization-call-sites.md)) — `HomeCardContentTests`'
  gaps case asserts outer-before-inner and passed on a German
  host for no better reason than `de` keeping English's order.
  Ask what the assertion *reads*, not whether it looks like
  prose.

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
- **A production default that grabs live host state gets an
  injection seam, a fake in tests, and a guard.** An `init`
  that seizes a real resource drags that seizure into every
  suite constructing the type: the #565 hotkey chords first,
  then the menu-bar slots a full GUI run parked in the real
  menu bar (up to 15, WindowServer at 40%+ CPU). Keep the
  production default live — never test-detection in
  production — inject a no-op fake in tests, and forget-proof
  the injection, because every forgotten call site re-enables
  the default. The standing enforcement: `MachineTouchTests`
  pins every `KiwiCore(` to the `makeTestCore` factories (and
  the seam class generally — spawns, the production status-bar
  touch), and `StatusItemSeamGuardTests` pins the menu-bar
  seam's construction routes and its sealed wrapper.
- **A test that reads an age-bounded ledger pins the clock it is
  measured on, never the wall clock.** Three CI rounds have gone
  to this class, each a green-locally test whose stamp aged out
  on a starved runner: the mouse-warp click stamps (#1371, fixed
  by stamping AHEAD), the Desktop settle's departure (#1364,
  backdated against the EVENT), and the frame applier's 1 s echo
  grace, which `TravelerRehomeConsumerTests` read after a retile
  that a 210 s suite had put more than a second behind it
  (#1456). The tell in a test body is a read whose answer
  depends on how long the runner took to reach it —
  `recentInstantTarget`, `didRecentlySetFrame`, any `isRecent(…,
  within:)` — with nothing pinning `now`. The seam rule above
  covers it, in one of Core's two clock shapes: a `now:`
  PARAMETER threaded from the handler where the write and the
  read share the call chain the test drives (`selfRaiseStamp` —
  #1371's stamp-ahead, #1364's backdate), or a CLOSURE on the
  type where a stamp lands off another chain — the applier's
  post-set stamps on the AX queue (#1254), the placement stamps
  at the tiler's leaves (#1161), an arrival debt recorded at a
  command and paid at a fold (#2341) — as `FrameApplier.clock`,
  `PlacementLedger.clock`, `ZOrderDrain.now`,
  `TeardownRestack.now`, `FollowFocusIntent.clock` and
  `KiwiCore.wallClock` do — one clock shape per stored type,
  uptime for a `TimeInterval` stamp and `wallClock` for a `Date`
  one. A handler's `now` and every stamp it judges come from the
  same clock, or a frozen stamp ages against a live read (#1852).
  `EchoClockSeamTests` counts no `ContinuousClock.now` or raw
  `clock_gettime_nsec_np` read, so a ledger stamped on one
  (`DeferredTasks`' burst cap) owes its test a seam, or every real
  wait one-directional: a parked wait seam, and real sleeps only
  as floors a slow runner widens (`DeferredTasksTests`, #3567).
  Keep the keyboard tap's clock and lapse construction parameters
  with no default, and step both by hand in a suite whose verdict
  waits on a lapse, never sleeping past the gap (#3593,
  `KiwiHubHeldTapTests` ▸ `heldLapse`).
  `makeTestCore` freezes the applier's, the ledger's and the
  core's wall clock (a stamp read in the same test cannot age),
  and `EchoClockSeamTests` holds the host uptime to those seams'
  defaults, every wall-clock read left in Core to its classified
  register, and the freeze to both twins. Leave the held-write
  clock, `FrameApplier.heldNow`, live in both twins: its landings
  run on the live scheduler there, so a frozen clock holds every
  plate slide and pocket landing for good. A suite stepping it
  pins it together with `scheduleHeldLanding` on the applier it
  builds (#3594, `FrameApplierHeldTests`). A frozen clock ties
  stamps written in sequence, so a test asserting which of two
  raises is NEWER writes explicit offsets. A test that wants the
  EXPIRY moves the clock ahead rather than sleeping past the
  bound — `TilingEngine.echoGraceOverride` is the door for a
  fixture that replaces `animation.apply` and so writes NO
  stamp, never a substitute for moving the clock on one that
  exists. No suite relied on the grace expiring when the freeze
  landed — every `nil` read was "never recorded" or "cleared by
  the echo" — which is what made it safe to pin for everyone
  rather than per test; a new ledger with its own bound owes the
  same seam, the same pin and a row in that census.
- **One seam runs the OTHER way, and it is named here rather
  than left in a doc comment.** The rule above keeps a live
  production default and injects a fake; the updater seam (#874)
  defaults INERT and `AppDelegate` opts into the live
  `SparkleUpdater`. The reason is that its live object starts a
  scheduled network channel and spawns XPC services on
  construction, so a live default would run in every GUI suite
  that builds a `StatusItemController` — not a resource seized
  and released, but a background service. The inversion is only
  safe because it is guarded from BOTH sides:
  `UpdaterSeamGuardTests` pins the construction, the conformer
  and the wiring by exact count, so deleting the wiring reds
  exactly as loudly as duplicating it. That matters more than it sounds — a forgotten
  wiring greys one menu row, which is visible, while the
  scheduled channel silently never starts, which is not, and
  `docs/design-decisions.md` ▸ *No distribution channel without
  an update path* calls that failure unrecoverable. **A further
  inverted seam takes the same two-sided guard**, or it is the
  omission risk this rule exists to prevent wearing the other
  polarity.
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

## What a change owes, and what a test must earn to be removed

### Owed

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

  **Spawn it with `isolation: "worktree"`, or run it alone.** It
  breaks working source on purpose, so unisolated it is mutating
  the tree every other agent is reading, and a run that is
  cancelled or dies on a timeout leaves the sabotage behind.
  **Run alone means through `scripts/mutate`, on a committed
  tree** (owner, 2026-10-23): a hand-written driver that restores
  with `git checkout --` resets a file to HEAD and wiped
  uncommitted fixes several times. The harness refuses a tree
  that differs from HEAD and restores from the bytes it read
  (`MutateScriptTests`), and `scripts/gate-hook` refuses a command
  that runs any other discarding script on a dirty tree
  (`DiscardGuardScriptTests`). The
  obligation is stated here because this row is where a caller
  outside a review round meets it; inside one,
  [the `review-change` skill](../skills/review-change/SKILL.md)
  owns the sequencing and the argument, and
  `.claude/agents/guard-prover.md` owns what the agent itself
  does about it.

  **Hand it the commit to prove, and every guard at once.** Commit
  the change's current head first and name that sha in the spawn:
  a prover that ran on an earlier commit reports coverage of code
  later fix rounds changed. The agent runs the whole batch as one
  driver script under one `scripts/gate-lock` slot rather than a
  gate wait per mutation (owner, 2026-10-18) — its own file owns
  the driver. The harness starts an isolated worktree at `main`,
  never at your branch, so the agent proves in a tree of its own
  at that sha, built and removed by its step 0; never brief it to
  check out or detach a commit.

  **Remove an isolated prover's worktree and its branch once it
  reports or is stopped** (owner, 2026-10-16). The agent removes
  its own proof tree; the harness worktree it leaves unchanged is
  sometimes left behind locked anyway (2026-10-21), and such
  leftovers pile up in `.claude/worktrees/`. First check that the
  worktree's HEAD and its `worktree-agent-*` branch hold no commit
  that is on no other branch (`git branch -a --contains <sha>`);
  an uncommitted change there is a mutation, discarded with the
  tree. Then run `git worktree remove --force --force <path>` —
  the harness leaves a finished prover's worktree locked, and a
  locked one needs the flag twice — and `git branch -D <branch>`
  from your own worktree.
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

### Not owed

- A test per branch of a `switch` the compiler already
  enumerates.
- A test asserting what the type system guarantees.
- A second test of one invariant at another altitude, unless the
  two fail apart — say so in the docstring when they do
  (`AppFontResourceTests`' `kiwiDeskGlyph` asserts the map and
  the font separately because a map can name a ligature the font
  lacks — the suite name is its own span so
  `RuleCitationTests` resolves it).
- **A drawn VALUE.** A source-scanning clause pins the SHAPE a
  decision has, never the number or token it currently resolves
  to: *no `.font(` anywhere in this run* is a guard, `.font(
  .footnote)` is a tax. The two are told apart by asking what a
  deliberate retune does — a shape clause stays green through
  every retune and reds on the regression, a value clause reds
  on the retune and catches no regression at all, because
  nobody changes a chevron's weight by accident and the author
  who changes it on purpose simply edits the test to agree with
  themselves. It is not free to keep: every such clause bills a
  `guard-prover` run (the row above) each time the value moves,
  which is how #1021 spent three of them on one afternoon's
  tuning.

  What that leaves worth pinning, all of them shapes: that a
  decision has ONE home (`Chrome` carries no `font:` payload);
  that a call site ROUTES through the seam rather than
  re-deciding (`SettingsTheme.` — the token family, never which
  token; `SettingsDrawerHeader.tier`); that a chain applies the
  seam EXACTLY ONCE, since a positive needle stays green beside
  a literal appended after it and SwiftUI draws the last one;
  and that a slot is not drawn at all (no `Text(` in an
  `accessory:` closure).

  **A value swept up by a CONTIGUOUS needle is not a value
  pin** — the keyboard map's conflict suite, deleted with the map
  in #4152, ran one needle from `if isConflicted || isOverwritten {`
  through the stroke, because a cut ending at the `{` passed on a
  branch that kept its condition and stopped drawing. The geometry inside it is
  glue holding the needle contiguous, not an assertion; say so
  in the needle's own comment, and do not split it out.

  **In a NEGATIVE clause a value pin is fail-open, not a
  tax.** The floating preview card's suite, deleted with the
  card in #4152, spelled a container's whole padding chain to
  locate the row it then asserted was unnamed; retuning any one of those
  paddings innocently stopped the needle matching, so the clause
  passed while the regression it named landed. A negative clause therefore
  locates its subject by something the subject cannot lose —
  a brace-balanced run, or a count over the file — never by a
  value that a later tuning is free to move.

  **And the argument still gets written down** — in the source
  docstring where the value is chosen, which is where a reader
  retuning it will be. Deleting the clause deletes the tax, not
  the reasoning.

### Removal

**Runtime is not the criterion, and a test that merely looks
trivial is not a candidate.** A periodic impulse to delete the
sleep-heavy suites is worth resisting once, in writing: a
`Task.sleep` inside a hang-guard costs a passing run nothing (the
poll exits the instant the condition holds — see the async
section below), and where a suite sleeps *deliberately long*, the
gap between a short watchdog and a long sleep **is** the
assertion. `ExecTests`' dedup coverage is the case in point: it
is the only thing holding the #467 contract that caps a wedged
receiver at one stuck child instead of thousands, and its cost is
seconds on a suite already bounded by its slowest suite, not its
sum.

Pure-maths and enum-mapping suites are likewise cheap and are
only "unbreakable" as a claim about today's implementation.

Three questions actually decide it:

1. **Would it have failed on a defect this repo shipped?**
2. **Does anything else watch the same invariant?** A test that
   is the only net is load-bearing however thin it reads.
3. **Does it test the code, or the fixture?** This is the real
   removal criterion and has nothing to do with runtime — a
   classify-change once flipped fixture ownership and left two
   canaries green while testing nothing (#116).

A scan for a **retired** API is not dead-path coverage; it is
what keeps the path retired, and the same holds for the
first-run and managed-config adoption suites — "no user reaches
that phase any more" is precisely why nothing but a test would
notice it breaking.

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
vacuous await waiting to be written.

**Three more ways such an await goes vacuous**, all paid for in
#994 when the drag and Space Bar dwells traded their deadlines
for handles. Each is a property of the handle, so each belongs in
the seam's own doc comment beside what awaiting it does NOT mean.

- A handle its own callback **clears** is nil by the time the
  effect has landed, so read it BEFORE the await — and the
  `!= nil` assertion beside it is load-bearing rather than
  decorative. `await nil?.value` returns at once, so a scheduler
  that stopped scheduling sails through green, and any *further*
  assertion reading that handle (an identity check, say) goes
  vacuously true beside it. Keep the pair a pair.
- A handle that **reschedules** itself says less than it looks:
  awaited from a leg that is not the last one, it completes
  having fired nothing at all.
- A **cancelled** handle completes immediately, so an await on
  one bounds nothing. It proves that timeline unwound, never that
  no other one is still pending — prove that negative by the gap
  (tests.md's rule above), and read `isCancelled` synchronously
  for the cancel itself.

**A handle exposed only for a test is wrapped in `#if DEBUG`**,
the idiom `NativeSpaces`' overrides already use, so a production
read reds the release build rather than waiting for a reviewer to
notice — a doc comment saying "production must not read this" is
not greppable and does not fail anything. Handles exposed before
this rule were not wrapped; a new one takes it.

**A hang is now a hang, and that is the accepted trade.** A poll
recorded an `Issue` and returned, so a genuinely stuck condition
failed one test at its deadline; an await on a timeline that
never completes stalls the run until the job's own timeout,
because `Tests/` sets no `.timeLimit`. Accept it knowingly: the
deadline it replaces was not failing runs that were stuck, it was
failing runs that were merely slow, and no mutation can red the
hang class — so a green suite here does not cover it.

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

## Running the suite

**A test reaches the machine only through a seam it injects,
never through a production default it inherited.** The touch a
test-tree grep cannot see is the one inside a *production*
initializer the test merely calls: a bare `KiwiCore()` seizes
the live Carbon chords, the real `~/.config/KiwiDesk` (#565)
and the `MachineLocation` folder (#2324, `CoreInitPathTests`),
and a bare `StatusItemController()` put a live item in the menu
bar per construction — fifteen leaked slots and a
sustained WindowServer spike per run — while `NSStatusBar` had
zero hits anywhere in `Tests/`. Two guards split the beat:
`MachineTouchTests` pins `KiwiCore(` constructions to the
`makeTestCore` factories, the twins identical, the production
`NSStatusBar.system` touch to its sealed wrapper, and
exec-child suites inside the `ExecTests` partition;
`StatusItemSeamGuardTests` pins the status-item seam's
construction routes. Adding a production type whose
*initializer* reaches the OS? Give it the same seam shape
(live default in production, an injected fake in tests) and a
needle in one of those guards.

**A production default that reads live host state gets the
same shape even when no initializer touches the OS.** The
button mask was read at three Core decision points, so a
developer using their Mac while the suite ran changed the
verdict of whichever test happened to be running — the warp
gate refusing, `isResizeGesture` claiming a gesture, the drag
pipeline opening a session — and the red moved between suites
each run, which is what made it read as flakiness rather than
as a cause (#1103/#1199; four different tests in one
`MouseWarpHoldTests` session, 2026-08-29, and — pinning the
mask held to measure it, 2026-09-06 — two more in
`SizeBoundAnswerChannelTests`, where a claimed gesture opens a
drag session and the retile issues no frame).
`MouseTracker.pressedButtons` is the seam; `makeTestCore` pins
it to "nothing held" and a test that wants a held button states
the mask (`MouseButtonSeamTests`, `MouseFollowsFocusTests`).
The cursor read `wireDrag` also makes live is pinned beside it
and is PRECAUTIONARY — a run reaches the seam, but no assertion
depends on the value, so no hostile cursor flips a verdict
(guard-prover, 2026-09-06); it is kept for the next drag test
that forgets its own pin, not for a live defect. Do not read
the two as equals.
The reveal-strip read `MouseTracker.pointerInMenuBarStrip`
(#1532) is the same class a third time — a live pointer read a
focus arm decides on — pinned false beside the mask.
The process-wide key-window stream every core is wired to at
bootstrap (`wireOwnKeyWindowRefresh`) is the same class without a
read: any window turning key in the test process re-synced every
live core's rings, so both twins unhook it and only its own suite
re-wires (#1971's flake, `KeyWindowStreamPinTests`).
The app list every scan, reconcile and heal walks
(`EventLoop.runningApplications`) is the same class with a frame
write at the end of it: a suite that marked its loop running and
loaded a config attached every real app, and the retile resized
the developer's windows (#2289). Both twins pin the list empty
and the workspace observers off, and arm two tripwires
(`TestCoreTripwires.swift`, twinned like `TestCore.swift`): the
observer factory refuses an attach to another running app, and
the applier's element read refuses a frame for one, each
recording an issue (`LiveAppListSeamTests`). Two obligations
follow. A suite that injects an element does it through
`tiler.elementProvider`, never by assigning
`tiler.applier.elementProvider` on a `makeTestCore` core, which
drops the frame net. And a fixture pid is one no process holds —
the 900 000 range the newer suites use, above macOS's pid
ceiling — since the tripwire refuses, and reds, a pid that a
real app happens to hold on the host. A raise or AX write on an
element of an app the test never attached passes neither net;
the pin is what keeps such an element out of a test core.
A test core never boots either (#2294): `start()` re-arms the
live seams the factory pinned, so it resets the boot latches and
then asks `BootRun.admitsStart`, which both twins arm to refuse
with an issue (`TestCoreStartTripwireTests`). A test never admits
a test core's start: a suite proving the reset alone writes a
refusing closure, and every write of the gate under `Tests/` is
held to its file and to a refusal (`TestCoreStartSeamTests`).
`MouseButtonSeamGuardTests` holds each read to its homes AND
every pin into both twins, a deletion from both being silent
otherwise; it is a sibling of `MachineTouchTests`
because that file is at the §2.1 ceiling, the split
`StatusItemSeamGuardTests` already carries.
Settings reaches `SMAppService` only through
`SettingsModel.writeLoginItem` and `readAutoStart`, which
`makeTestModel` pins — `mainApp` is the CALLING process, so a
live write from a test registers the test helper as a login
item (#2092); a new login-item or auto-start touch joins
`LoginItemSeamTests`' `allowed` map with its home and count. The key-repeat
delay `HoldGlide.initialDelay` reads is the same shape and
stays residue: it is a system PREFERENCE rather than hand
state, so it cannot move a red between runs, and the two
hold-glide fixtures pin it where it is armed.

Deliberate residue a run does still touch, as audited
2026-12-22 — a change adding a residue class extends and
re-dates this list in the same change set: throwaway AF_UNIX
sockets under temp paths (`SocketTests`), real `CADisplayLink`s
from animation-keyed suites, repo-script children drained by
`ScriptFixture` — including, since #874, a `node` child for
`scripts/sparkle-public-key.js`, the one toolchain a `swift
test` run needs that AGENTS.md §4 calls optional, which is why
`SparkleKeyDerivationTests` carries an `.enabled(if:)` rather
than redding a host without it — one inert `true` child when
`FirstRunSeedTests`' executed hooks fixture fires, scratch
`UserDefaults` suites from `makeScratchDefaults` (a plist cfprefsd
writes after the exit sweep is the next run's to remove), and
one read-only
`NSScreen.screens` read per lifecycle suite that drives
`EventLoop.beginScan()` with faked seams (`publishDisplays`; the
suites set
`registersWorkspaceObservers = false`, so no live workspace
observer outlives the test), and two read-only console-session
reads (`CGSessionCopyCurrentDictionary`) per
`WakeSessionPresenceWiringTests` run — one in the suite's
`.enabled(if:)` trait and one through the seam it asserts on
(#835), whose docstring owns why a session-less host SKIPs that
suite rather than reds it; and, since #1889 (audited 2026-12-22),
the read-only WindowServer reads `self_test` makes when
`PrivatePathSelfTestTests` ▸ `dispatchesTheReport` runs the real
report, Space topology included; and, since #930 (2026-09-27), the
test process's own code signature, read once per process when
the first core is built (`InPlaceRestartState.launchIdentity`:
`SecCodeCopySelf` and its designated requirement), with
`CodeIdentityTests` and `InPlaceRestartTests` also reading the
signed `/System/Applications/Calculator.app` and the test
runner's own path — read-only, and `makeTestCore` pins the
LaunchAgent plist read to nil; and, since #1656 (2026-09-28),
the four listen-only `NSEvent` press monitors one bare
`MouseTracker().start()` adds for the length of
`ScrollGesturesTests` ▸ `trackerCarriesTheTap` — no permission,
removed by its `stop()`, and the scroll tap itself a fake.
A suite that lays out a real
control to measure translated labels takes host font metrics
and is a deliberate re-admission of that read: it states so here
in the same change. `SequenceActionNameFitTests` measures the key
sequence action picker's names in every catalog (#3856), and
`AppleShortcutNameFitTests` the Apple Shortcuts picker's
(#3877). The service tests only parse `launchctl` strings; nothing spawns it.
**Unit tests never need the running app**; its run state is
irrelevant to them.

**A run writes `KiwiDesk: …` lines to the unified log**, so a
`log stream` during one shows test diagnostics that read exactly
like the app's. Most come through `KiwiCore.onLog`, whose
default is the unified-log write — `CoreLog.write`, an
`os.Logger` under subsystem `com.kiwicanopy.kiwidesk` with a
`privacy: .public` interpolation. `LogSeamSinkTests` pins both
the write and the public marker; `CoreLog`'s docstring owns why
public is correct and how the redacted `NSLog` it replaced
blinded a live capture (#951). Since #624 a subsystem
constructed bare — `KeybindingManager(registrar:)`,
`CrashRecovery(directory:)` — adds its own, because a seam
defaults to `CoreLog.write` rather than to a no-op
(`LogSeamDefaultTests`). That is the intended trade: a suite
triggering a diagnostic path prints it instead of swallowing it,
which is how the settle-watchdog fixtures came to assert on the
line they were silently dropping. A suite that wants quiet
assigns `onLog = { _ in }` on the instance it builds, and one
that wants the coverage captures instead. Do not read a
`keybinding conflict` or `unclean shutdown detected` line seen
during a run as the app misbehaving.

When the `verify-gate` skill calls for the full suite, run it as
one command:

```bash
swift test
```

It used to stall for minutes at the tail; that was two bugs,
both fixed in #494 — a `SocketClient` double-close that
`EXC_GUARD`-killed the runner mid-suite, and fire-and-forget
exec children inheriting the runner's stdout, so whoever read
it waited for an EOF that never came. Fire-and-forget children
now get `FileHandle.nullDevice` and callback children write to
launcher-owned pipes (`ExecLauncher`), so no child holds the
runner's stdio on either path. CI and the tag's test jobs keep
their `--skip` / `--filter` two-step over `ExecTests` for failure
attribution, which is why every suite spawning real shell children
is *named* under the `ExecTests` prefix (`MachineTouchTests` pins
that partition).

**A device eyeball takes the bundle `build-app.sh` verified,
never the bare release binary** (owner ruling 2026-09-08, and
the #1499 premise: the bare `.build/release/KiwiDesk` is the one
binary no stamp check reaches, and under Xcode 27 it draws
pre-macOS-26 controls). Package with `scripts/build-app.sh`
(`--output <scratch>`) and `open` that `.app` from where it was
written — not via `service start`, not from `/Applications`,
whose deep writes the sandbox refuses. Its diagnostics — the
#292 preflight-denial and settle lines included — are
unified-log lines (the run-log paragraph above), so capture
them with
`/usr/bin/log stream --predicate 'eventMessage CONTAINS[c]
"KiwiDesk"'`, or `log show --last 5m` with the same predicate
after the fact (`subsystem == "com.kiwicanopy.kiwidesk"`
matches too). Stop the service first if loaded, or the
single-instance
guard keeps the OLD binary running. Every release rebuild changes
the binary hash, which drops the TCC Accessibility grant (re-grant
in System Settings), and a restart flattens session state (spaces,
float flags) — plan QA around it.

**With a Developer ID certificate in the keychain you can stop
paying that cost**: `./scripts/build-app.sh` (#89, shipped)
produces a signed `.app` whose code identity is stable across
rebuilds, so the grant survives. Without one the script falls back
to ad-hoc and says so — it prints that the grant will reset on
every rebuild — which leaves you exactly where the paragraph above
starts. Check the identity line it echoes rather than assuming.
See [packaging-and-release-build.md](packaging-and-release-build.md).

Three env levers exist for device QA, all off by default and all
read once, the first two at wiring:

| Lever | Does |
|---|---|
| `KIWIDESK_STRAND_LOG` | Logs any window that did not land on its settled target (#47). Purely a logger — inert otherwise. |
| `KIWIDESK_NO_WS_TRACKING` | Forces the ring and mark onto the **AX-fallback** path for the whole run (#596), so fallback-only symptoms are reachable on a healthy Mac. Kills a production fast path — see [borders.md](borders.md). |
| `KIWIDESK_HOME` | Points the process at a test desk's config and machine folders and its own defaults suite (#3121, `TestDesk`). |

**An agent that launches its own instance for a check runs it on
the test desk, never on the owner's live config folder** (#3121);
an owner sitting on their own desk is outside this. The
[`test-desk` skill](../skills/test-desk/SKILL.md) owns how. The
fixture in `Tests/KiwiDeskCoreTests/TestDesk` is regenerated by
`scripts/test-desk regen` and never hand-edited
(`TestDeskFixtureTests`). Code that keeps a test desk off the
owner's state asks `TestDesk`, never the variable itself, and a new
settings read takes `AppDefaults.store` (both
`AppDefaultsRoutingTests`); a record of machine-wide state one
instance owns, such as the `hidutil` remap, stays on `.standard`,
so the owner's instance finds it after a test desk. The instance
lock stays in the default machine folder for every instance,
never the test desk's, or a test desk runs beside the owner's
(`TestDeskSeamTests`).

**A desk tool opens only what its run owns and stops only what it
started** (#4203): `scripts/test-desk` and `fixture-desk.sh` open the
subject `scripts/desk-subject` builds under their own root (the fixture
also its own VS Code on a throwaway profile), never one of the owner's
apps or AppleScript, and stop processes by their path under that root
(`TestDeskScriptTests` ▸ `drivesNoOwnerApp`; test-desk's stop,
`ExecTestsTestDeskWindows` ▸ `silentSubjectStopped` and
`otherRootIsLeft`; fixture-desk's stop of its subjects is checked on the
device run only). Its `down` puts nothing of the owner's back while the
desk's own KiwiDesk still runs (`ExecTestsFixtureDeskDown` ▸
`putsBackOnlyOnceGone`). A KiwiDesk lies outside that root, so force one
to end only where its own `KIWIDESK_HOME` is the desk's root, never by
its path or name, which the owner's may share; the owner's is only ever
asked to quit (`ExecTestsTestDeskDown` ▸ `heldQuitIsEnded`,
`otherHomeIsLeft`).

Window geometry can be sampled without any screen-recording
grant: `CGWindowListCopyWindowInfo` returns frames for every
on-screen window, so a small poller that logs only frame
*changes* turns "does the overlay lag or wobble?" into a diff. A
ring's frame is its window's outset by `border.width`, so the two
can be compared arithmetically.
