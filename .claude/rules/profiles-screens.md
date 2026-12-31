---
paths:
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+EmptyDisplayHeal.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceDisplays.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceProfileScope.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorSettle.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorChange.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+UnplugFocus.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ReturnedScreens.swift"
  - "Sources/KiwiDeskCore/Profiles/SpacePlacement.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+ScreenArea*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenPinCommands.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenAreas.swift"
---

# Profiles: screens, areas and the settle

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A screen is never left with zero spaces (#1175)

A connected screen the space→display resolution leaves empty
gets one numbered space seeded — in `StarterAllocation`'s first
layout for that screen, pinned to it so the next resolve keeps
it — by `healEmptyDisplays`. Heal, never refuse; the argument is
`docs/design-decisions.md` ▸ Profiles ▸ *A screen left with no
space is healed*. The obligations:

- **A relocation ends in the heal.** The resolve, total or
  scoped (#3578), carries it at its tail, before relocation is
  judged for the float re-anchor, so a reused seed the precedence sent to main and
  the heal sent back has not moved (`EmptyDisplayHealSeamTests`
  ▸ `healPrecedesTheReanchor` holds the order, since no unit
  fixture can observe the re-anchor); `move_space_to_display`,
  the one verb that relocates beside the resolve on purpose,
  calls it itself. A new relocation path routes through the
  resolve or calls the heal — `EmptyDisplayHealSeamTests` ▸
  `healHasTwoCallers` is the census of who may spell it.
- **The ledger names the heal's seed, and a declaration retires
  it.** `healedSpaces` is keyed by monitor fingerprint, written
  by the heal file and cleared by the #634 reset
  (`EmptyDisplayHealSeamTests` ▸ `ledgerHasTwoWriterFiles`); the
  one Space drop, `forwardWindows(of:to:)`, forgets an ended
  seed's entry through `forgetHealSeed` (`HealSeedSaveTests` ▸
  `endedSeedLeavesTheLedger`), and a reader asking whether a live Space is still the heal's takes
  the one `isStandingHealSeed` — unpinned, or pinned to its key
  and laid out there — never the ledger's values bare, which name
  a seed long gone or one the user has made theirs
  (`HealSeedSaveTests` ▸ `repinnedSeedIsSaved`,
  `movedSeedIsSaved`). A pin
  reset — a re-dock onto the live profile's own set, a config
  reload — keeps the seed's pin, since it is temporary
  ([profiles-space-temporary.md](profiles-space-temporary.md)),
  so the seed stays on its screen in its own layout
  (`EmptyDisplayHealTests` ▸ `reapplyReusesTheSeed`); the ledger's
  reuse re-pins a seed that lost its pin, a held one's included,
  rather than minting another. A Load of the live profile keeps
  it (`EmptyDisplayHealTests` ▸ `profileDoorSeeds`); a profile
  CHANGE holds it with windows and drops an empty one, and the
  heal seeds afresh (`TemporarySpaceTests` ▸ `switchHoldsIt`). And every door
  that declares it — the three apply doors (the profile, the
  composed Standard, the GUI draft) with the set they make
  authoritative, and `addToProfile`, the live-write door's add —
  calls `retireHealedSpaces(declared:)`
  (`EmptyDisplayHealSeamTests` ▸ `retireHasItsDoors` is the
  census): once declared it is the user's, and the heal seeds
  BESIDE it rather than pulling it back over their placement
  (`EmptyDisplayHealTests` ▸ `declaredSeedRetires`).
- **The seed is a temporary Space from birth (#3802).**
  `isTemporary` does not exempt it, so every #1790 obligation in
  [profiles-space-temporary.md](profiles-space-temporary.md) reaches it:
  no arrangement write takes it, a pin reset
  keeps its pin, a switch or an unplug holds it while it has
  windows, and an empty one deletes itself
  (`HealSeedTemporaryTests`). It joins a profile only by a
  deliberate act: a `save_profile` that creates the profile
  (#3807, profiles-space-temporary.md), Settings ▸ Spaces' add, or the New Screen
  Setup window's Use and Copy…, which add the seed the
  window drew (`NewScreenSetupScreen.seed`, read through the one
  `newScreenSetupScreens`) — into the file ahead of a load,
  through `addToProfile` where the profile is live. The window
  draws a seed only where the picked profile neither puts a Space
  nor declares the seed's number, so the Standard draws none.
  Later and Dismiss leave it temporary, and a profile Space the
  window's arrangement puts on its screen replaces it
  (`HealSeedNewScreenSetupTests`). Never give the seed a state of
  its own beside temporary.
- **Twins stand down.** Two screens with one fingerprint — a pair
  macOS left unnumbered (#3496) — are ones a pin cannot tell apart; the
  heal mints once for the pair and refuses to mint again for the
  twin the pin cannot reach (`EmptyDisplayHealTests` ▸
  `twinsMintOnce`) — while a seed that keeps its screen's pin
  but was moved off by hand is the user's, and that screen owes
  a fresh one (`EmptyDisplayHealTests` ▸ `movedSeedIsTheUsers`).
- **A fixture that connects two screens and gives one no space
  is asserting on a state the heal removes** — a whole-map
  emptiness assertion downstream of the resolve reads the seed
  as a phantom, so assert per key instead, as
  `SecondarySwitchTests` ▸ `secondaryNeverSelects` does since
  #1175.

## A Space is never left without a screen (#1994)

The mirror of #1175: a Space some door creates by an id nothing
declares — `focus_space`, `move_to_space`, `set_mode`, an app
rule, the restart's temporary replay — never reached the total
resolve, so it had no `spaceDisplay` entry, no chip, no
`activeSpace(on:)` and no slide. The obligations:

- **Place only the unplaced.** `placeUnplacedSpaces` assigns
  each Space with no screen through the resolve's own
  `SpacePlacement` precedence and touches no other Space — the
  scoped door the #3578 section below requires
  (`UndeclaredSpaceDisplayTests` ▸ `placementKeepsAHandMove`).
  Adding a Space empties no screen and relocates none, so it
  owes neither the heal nor the float re-anchor.
- **The net is the head of `retile()`**, beside the held and
  temporary retire, since every membership change retiles
  (`UndeclaredSpaceDisplayTests` ▸ `setModeTargetHasAChip`). A
  path that reads a new Space's screen BEFORE its own retile
  places it first: the switch ahead of `spaceSlideIntent`
  (`UndeclaredSpaceDisplayTests` ▸ `firstVisitSlides`), the one
  `followSwitch` likewise, a launch follow's rule Space included
  (`UndeclaredSpaceDisplayTests` ▸ `launchFollowSlides`), the one
  `fileMembership` ahead of the float re-anchor, and boot ahead
  of its activation — those two read `NSScreen` and the
  frontmost app, which no fixture pins, so they have no test;
  `TemporarySpaceRestartTests` ▸ `restartPlacesUnpinned` holds
  only that the replayed Space comes back placed.
- **A gate asked before the Space exists is told where it WILL
  lay out**, through `landingDisplay(of:)` — the sticky gate on
  a move to an undeclared id (`UndeclaredSpaceDisplayTests` ▸
  `stickyGateKnowsTheLanding`), so a refused move still creates
  nothing.

## A hand move holds through a door that changes no screen (#3578)

**A door that changes no screen places only the Spaces it
touched**, through `resolveSpaceDisplays(of:)` — a pin its pinned
Space, `renumber_screen` those whose pin moved or whose pinned area
came back (`ScreenPinCommandTests` ▸ `renumberKeepsAHandMove`,
`renumberBringsAnAreaBack`), a delete or a retire none, the heal
and the float re-anchor still running — or `placeUnplacedSpaces`
for a Space it created. The total `resolveSpaceDisplays()` re-places every Space
from the pins, which reverts `move_space_to_display`, so it is
for a screen change, a profile apply, a config or Settings apply,
a screen setup's claim, boot and the #634 reset, directly or
through `finishArrangementApply`, the arrangement doors' shared
tail (#4009); a new caller of either is one of those or takes
the scoped door, and joins `SpaceResolveCallerSeamTests`'
census with its reason
(`PinKeepsMovedSpaceTests` ▸ `pinOfAnotherSpaceKeepsTheMove`,
`deleteKeepsTheMove`, `retireKeepsTheMove`;
`PinKeepsMovedSpaceTests` ▸ `screenChangeReresolves` is the
control).

## A screen-count change settles before it chooses (#1612)

macOS reports an in-between screen layout on some transitions
(the Vision Pro disconnect measured on the issue), so a report
that changes the screen COUNT resolves the Spaces onto the
reported screens at once and OWES the profile choice to
`settleMonitorChange`, re-armed per report. The obligations:

- **Resolve now, decide later — and move windows once.** The
  report's own step is the resolve and the bars (the #1175 heal
  and the re-home never wait); the profile choice, the
  `monitor_change` event and the one retile belong to the settle,
  and the event's trailing retile stands down while it is owed
  (`MonitorChangeSettleTests`). A Space the in-between report
  seeded for a screen that never settled is retired there when
  empty (`retireOrphanedHealSeeds`, in the heal file per the
  ledger rule above); one with windows is temporary, so the
  settle's choice holds it.
- **Every profile apply supersedes a pending settle.**
  `apply(profile:)`, `apply(composed:)` and `handleMonitorChange`
  call `supersedeMonitorSettle()` first, which drops the owed
  choice and still fires the owed `monitor_change`, so a
  `load_profile` inside the wait is never undone when it fires
  (`MonitorChangeSettleTests` ▸ `loadInsideTheWaitStands`). A
  profile door that reaches none of the three owes the call.
- **The focus a vanished screen owes is read with the settling
  screens and paid at the settle (#3644).** The first report keeps
  the focused window and its screen in the one
  `StateCoordinator.settling` value (`noteSettling`), written and
  cleared whole; the settle asks `unplugFocusStanding` before its
  profile choice, a #3191 restore follow the choice paid outranks
  it (`SettlingReading.restoreFollowed`), and it pays through `followSwitch` in place
  of the settle's own retile (`UnplugFocusTests`). Only a
  screen-count change owes it, since a same-count swap hands the
  screen's number to a stand-in, and a twin's screen reads as
  connected while its twin is (#3496).
- **Pick no Space from a Desktop reading while a returning screen is
  unsettled (#3860).** macOS sends that reading about half a second
  ahead of the display report (traced 2026-12-11, macOS 27.2),
  while every Space still lays out on the old screens, so a pick
  there avoids the Space the user is in. Ask the one
  `desktopsRearranged(in:)` before an arm of `handleDesktopChange`
  picks, files a departure or loads a profile, and show what a
  returned screen remembers only once the Spaces are placed
  (`showReturnedScreens`, after the profile choice). Read a gone
  screen's UUID from `DesktopMemory.connectedScreens`, never from
  macOS, which names none, and have a fixture answer nil for it too.
  File the Desktops on screen only where a change is observed: boot,
  a display report that changes the screens (`noteScreens`, since an
  unplug sent no Desktop change in that trace), a Desktop switch, and
  the settle, ahead of its profile choice (`settlingReturns`). A
  profile apply never files them: a Lua hook can load a profile
  inside the switch handler, which files its own reading
  (`ScreenChangeBaselineTests`, `ReplugFocusTests`,
  `ReplugAreaTests`).
- **Ask `monitorSettlePending`, never the scheduler slot.**
- **A fixture settles inline, never skips the step.**
  `makeTestCore` pins `timings.monitorSettleDelay` to nil, which
  runs both steps with only the wait removed; a seam that
  decided at once would test a sequence production no longer
  takes.

## A merge or split of screen areas reaches every area key (#3517)

**A new map that stores an area key** — a Screen pin, or a
per-screen entry keyed as `ScreenAreaKey` writes it — **joins the
one merge rewrite, `GuiConfig.apply(_ remap:)` and its
`TilingSettings` half, in the same change**, or a merge strands its
entries on an id no split holds (ruling 22). `HeldOrigin.screen`
stays out: the split it names is the one of the arrangement its
Space left, and an id gone from that lands in area 0 (#4337,
`HeldSpaceAreaTests` ▸ `mergeElsewhereKeepsHome`). A per-area bar value
**joins the one split copy, `GuiConfig.apply(_ copy:)`, too**, or a
split moves the bar off the half it mints.
`ScreenAreaRemapParityTests` and `ScreenAreaSplitCopyParityTests`
red a String-typed map in `GuiConfig` that is neither handled nor
classified with its reason; the first's header states what the
scan cannot see.

**A verb that writes `display_areas` while `init.lua` runs records
it in `KiwiCore.luaAreaSplits` (#3573)**, as `set_display_areas`
and `set_display_area_name` do, and stores a split only through
`storeShares`, by screen number (#3647). The load's tail makes whole, once, after the profile
re-apply, each screen the last load split and this one does not
name; a write the ledger never saw stays split across every
reload (`LuaAreaSplitReloadTests`). A load that holds a split for
the first screen report settles only once the drain stored it,
and a held write of a load whose settings the profile re-apply
replaced is dropped (#3640, `BootDisplayAreaTests` ▸
`heldSplitDefersTheSettle`, `replacedLoadDropsItsHeldCalls`).
