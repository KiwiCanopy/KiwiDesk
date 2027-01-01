---
description: Launch a scratch KiwiDesk bundle against the in-repo test desk (Tests/KiwiDeskCoreTests/TestDesk) instead of the owner's ~/.config/KiwiDesk, drive it through its own CLI socket, and put the owner's instance back. Use when an implementation or a device check needs a running instance on a known config — six Spaces, one layout each — and whenever a fixture format bump reds TestDeskFixtureTests.
argument-hint: "[up <bundle.app> | windows <n> | cli <args> | down | sizes | regen]"
---

The test desk is a config folder and a machine folder checked into
the repo (`Tests/KiwiDeskCoreTests/TestDesk`) and the `KIWIDESK_HOME` QA lever
(#3121). With `KIWIDESK_HOME=<root>` set, a KiwiDesk process reads
`<root>/config` as its config folder and `<root>/machine` as its
machine folder, so the socket, the snapshots and the migration
copies are the desk's own. It also keeps the defaults in the
`com.kiwicanopy.kiwidesk.testdesk` suite, and it refuses the
service, the login item and the updater. It writes nothing of the
owner's config and settings. What it shares is machine-wide by
nature: the instance lock, so a test desk and a normal instance
never run together, and the records of the `hidutil` remap, the
KiwiVision appearance debt and the Desktop shortcuts owed turning
off, which only one instance owns at a time.

## What the desk holds

- `gui.json`: Spaces 1–6, BSP · Scrolling · Stack · Monocle · Grid ·
  Floating, and the default shortcuts.
- `profiles/Test.json` and `profiles/Test Dual.json`: the one-screen
  and two-screen defaults. Neither names a real screen, so each
  loads as its screen count's default on any host. A two-screen
  check adds a virtual screen with the `extra-screen` skill.
- `init.lua`, which declares nothing, so `gui.json` owns the desk.
- `machine/machine.json`, which names those two defaults and nothing
  else; without it no profile loads on its own and the desk boots
  into the Standard Spaces (#3648). Never add a Desktop memory or a
  `bindings.json`: both are keyed by stamps only one Mac minted.

## Drive it

1. Build a scratch bundle (`scripts/build-app.sh --output <scratch>`),
   never the bare release binary (tests-device-checks.md ▸ device
   eyeball).
2. `scripts/test-desk up <scratch>/KiwiDesk.app`; the bundle must
   be named `KiwiDesk.app`. It copies the fixture to
   `/tmp/kd-desk-<uid>`, or to `--root <dir>`, which keeps the socket
   path under `sun_path`'s 104 bytes. It stops the running KiwiDesk by its own
   bundle path, seeds the defaults suite past the first-run tour, and
   opens the bundle with the variable set. It returns once the
   instance answers `get_state`.
3. `scripts/test-desk windows 3` opens three windows of the desk's
   own subject app in the Space on screen. The first call builds the
   subject from `scripts/desk-subject.swift` into the root, so it is
   deleted with the desk. Each call starts one new subject process,
   so `windows 1` three times gives three processes of one app. It
   records each window's number in the desk's state file and fails,
   naming them, when the desk does not track every one. `windows`
   never opens one of the owner's apps (#4203). Run it on an empty
   macOS Desktop.
4. `scripts/test-desk cli <command>` runs any CLI verb on the desk's
   socket, through the CLI of the KiwiDesk running on the root. A
   bare `KiwiDesk <command>` without the variable talks to the
   owner's socket.
5. `scripts/test-desk down` quits every KiwiDesk on the root and
   every subject started from it, a `windows` that failed halfway
   included, and nothing else (#4203). An instance that does not quit
   within 10 s is ended by its process id, which gathers no parked
   window: one more reason for the empty Desktop. `down` then deletes
   the root and the defaults suite and reopens the KiwiDesk that was
   running. When that one does not stay up it exits non-zero with
   "open it by hand": open the owner's bundle yourself before going on
   (#4029). When it says "still on the test desk", nothing was
   deleted or reopened: stay on the test Desktop and run it again.

A quit drops every size the owner set by hand. `up` records the sizes
of their Scrolling Spaces, on every Desktop, before it stops their
KiwiDesk, and `down` gives them back once it runs again, one resize a
Space: it shows each of those Spaces and Desktops for a moment, then
puts back the Desktop and Space each screen showed. At the first input
it stops where it is, and with a full-screen app in front it does not
start. When it says "sizes still owed", run
`scripts/test-desk sizes` once nobody is at the Mac; the next `up`
within half a day keeps them owed. A run with several `up`s passes
`down --more` for each but the last, so the sizes come back once.
Sizes set by hand in another layout, or in a Space with fewer than two
tiled windows (a floating one does not count), are not recorded: note
them yourself. When the sizes cannot be recorded, `up` quits nothing
and says why; `KIWIDESK_LOSE_SIZES=1` before the command goes on
without them, which the owner decides.

KiwiDesk 6.3.0 to 6.4.0 leave Control held after `focus_desktop`
(#4522). `up`, `down` and `cli focus_desktop` let go of it, `up` and
`down` only after two seconds without input. After a `focus_desktop`
sent straight to the owner's KiwiDesk, run `scripts/desk-io release`,
never with somebody at the Mac.

To swap a rebuilt bundle in mid-run, quit the desk's instance and
run `open --env KIWIDESK_HOME=<root> <bundle>`, with `<root>`
spelled as `up` printed it (or without its `/private`): `down` finds
the instance by that value, and `cli` runs that instance's own CLI
(#4173).

`up` swaps the owner's running app for the test desk
(`MachineLocation.lockPath` says why the two never run together): run it only where the owner's
desk may be interrupted, and never during the owner's own sitting.

Change the copy, never the fixture: a check that needs Lua appends
to `<root>/config/init.lua` and reloads.

## When the fixture falls behind

`TestDeskFixtureTests` writes the desk through the real stores and
compares the bytes with the checked-in files. A `currentFormat` bump
or a new default reds it. Run `scripts/test-desk regen`, read the
diff, and commit the regenerated files with the change that moved
them. Never hand-edit a fixture file. The values live in
`Tests/KiwiDeskCoreTests/TestDeskFixture.swift`.

Older bundles: the [measure-work](../measure-work/SKILL.md) skill.
