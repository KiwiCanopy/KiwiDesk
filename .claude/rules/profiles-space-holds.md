---
paths:
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+TemporarySpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+RestoreFollow.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceShortcutDrop.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileCapture.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveAway.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveWindow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDeclaredIn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceMint.swift"
---

# Profiles: held and temporary Spaces

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A switch holds what it does not name (#1507, #1790)

A switch — any apply that changes the live arrangement — carries
each live Space the incoming arrangement does not declare by name,
and that still holds windows, as a **held** Space rather than
letting the prune forward it; the argument is
`docs/design-decisions.md` ▸ Profiles ▸ *An unplugged screen's
Spaces are held, not forwarded* and *Every switch holds what the
incoming arrangement does not name*. The obligations:

- **The hold's machinery has one home.** Holding, reclaiming,
  re-filing, retiring and ending live in the `KiwiCore+HeldSpace*`
  files — `KiwiCore+HeldSpaceOrder.swift` holds the naming walk
  and the batch's placement, `KiwiCore+HeldSpaceReads.swift` the
  read-only predicates and captured views, and
  `KiwiCore+HeldSpaceBoot.swift` the restart's plan (#1646),
  `KiwiCore+HeldSpaceFocus.swift` the focus trackers a move keeps,
  `KiwiCore+HeldSpaceRow.swift` a renumbered row's return (#4422),
  `KiwiCore+HeldSpaceDoors.swift` the apply doors' and the no-apply
  arms' calls into the hold, and none of them writes a hold; write
  `StateCoordinator.heldSpaces` in `KiwiCore+HeldSpaces.swift`
  alone, and add a new way into or out of a hold there — a caller
  elsewhere calls it, as the #634 reset
  (`forgetHeldSpaces`) and `delete_space` (`endHold`) do
  (`HeldSpaceTests` ▸ `deleteEndsHold`). Nothing scans for a
  second writer; review is the check.
- **End a hold by going home, by emptying, or by the reset —
  never by a Load.** A Load is the user trying an arrangement,
  the case the hold exists for, so no apply door forgets holds;
  its prune keeps every held Space and drops the empty undeclared
  ones (`SwitchHoldTests` ▸ `loadEndsOnlyEmptyHolds`).
  `delete_space` ends one because it forwards its windows first,
  and the bar's Delete never reaches one: `spaceIsDeletable`
  refuses a held Space.
- **Hold on every SWITCHING apply, whatever its cause, for the
  screen a Space LIVED on.** Both apply doors hold through
  `holdDepartingSpaces` when the arrangement changes — a Load, a
  Desktop binding, a monitor change, a composed Standard — through
  the one `holdAndPrune`, and never on a re-apply. A Space on a
  connected screen is held only through the one `holdsUnnamed`:
  the incoming arrangement does not name it, and it is temporary
  or the outgoing arrangement declared it — a heal
  seed is
  temporary and held (#3802); an `init.lua` Space is forwarded
  instead, since the next load re-creates it empty from `init.lua`
  (`SwitchHoldTests` ▸ `loadHoldsAndReturns`, `SwitchHoldTests` ▸
  `emptyUnnamedDrops`, `SwitchHoldTests` ▸ `standardHoldsLeftovers`,
  `SwitchHoldTests` ▸ `undeclaredSpaceIsForwarded`). Ask whether a
  screen is connected through `ScreenAreaKey.isConnected` alone,
  in Core and in Settings: a pin and `HeldOrigin.screen` are area keys (#4337,
  `HeldSpaceAreaTests`). The screen is its pin, else
  `StateCoordinator.settlingScreens` — recorded by the event arm
  at the first report of a screen-count change, before that
  report's resolve moves an unpinned Space, and cleared by the
  settle and by `supersedeMonitorSettle` — else the screen it lays
  out on now, so an unpinned Space is held too (`HeldSpaceTests` ▸
  `unpinnedSpaceIsHeld`). The hold runs ahead of the prune and of
  any pin adoption, while `spacePins`, the icons and
  `liveArrangement` are still the departing arrangement's
  (`HeldSpaceTests` ▸ `unplugHolds`, `HeldSpaceTests` ▸
  `heldIconIsTheDepartingOne`, `SwitchHoldTests` ▸
  `standardHoldsTheGoneScreen`); a door tops up the digit rows
  only for a hold it renumbered, since the top-up writes
  `gui.json` (`SwitchHoldTests` ▸ `unrenumberedHoldWritesNoRow`).
  Which apply switches is `recordOutgoingPartitioning`'s answer,
  which both doors read, and a new apply door owes the same hold.
- **A held id is never a declared one.** Every door that makes a
  Space set authoritative — `apply(profile:)`,
  `apply(composed:)`, `returnHeldSpacesWithoutApply` — calls
  `reclaimHeldNames` FIRST, which moves a held Space the set
  declares to a fresh number unless it is about to go home under
  that very name (`HeldSpaceTests` ▸
  `claimedHeldNumberIsReclaimed`); a new such door owes the call.
- **A hold and a reclaim keep the held Spaces' order (#1664).**
  Both walk in bar order — never over the `heldSpaces`
  dictionary, whose order is the hash's — the hold naming through
  the one `KiwiCore.orderedHeldNames`, and both place the batch
  with
  `placeHeldBatchLast`, which a named Space kept behind a
  renumbered one needs (`HeldSpaceOrderTests` ▸
  `holdKeepsTheOrder`, `HeldSpaceOrderTests` ▸
  `reclaimKeepsTheOrder`, `HeldSpaceOrderTests` ▸
  `namedSpaceFollowsTheBatch`). Only the hold renumbers for the
  order, where the prune drops the old numbers; a reclaim
  renumbers a declared id alone, since nothing there would drop
  an undeclared one — and the Space drop has one home
  (`SpaceForwardingSeamTests` ▸ `removeSpaceHasOneHome`), so a
  reclaim that renumbers more routes through
  `forwardWindows(of:to:)`, never a retire beside it.
- **The `T` in a name never says the Space is temporary (#4530).**
  A kept one keeps its name and a temporary one may be a number, so
  ask `isTemporary`. `temporarySeriesNumber` picks a series alone: a
  mint, a held name that moves, the bar's cut, and through
  `isChanceMatch` a temporary Space that must not join its namesake.
  Each apply door renames that Space first, through
  `temporariesParted`, ahead of every incoming write, so the hold
  meets no namesake and a shown one stays shown, sparing the memory
  of the Desktops bound to another profile, whose T1 is its own
  (`TemporarySpaceDesktopTests`); a `T` Space that ends unheld ends
  its filings, sizes, pocket places, flips and tiling toggles. Every replay of a snapshot — a boot, a
  login's late match, an unlock — takes it through
  `partingChanceMatches` first (`TemporarySpaceNameTests` ▸
  `shownItStaysShown`, `hiddenWindowStaysApart`, `bootIntoAnother`,
  `loginStaysApart`, `unlockStaysApart`). A held `T` name
  moves only when claimed, to the lowest free `T` name
  (`HeldSpaceOrderTests` ▸ `temporaryNamingWalk`,
  `TemporarySpaceNameTests` ▸ `intoAnOwnT1AndBack`). Neither digit
  path gives a `T` name a digit, kept or temporary, or counts its
  place (`DigitTopUpActionTests` ▸ `temporaryNames`).
- **A renumber takes `SpaceID.renamed(_:past:)`, which is
  `SpaceID.nextNumber(past:)` for all but a `T` name, over every live
  id, never `smallestFreeNumber(among:)` and never the declared
  set alone.** A Space the prune is about to drop still exists,
  and numbering into it merges. `HeldSpaceTests` ▸ `unplugHolds`
  and `HeldSpaceTests` ▸ `claimedHeldNumberIsReclaimed` pin
  renumbers, but on fixtures whose live set has no gap, where the
  rules agree — a swap between them is review's to refuse.
- **A minted Space avoids every name (#1790).** The empty-display
  heal's seed takes a number from the one
  `KiwiCore.mintedSpaceNumber`, and New Space and `new_lineup` a `T`
  name from `KiwiCore.mintedTemporaryName` (#4530), over one
  taken set, which is every live id, every Space a remembered window
  will come back to, every declaration a later apply re-creates
  and every number the heal's ledger names; a minting path beside
  it would file a returning window into its new Space, be
  re-declared over or read as a seed
  (`SpaceChipLifecycleRowsTests` ▸ `newSpace`,
  `HealSeedSaveTests` ▸ `mintSkipsTheLedger`). A new Space in the
  Settings draft takes its number from
  `KiwiCore.freeSpaceNumbers`, which adds the draft's names, the
  deleted ones included, and for a live draft the whole mint set;
  only a stored profile's draft passes `live: false` (#4152,
  `NewSpaceNumberTests` ▸ `liveAvoidsTheMints`, `LineupAddTests` ▸
  `skipsTheDeleted`, `LineupAddTests` ▸ `storedDraftIsItsOwn`).
  And "this Space holds nothing" is the one `spaceHoldsNothing`,
  which the held retire and the chip's Delete both ask
  (`SpaceChipLifecycleRowsTests` ▸ `hiddenWindowHolds`). "Every
  Space a remembered window will come back to" is the one
  `KiwiCore.returningSpaces` property, which leaves a closed
  window out (#4017, `ReturningSpacesTests`,
  `ReturningSpacesSeamTests`).
- **A held Space goes home only into the arrangement it left.**
  `returnsHome` asks for its screen back, the incoming
  arrangement equal to `HeldOrigin.arrangement` (#1230:
  arrangements never merge by name) and that arrangement
  declaring the origin name; otherwise it stays held, pinned to
  its screen (`HeldSpaceTests` ▸ `replugRefiles`,
  `HeldSpaceTests` ▸ `refileOnlyIntoTheOrigin`). It takes the
  returning profile's mode, and a renumbered one's row lands whole
  behind its origin's windows (#4422, `HeldSpaceRowHomeTests`). Both apply
  doors call `refileHeldSpaces` after their pins, and the
  monitor-change arms that keep the live profile (`.exact`,
  `.countDefault`) run no apply and call
  `returnHeldSpacesWithoutApply` instead; the Lua-owned `.none`
  arm only places Spaces and returns nothing, by ruling. A new
  door owes the call. The composed door and the no-apply arms
  have no clause.
- **A switching apply's #1230 restore places a remembered window
  even out of a held Space (#1790, reversing #1728).** The hold
  keeps only what the incoming arrangement never saw, and a held
  Space the restore empties retires at the next retile
  (`HeldSpaceRestoreTests` ▸ `memoryPlacesRememberedWindows`,
  `HeldSpaceRestoreTests` ▸ `replugRestoresFromMemory`). A path a
  switching apply runs that moves windows across Spaces exempts a
  held Space's members only through `bringsRowHome` (#4422).
- **A restore that empties the active Space of its focus is
  followed (#3191).** `restorePartitioning` returns the
  `RestoreFollow` it owes, and each apply door hands it to the
  one `retileFollowing` IN PLACE of its own retile: the landing
  Space is activated ahead of the door's pass, never after it,
  which would park the moved window for a switch to bring back
  (the launch follow's #1599 rule) — re-judged there, since the
  mode loop, the pins and `refileHeldSpaces` ran since the
  restore — and pays it through `followSwitch`, never a copy of
  its steps. A bound Desktop switch's apply (`.event`) follows
  nothing, its handler activating the arriving Space itself
  (`RestoreFollowTests`). A new apply door that restores owes the
  same hand-off, and the result is never discarded.
- **Retire at the head of `retile()`.** `retireEmptiedHeldSpaces`
  runs there because a membership change retiles; a path that
  empties a held Space without a retile owes the call
  (`HeldSpaceTests` ▸ `emptiedRetires`, which empties it of a
  live member; `HeldSpaceMemoryTests` ▸
  `holdCarriesTheHiddenWindow` keeps one held by a hidden window
  alone — the away clause has no test). The retire's remembered
  clause only KEEPS a hold: begin a hold only for a Space with live
  or up-away members, since a remembered-only Space may hold
  nothing but a stale `.restored` filing and would sit empty in
  the bar (`HeldSpaceMemoryTests` ▸ `rememberedOnlySpaceIsNotHeld`).
- **A renumber carries every remembered window (#1669), and the
  row's columns and shares (#4338, `HeldSpaceTrackTests`).**
  `moveMembers` re-points each `rememberedSpaces` entry naming the
  old id through `renameRememberedSpace` — up or not, a hidden
  app's included — keeping the kind, the #1207 rank and the break
  provenance, never through `refileAway`, which spends the rank on
  a one-window move; and both renumbers count remembered ids as
  taken, so the new number names no remembered row
  (`HeldSpaceMemoryTests` ▸ `holdCarriesTheHiddenWindow`, its
  `reclaimCarriesTheHiddenWindow`, `upAwayWindowKeepsItsRank`,
  `renumberSkipsARememberedNumber` and
  `reclaimSkipsARememberedNumber`).
- **A hold crosses a restart in every snapshot, and boot holds
  it again ahead of the replay (#1646).** The record rides its own
  `SpaceRecord.held` — the origin and the windows it holds that
  are not members — which `StateCoordinator.snapshot()` and the
  in-place capture write, so a quit, the crash autosave and an
  in-place restart all carry it (`HeldSpaceRestartTests` ▸
  `everyCaptureCarriesHolds`); a capture that rebuilds a record
  passes it on. Its keys are a stored cross-version shape
  (state-and-layout-snapshots.md; `HeldSpaceRestartRecordTests` ▸
  `storedKeysArePinned`), decoded on its own
  (`HeldSpaceRestartRecordTests` ▸
  `unreadableRecordCostsOnlyItself`). `arrangeBootDesk` runs
  `restoreHeldSpaces` BEFORE `restore` — the one Space a restore
  creates, through `restoreHolds` — and `settleHeldSpacesAtBoot`
  after it, which re-files through `refileHeldSpaces` like a
  reconnect and, with no arrangement live, pins nothing, as the
  `.none` arm (`HeldSpaceRestartTests` ▸ `plainRestartKeepsHolds`,
  `HeldSpaceRestartTests` ▸ `bootDockedRefiles`,
  `HeldSpaceRestartRecordTests` ▸ `noArrangementKeepsTheHold`,
  `HeldSpaceRestartRecordTests` ▸ `standardBootPinsTheHold`,
  `InPlaceRestartNoMotionTests` ▸ `heldSpace`,
  `HeldSpaceBootWiringTests`). The boot renumber is the reclaim's
  rule on a record, spared by the one `goesHomeInPlace`: a held id
  a declared, live or RECORDED Space takes moves past all of them,
  since a recorded one would merge two records' windows
  (`HeldSpaceRestartTests` ▸ `declaredHeldIDIsRenumbered`,
  `HeldSpaceRestartTests` ▸ `renumberSkipsRecordedNumbers`,
  `HeldSpaceRestartTests` ▸ `ownNameGoesHome`). Nothing drops a
  hold at the replay: its unscanned windows are remembered there,
  and `retireGoneRestoredFilings`, AFTER the away seed, drops only
  the filings — in any Space, held or not, since a stale one
  greys a Space's Delete for good (#1790,
  `HeldSpaceRestartJudgeTests` ▸ `goneFilingFreesAPlainSpace`) —
  the per-window `readWindowSpace` reads as `.gone`,
  leaving the end to the retire — never the Desktop census,
  which lists user Desktops alone. Measured 2026-09-28 on macOS
  27.0 (`SLSCopySpacesForWindows`, selector 0x7): a hidden app's
  window and a minimized one read hosted, a closed one reads no
  Space; that away, fullscreen and still-launching windows read
  hosted is reasoned, not measured (`HeldSpaceRestartJudgeTests` ▸
  `hiddenMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `awayMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `lateMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `fullscreenMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `goneWindowsRetireAfterBoot`). An unanswered read marks that
  filing in `unjudgedFilings`, and the snapshot does not carry a
  marked filing again, so a closed window holds a Space across
  one restart at most — a filing the judge never read, a later
  hold's included, still rides (`HeldSpaceRestartJudgeTests` ▸
  `unjudgedFilingIsNotCarriedAgain`). A return that is not in
  place re-points EVERY window remembered in the held Space —
  not only the away ledger's — at the origin, or an arrival
  re-creates the retired id as an ordinary Space a save captures
  (`HeldSpaceRestartJudgeTests` ▸
  `homeReturnRepointsTheHiddenWindow`; a live replug into a saved
  profile is re-filed by #1230's record as well, and one into a
  Standard has no clause). Those re-pointed windows return
  UNORDERED: `refileAway` drops the slot rank, since a rank means
  something only in the Space it was taken in and two Spaces'
  rank families must not merge (`renameRememberedSpace`, #1669).
  A snapshot records the arrangement it was captured under
  (`StateSnapshot.arrangement`), and a replay under ANOTHER leaves
  the modes of the Spaces the live one declares: a record's mode
  was the other arrangement's Space of that name, the #1230 merge
  in a single field (`HeldSpaceRestartTests` ▸
  `foreignSnapshotKeepsDeclaredModes`); under the same one a
  runtime mode still survives (#633, `HeldSpaceRestartTests` ▸
  `sameArrangementReplaysModes`).
  `livingRememberedSpace` keeps not gating a `.restored` target
  by ruling (#1010): the replay files before Spaces exist. The
  #634 discard deletes the files and keeps the live holds
  (`HeldSpaceRestartRecordTests` ▸ `tierOneKeepsLiveHolds`).
- **A reload leaves a held Space's mode alone.**
  `resetDeclarativeState` skips it, since no config redeclares it
  (`HeldSpaceTests` ▸ `reloadKeepsHeldMode`); the same holds for
  any other mode reset that walks the live Spaces.
- **An arrangement WRITE reads `capturedSpaces` and
  `capturedPins`, never `state.workspaces.allSpaces` or
  `spacePins`.** A write recording which Spaces exist, what they
  hold, their modes or their pins — `save_profile` through
  `liveCapture` (which also drops a caller's modes for a
  Space it did not capture), the #1230 record, the sidecar
  mirror, the Settings draft (`overlayLiveProfileState`),
  `guiConfigSeed`, a Settings Save's live net and its modes —
  must not capture a held Space, and a new capture site owes the
  same routing (`HeldSpaceTests` ▸ `captureExcludesHeld`,
  `HeldSpaceTests` ▸ `draftExcludesHeld`, `HeldSpaceTests` ▸
  `keepDropsHeldPins`). The Settings Save's own prune keeps held
  Spaces it never listed (`HeldSpaceTests` ▸
  `settingsSaveKeepsHeld`). `CapturedSpacesCensusTests` is the
  census: it counts every `workspaces.allSpaces` read in Core's
  `Profiles/`, the `App/KiwiCore+Gui*` files and
  `Sources/KiwiDesk/Settings` against a reasoned register, so a
  new reader there reds until it is classified — and it cannot
  see a capture site outside those roots, nor one that reads
  `spacePins` raw. `topUpDigitShortcuts` reads `allSpaces` by
  ruling: it writes a chord, not an arrangement, and a held
  Space's chord is how it stays reachable.

## A Space made on the fly is temporary (#1790)

A live Space that no source declares is **temporary** until it is
added to the profile; the argument is `docs/design-decisions.md` ▸
Profiles ▸ *A Space made on the fly is temporary until you put it
in the profile*. The obligations:

- **Derive it; never store it.** `isTemporary` is the one answer:
  an arrangement is live, and the Space is live, declared by no
  profile, Standard or `init.lua`, not held, and not the
  placeholder — a heal seed is one (#3802). A stored mark let a Space be
  declared AND temporary, and missed every way of making a Space
  it was not hooked into; a derived answer has no third state to
  fall into. What a temporary Space owns beside it is the
  `temporaryArmed` ledger, whose writers
  `TemporaryLedgerSeamTests` counts (`TemporarySpaceTests` ▸
  `commandsMakeTemporary`, `declarationEndsIt`).
- **No arrangement write takes it.** `capturedSpaces` and
  `capturedPins(alsoOf:)` leave it out beside held Spaces; the
  whole-live snapshot takes every one through the one
  `declaredTemporaries(modes:name:)`, and a draft commit the ones
  its draft lists, which it is about to declare, through
  `draftCapture`; the first alone decides that
  a whole-live save over a file `ProfileManager.hasFile(named:)`
  finds, readable or not, leaves the standing heal seeds out
  (#3807, `HealSeedSaveTests`); a pin reset an apply or a Save
  makes keeps its pin through
  `keepingPins` (`TemporarySpaceTests` ▸
  `invisibleToArrangementWrites`, `draftCommitWritesItsSpace`).
- **A switch holds it; a config load never touches it.** Each
  apply door reads the live temporary Spaces and whether the
  arrangement changes BEFORE it makes anything live; on a switch
  the hold takes one with windows and the prune drops an empty
  one, and otherwise the prune keeps them all. A number the
  incoming arrangement declares is that arrangement's. A new
  apply door owes the same pair (`TemporarySpaceTests` ▸
  `switchHoldsIt`, `TemporarySpaceTests` ▸
  `standardSwitchHolds`, `TemporarySpaceTests` ▸
  `incomingDeclarationSurvives`).
- **An unplug holds it even where nothing switches (#3802).**
  The monitor-change arms that keep the live profile run no
  apply, so `returnHeldSpacesWithoutApply` first holds each
  temporary Space with windows whose screen is gone, through
  `holdDepartingSpaces`' `goneOnly`, never one on a connected
  screen (`HealSeedTemporaryTests` ▸
  `unplugHoldsAndReplugReturns`).
- **A hold carries it home temporary.** `HeldOrigin.temporary`
  rides the hold and `returnsHome` sends it home without a
  declaration (`TemporarySpaceRestartTests` ▸
  `unplugHoldsAndReturns`).
- **Every snapshot carries it with its pin, and boot re-creates
  it ahead of the replay only under the arrangement it was taken
  in** — the other Space a restore creates (#633), through
  `restoreTemporarySpaces`; `sessionSnapshot` fills the record,
  since only Core can say what is temporary
  (`TemporarySpaceRestartTests`).
- **It deletes itself at the head of `retile()`**, armed once it
  has held anything or a screen has shown it, while no screen
  shows it and never a screen's last Space
  (`TemporarySpaceTests` ▸ `autoDelete`). A visit arms it so an
  empty Space `focus_space` made goes once left, and a New Space
  nobody has visited waits for its first (#1994,
  `TemporarySpaceTests` ▸ `visitedEmptyGoes`).
- **It stays where it was made, and nothing sorts it (#4530,
  amending #1994).** One made next to a Space goes through
  `makeSpace(beside:)`; one a command makes by naming its id goes last
  ahead of the held ones: its door ends on `placeNewSpace` or calls
  `keepHeldLast` (`SpaceOrderDoorsTests` ▸ `madeByAnyVerb`,
  `NewSpacePlaceTests`,
  `TemporarySpaceTests` ▸ `numberedOnesStandLast`).
- **The live-write door keeps the adoption record with its write,
  and no other write does.** `ProfileManager.redeclare`, called by
  `writeThroughLiveProfile` alone, re-adopts the file the door
  wrote, so a Space added stops being temporary in the same step;
  every other write of the live profile leaves the declared Spaces
  to the next apply, which judges a Space the file dropped against
  what was declared — re-adopting there turned a removed Space
  temporary instead of deleting it. The door announces only after
  live has settled (`TemporarySpaceScopeTests`).
- **Its shortcuts go with it, and a held Space's with its hold
  (#1827).** Owe the drop where the Space ENDS, never by diffing
  Space ids between passes — a hold outlives its workspace, and a
  freed number is minted again: the one Space drop,
  `forwardWindows(of:to:)`, owes a temporary or held Space's
  through `oweShortcutDropIfLiveOnly`, and a held go-home arm that
  clears the hold first owes it by hand (`SpaceDropHookNeedleTests`
  pins both). `payOwedShortcutDrops`, after the retires at the
  head of `retile()`, takes every binding naming an owed Space out
  of the base layers and every profile override, unless an
  arrangement declares it — that binding is #92's to keep — and an
  owed number stays taken until then (`mintedSpaceNumber`, the
  hold's renumbers). It writes through `dropShortcuts(naming:)`,
  which re-registers the keys and tells an open draft of ANY target
  through `onShortcutsDropped`, never the live-profile door
  (`SpaceShortcutDropTests`, `SpaceShortcutDropOwedTests`,
  `LiveOnlyShortcutRowsTests`, `LayerRowWriterCensusTests`). A
  binding is a shortcut row or a gesture run alike: owe, drop and
  draft adoption each take both, the gesture through
  `LayerGestures.removingRuns`, which leaves it dead rather than
  letting a seed or the base answer (#3870,
  `SpaceGestureDropTests`).
