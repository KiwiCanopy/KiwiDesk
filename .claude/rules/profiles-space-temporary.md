---
paths:
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+TemporarySpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileResolution.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceShortcutDrop.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileCapture.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveAway.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NewLineup.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NewSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SetMode.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TemporarySpaceStep.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Restore.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceMint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WakeFocus.swift"
  - "Sources/KiwiDeskCore/Config/DefaultKeybindings+Digits.swift"
  - "Sources/KiwiDeskCore/Models/SpaceID+NextFree.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Temporary.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+TenthSpaceRestore.swift"
---

# Profiles: temporary Spaces

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index. What a switch does to one with windows is
[profiles-space-holds.md](profiles-space-holds.md)'s.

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
- **A command makes its Space through `ensureCommandSpace`**, which
  gives it `set_new_space_mode`'s layout, or the one the command says
  (#4530); never through `ensureSpace` (`CommandSpaceSeamTests`). A
  door that files a window by the user's act calls it ahead of the
  filing, whose add would make the Space in BSP
  (`NewSpaceModeTests`).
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
  its filings, sizes, pocket places, flips and tiling toggles. Every
  replay of a snapshot under another arrangement — a boot, a login's
  late match — takes it through `partingChanceMatches` first, and a
  wake or an unlock replays none there at all (#4613)
  (`TemporarySpaceNameTests` ▸ `shownItStaysShown`,
  `hiddenWindowStaysApart`, `bootIntoAnother`, `loginStaysApart`,
  `unlockStaysApart`, `unlockUnderAnotherProfile`). A held `T` name
  moves only when claimed, to the lowest free `T` name
  (`HeldSpaceOrderTests` ▸ `temporaryNamingWalk`,
  `TemporarySpaceNameTests` ▸ `intoAnOwnT1AndBack`). Neither digit
  path gives a `T` name a digit, kept or temporary, or counts its
  place (`DigitTopUpActionTests` ▸ `temporaryNames`).
- **`⌃⌥0` goes through them, so no default row gives a Space the
  digit `0` (#4530).** A row that already holds it stays, and the base
  switch still knows it through `tenthSpaceRows`. `digitCapacity`
  stays ten, since the Desktop rows and the starter budget count by
  it. Restore Defaults takes the key and names the Space that loses it
  (`RestoreTenthSpaceTests`, `TemporarySpaceSeedTests`,
  `DefaultKeybindingsTests` ▸ `spacesCapped`, `topUpCapsAtNine`).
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
