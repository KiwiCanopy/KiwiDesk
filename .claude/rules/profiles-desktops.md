---
paths:
  - "Sources/KiwiDeskCore/Profiles/DesktopMemory.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopIdentity.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Desktops.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopEvents.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSwitchScreens.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopAreaSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SharedDesktopScreens.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ReturnedScreens.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopFocusMemory.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ShownDesktop.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRoute.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/Models/DesktopKey.swift"
---

# Profiles: Desktop keys and the active Desktop

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A Desktop is keyed by its stamp, never by its number (#1147)

Durable per-Desktop state — `profile_bindings` and the Space
memory today, with its split areas' twin `desktop_area_spaces`
(#3517), a whole Space set under #1230 — is filed under
`DesktopKey`: the identity KiwiDesk stamps into the Desktop's own
WindowServer record where it carries one, its Mission Control
number where it does not. **The number is a projection**, kept on
`DesktopBinding.desktop` so a row can be labelled and a dormant
record can say where it was last seen — and so is the screen name
beside it (`DesktopBinding.screen`, #1438), refreshed by the same
reconcile and never blanked by a reading that cannot name the
display (`DesktopBindingScreenTests` ▸
`reconcileRefreshesTheScreen`, ▸ `unnamedDisplayKeepsTheScreen`).
A remembered screen lives on the BINDING, never in a Desktop-keyed
map of its own: a dormant row exists only because a binding does,
and a map would remember screens for Desktops nothing lists and
owe its own re-key. **Never resolve a binding through it** — a lookup by number answers for whichever Desktop
holds that number now, which is the defect this section exists to
close (`DesktopBindingIdentityTests` ▸
`theNumberDoesNotCarryTheBinding`). Why the number cannot be the
key, and why `id64` cannot either, is `docs/design-decisions.md`
▸ Profiles; the persistence mechanism it rests on is
[os-private-apis-desktop-store.md](os-private-apis-desktop-store.md).

The obligations that fall on a change here:

- **Take the key from the snapshot in hand, never a second
  read** — `snapshot.key(of:)`, `space(for:)`, `currentKey(on:)`,
  or `mainCurrentKey` for the binding authority. That is #888's
  one-reading rule, and the reason a switch handler remembers the
  Desktop it LEFT as a key (`KiwiCore.lastDesktop`) rather than
  re-deriving a number in the topology it has already left.
- **Only the five ruled callers MINT** — the boot seed,
  `handleDesktopChange`, `handleMonitorChange`,
  `bind_profile_to_desktop` and `unbind_profile_from_desktop`, which
  matches a record by the number that reading's re-key refreshed
  (#4360) — all through `KiwiCore.stampedDesktopSnapshot()`; the list
  is here, so a sixth has the other five on screen. **Every other path READS**:
  do not reach `stampedDesktopSnapshot()` from a query, a
  refresh or the GUI, or a read starts writing to the
  WindowServer. Nothing scans for this — the seam guard
  (`DesktopStampSeamTests`) holds where the WRITE lives, not who
  calls it — so a new caller owes the choice deliberately.
- **The re-key rides `stampedDesktopSnapshot`**, not its callers:
  a binding must move to the stamp in the same reading that
  produced it, and a caller that forgot would leave an entry
  keyed by a number for the session with nothing to say so
  (`reconcileDesktopBindings`; `DesktopBindingIdentityTests` ▸
  `numberEntryRekeys`). It rewrites the sidecar's OWN map — never
  adopting the runtime one, which in a hybrid config also holds
  init.lua's bindings (`KiwiCore+ProfileRename`'s rule).
- **A record whose Desktop no reading can name is DORMANT, never
  pruned.** Absence is not proof: an unplugged screen's Desktops
  come back with their stamps, and one destroyed on the unplug is
  restored on the replug. Pruning on absence would delete a
  binding the user gets back in ten seconds
  (`DesktopBindingIdentityTests`).
- **A per-Desktop record here is a STORE, and which ones may
  exist is [state-and-layout-spaces.md](state-and-layout-spaces.md)'s
  ▸ "Never store which Space a window holds PER DESKTOP".** That
  rule governs `ProfilePartitioning`, the Space cursor and
  anything keyed by `DesktopKey`, all of which live in this
  directory — while its own `paths:` glob does not reach here, so
  it never loads at the seam it governs. Read it before adding a
  Desktop-keyed map; the argument is not restated here.
- **Never carry the `.number` fallback's collision into a
  PERSISTED map.** A number means nothing without saying whose
  numbering it is, so two arrangements collide on one entry;
  `virtualSpaces` accepted that while it was session-only, and
  #1230 answered it when the map became durable: the encoder
  writes `.identity` entries alone and drops the numbers, since a
  persisted wrong number never heals where an in-memory one does
  (`DesktopSpacePersistenceTests`). A further map that outlives
  the session owes the same answer — and the answer is not always
  "drop": `profileBindings` PERSISTS its `.number` entries on
  purpose, because there the number is one the USER declared and
  pins when that Desktop appears, where the Space memory's is one
  KiwiDesk inferred from a reading that had not landed yet.
- **The write is a seam** (`DesktopMemory.writeStamp`), live in
  production and pinned to a refusal by both `makeTestCore`
  twins: a fixture space id IS a real Desktop id on the host, and
  the write is one macOS persists
  (`DesktopStampSeamTests`, tests-machine.md ▸ machine touch).

## The active Desktop is the MAIN display's (#888)

A binding, profile-selection or Desktop-memory path reads the
active Desktop from its core's
**`desktopMemory.topology.activeDesktopNumber()`** — or, when it
is handling a switch and will ask more than one question, from
`desktopMemory.readDesktops()`, whose `authority` is the same
answer — never from the global `activeSpaceNumber()`.
`DesktopAuthorityRoutingTests`' `allowed` map is the one copy
of who may name the global read, and it holds exactly the
snapshot's fallback: a main display the topology cannot name
(shared mode's synthetic managed-display identifier, no
SkyLight, no display-UUID symbol), where the global number IS
the main screen's.

The two functions are the same shape, the same type and the
same answer on every single-display machine — they diverge only
under "Displays have separate Spaces" with two screens, which is
the state the rule exists for and the state a dev machine
usually is not in. That is why this is a guard rather than a
convention.

**A Desktop VERB is the counterpart, and takes the wider
list.** `focus_desktop` / `move_to_desktop(_and_follow)`
resolve a Mission Control number globally and act on the
screen that Desktop lives on, so a surface OFFERING those
verbs offers every user Desktop — `DesktopSnapshot.userDesktops`,
never `mainDisplayDesktops`, which would put a second screen's
Desktops out of reach of every surface but hand-written Lua.
The rule above is about which Desktop is AUTHORITATIVE; this is
about which Desktops are REACHABLE, and reading the first as
settling the second is the mistake this clause exists to stop —
a single-screen machine cannot tell the two lists apart.
`DesktopAuthorityTests` ▸ `userDesktopsSpanEveryScreen` holds
them against one two-screen arrangement where they differ, and
`KiwiCore.bindableDesktops(in:)` is where the list meets the
capability, which is the SWITCH's: a surface offering a move also
asks `canMoveToDesktops` and draws a bound move it cannot make
`ShortcutGap.noMoves` (#3931, `DesktopShortcutOfferTests` ▸
`movesUnavailableSaysWhy`).

**A Desktop has ONE number, and a label and a verb read it
through `DesktopSnapshot.number(of:)` (#3103).** Mission Control
counts every Desktop across screens under "Displays have
separate Spaces" (`docs/design-decisions.md`, the #2142 entry's
#3103 amendment), so a number KiwiDesk draws or speaks for a Desktop — KiwiHub's rows,
the switch plate, a Settings Desktop row — is the number a
command, a binding or a shortcut's title takes. A Desktop's place
on its own screen, `screenPlace(of:)`, is the plate's dot alone
and never a label (`DesktopNumberWiringTests` ▸
`placeIsNoLabel` holds its readers). `DesktopScreenNumberTests`
holds the labels to the Space order on one two-screen
arrangement.

The returning-focus memory that sits beside this one
(`KiwiCore+DesktopFocusMemory.swift`, #1207) is
[state-and-layout-away.md](state-and-layout-away.md)'s — keyed by the
WindowServer's own native Space id, never by a Desktop number
read here. `DesktopMemory` also carries the compositor seams the
away ledger, the heal and the shelf stand-down read through —
`readCensus` and `readWindowSpace` (#1146), `readWindowOwners`
(#4042), `readOffShown` (#2907)
and `liveSpaceIsUser` (#2937), [os-private-apis-desktop-reads.md](os-private-apis-desktop-reads.md)'s
— which `makeTestCore` pins to "no compositor"
(`DesktopCensusSeamTests` ▸ `testCorePinsEveryDoor`,
`HealStandDownSeamTests` ▸ `batchReadIsPinned`,
`ShownUserSpaceSeamTests`); a suite wanting a verdict states it on the instance.
Every Core read of a display's UUID and of whether the active Space
is a user Desktop goes through `readDisplayUUID` and
`readActiveSpaceIsUser`, which both twins pin — the UUID memoized
per process, the active Space a user Desktop unless a test pins
another answer on its own core (#3442, #4156, `SpaceReadSeamGuardTests` ▸
`displayUUIDHasOneHome`, `activeSpaceIsUserHasOneHome`). It also files each
screen's user-Space verdict for the shelf's stand-down, whose
filing obligations are [bars-visibility.md](bars-visibility.md)'s
(#2667).

Two obligations fall out for a **switch handler**. Take ONE
snapshot and answer every question from it — which Desktop is
authoritative, which displays changed, whether a display's
current Space is a user desktop, which key the Space memory
writes under — because two readings taken moments apart can
disagree about which display switched. That means **threading
the value, not re-reading the seam**: a helper the handler calls
takes the answer as a parameter (`applyDesktopBinding(desktop:)`,
`virtualSpaceTarget(for:in:)`, the emit's `mainUUID`), and the
no-argument conveniences beside them exist for callers that hold
no snapshot — a Lua/CLI verb, a config load. Nothing scans for
a helper that reads its own answer back, so each new one owes
this deliberately; three shipped without it inside the handler
this rule was written for (review round 2, 2026-08-18).

And never decide anything from a nil Desktop number: nil means a
fullscreen/system space AND "no SkyLight", the conflation
[state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)'s #670 row bans —
the fullscreen verdict is `isUser`, per display
(`DesktopSnapshot.currentSpaceIsUser(on:)`). `SecondarySwitchTests`
holds the secondary-switch decision including its nil case.

**File and move a Desktop switch per SCREEN, whichever arm runs
(#4348).** File a departure's Space from the screen the Desktop left
lives on (`departedScreen(of:in:)`), taking the active Space, which
is the focused screen's, only where no screen resolves. File every
other switched screen through `rememberSwitchedScreens` before the
profile binding, whose load may change what a screen shows, and show
its arrival through `showSwitchedScreens` after the binding and
before `activateArriving`, so the main screen's Space ends active. A
main screen in full screen stands down the profile and its own Space,
never another screen's (`DesktopSwitchScreensTests`). File and move
nothing around a returning screen (#3860), nor for a screen with no
earlier reading.

**On a shared Desktop, file and show every screen (#4423).** Gate on
`sharedDesktopKey(in:)`, never on a screen's UUID. File all screens
through the one `rememberSharedScreens`, which replaces only the live
screen count's slots, and number them through `areaSlot(_:shared:)`,
since `ScreenOrder.slot(of:)` gives identical screens one slot. Count
a whole screen's slot as in use only in shared mode, connected or
not: separate Spaces never refile one. Give a screen other than the
main one a free Space only on a Desktop never visited, and none on a
replug, which shows filed slots alone and leaves a screen that stayed
connected on a Space still laid out there. File nothing at an unplug
while a connected screen is owed its memory
(`SharedDesktopSpacesTests`, `ReplugSharedDesktopTests`).
