---
paths:
  - "Tests/**/TestCore*.swift"
  - "Tests/**/TestModel*.swift"
  - "Tests/**/MachineTouchTests*.swift"
  - "Tests/**/*Tripwire*.swift"
  - "Tests/**/StatusItemSeamGuard*.swift"
  - "Tests/**/MouseButtonSeam*.swift"
  - "Tests/**/LiveAppList*.swift"
  - "Tests/**/LoginItemSeam*.swift"
  - "Tests/**/UpdaterSeamGuard*.swift"
  - "Tests/**/LogSeam*.swift"
  - "Tests/**/CoreInitPath*.swift"
  - "Tests/**/KeyWindowStreamPinTests*.swift"
  - "Tests/**/ScreenListSeam*.swift"
  - "Tests/**/DrawnMenuBarsWiring*.swift"
  - "Tests/**/ExecTests*.swift"
  - "Tests/**/*NameFitTests*.swift"
  - "Tests/**/PrivatePathSelfTestTests*.swift"
  - "Tests/**/WakeSessionPresenceWiringTests*.swift"
  - "Tests/**/InPlaceRestartTests*.swift"
  - "Tests/**/ScrollGesturesTests*.swift"
  - "Tests/**/FirstRunSeedTests*.swift"
  - "Tests/**/SparkleKeyDerivationTests*.swift"
---

# What a test may touch on the machine

Part of [tests.md](tests.md), which holds the
family's shared rules and its index.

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
