---
paths:
  - "Tests/**/*Fixture*.swift"
  - "Tests/**/*Fake*.swift"
  - "Tests/**/*Stub*.swift"
  - "Tests/**/*Desk.swift"
  - "Tests/**/*Rig.swift"
  - "Tests/**/*Harness*.swift"
  - "Tests/**/SourceScan*.swift"
  - "Tests/**/CensusScan*.swift"
  - "Tests/**/LogSeamDiscovery*.swift"
  - "Tests/**/OnMain*.swift"
  - "Tests/**/TestCore*.swift"
  - "Tests/**/TestModel*.swift"
  - "Tests/**/TestScratch*.swift"
  - "Tests/**/HostedSettingsFields*.swift"
  - "Tests/**/FitHost*.swift"
  - "Tests/**/LookRingProbe*.swift"
  - "Tests/**/PollUntil*.swift"
  - "Tests/**/PollBlocking*.swift"
  - "Tests/**/WorkflowSource*.swift"
  - "Tests/**/ReflectionParity*.swift"
  - "Tests/**/BuildPlistValue*.swift"
  - "Tests/**/BuildAppScript*.swift"
  - "Tests/**/SchematicPlacementPromise*.swift"
  - "Tests/**/ThemeContrast*.swift"
  - "Tests/**/MachineTouchTests*.swift"
  - "Tests/**/CensusTagTests*.swift"
  - "scripts/census-filter"
---

# Shared test helpers

Part of [tests.md](tests.md), which holds the
family's shared rules and its index.

Per-file private helpers are the convention ([tests.md](tests.md)). The
ratified exceptions are the bullets below, none with setup/teardown
coupling or assertions of their own — save the one non-vacuity check the
build-script reader keeps, named below — and all but the fake
WindowServer *stateless primitives*:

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
- *the hosted Settings fields* in `HostedSettingsFields.swift` —
  rows in an offscreen window that a test types into and asks to
  commit (#4426: `StepperRowCommitTests`,
  `SaveCommitsFocusedFieldTests`, `CommitsOnSaveOnceTests`).
  Admitted on the divergence ground: a copy that only waits for the
  focus passes "writes nothing" on a field that never listened.
  State is per instance, and its two checks are of the setup. A
  test that asks a hosted field to commit proves the focus by a
  commit, asks in the same run loop turn, proves it again after a
  pass, and starts over through `retrying` only when nothing
  answered.
- *the fit window* in `FitHost.swift` — an off-screen window for a
  suite that asks whether a view fits (#4478). Admitted on the
  divergence ground: a copy that let the content size the window
  measured four widths differently, and one that leaves the view
  filled on close has it answer the next view's model. Speed is
  the side effect: six fit suites took 69 s with the window made
  around the view, 10 ms turns and the view left filled, and 28 s
  with none of the three, green both ways (2026-12-30). State is per
  instance; it asserts nothing. A fit test makes no window around a
  view controller (`FitHostRoutingTests`).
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
  the wrong reason. `SourceScan+CatalogFiles.swift` belongs to this
  family rather than counting as a further exception — it is the *which
  files* half of the same machinery, and the named harm is identical:
  narrow the predicate in one copy and not the other and the wider copy
  silently exempts a file from a fail-open guard (#573 proved that exact
  bug with a one-file probe that passed every check). Its file
  enumeration throws on a missing root, and no caller swallows that with
  `try?` (#4006, `SourceScanSourcesTests`). A test that walks a source
  tree goes through `SourceScan.censusSources` (or `targetTrees`), the
  Core target's through its twin `CensusScan.swift`, and its suite
  carries `.tags(.census)`, so the local gate runs it beside the
  filtered suites through `scripts/census-filter`; a walk by hand names
  its file and what it walks in `CensusTagTests`' `walkers` (#4013,
  `CensusFilterScriptTests`). The twin is admitted on the OMISSION
  ground: a tree walk outside the door escapes the tag, and the PR that
  breaks it goes red only in CI. A primitive that decides what a scan
  SEES owes a whole-tree canary measured from OUTSIDE its walker —
  `SourceScanCommentTests` ▸ `nothingGoesDark` for the stripper,
  `SourceScanBlankerTests` ▸ `nothingGoesDark` for the blanker — because
  a scan handed less source than it thinks cannot red on its own (#1320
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
  `testTemporaryDirectory`, the run's private temp root, named by
  the run's pid, removed at its exit and swept by the next run
  when the process died first, and `makeScratchDefaults`, a
  `UserDefaults` held in memory. Never write or remove a real
  suite in a test: removing one per test at a run's end opens dozens of files
  at once in the user's `cfprefsd` (measured 2026-12-28), and at
  that process's limit no app on the Mac can save a setting
  (#4413). Twinned like `TestCore.swift` and admitted on its
  OMISSION ground: one test reading the user temp dir or
  minting its own defaults suite leaves litter every run, which
  once slowed the Core target 7–15× (#2518).
  Its state is per process and every name carries the pid
  (each root a random suffix too, since a build system may load
  both test modules into one process), so nothing couples one
  suite or one run to another.
  A test takes its scratch folder and defaults from it,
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
- *the bitmap differences* in `LookRingProbe+Changes.swift` — which
  pixels of two drawings differ, and by how much at most (#4478).
  Admitted on the divergence ground: it passes over equal rows, and a
  copy that passed over one row too many would let an egg stray unseen
  (`LookRingProbeChangesTests`). Stateless, no assertions.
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
