---
paths:
  - "Sources/KiwiDeskCore/Config/Lineup*.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+Lineups.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+ScreenArea*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Lineup*.swift"
  - "Sources/KiwiDeskCore/Commands/LineupReading.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NewLineup.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+LineupProfileScope.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+Spaces.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile+Spaces.swift"
  - "Sources/KiwiDeskCore/Config/LiveProfileEdit*.swift"
  - "Sources/KiwiDeskCore/Config/KeptLeaves.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ArrangementCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorSetForget.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenAreas.swift"
---

# Profiles: lineup cells

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A writer of a Space or area key rewrites the lineups (#3821)

- **A writer that renames, deletes or merges a Space or an area,
  or forgets a screen count, rewrites the lineups' cells in the same
  write (#3821 rulings 16, 17)**, so a Space keeps at most one cell,
  no cell names a gone Space or area, and a lineup's `focus` names
  one of its own cells or none — a merge moves it to the surviving
  area, a dropped cell clears it and never passes it on, and
  restoring that cell restores it (ruling 23): the live store through
  `LineupStore.rewrite`, which reaches the stored, the declared and
  the temporary lineups alike — a merge through `rewriteConfigured`,
  which leaves the temporary ones to follow their Spaces — and the files through `GuiConfig`'s rename, remove,
  restore and `apply(_ remap:)`, `Profile.unpinUnlisted`,
  `LiveProfileEdit`, with `KeptLeaves.inNames` and
  `SettingsModel.inDraft` for a draft, and
  `Profile.forgetArrangement`. A new writer of
  a Space or area key joins one of those doors and earns a case in
  `LineupWriterTests` or `ScreenAreaRemapParityTests` ▸
  `lineupsTakeTheMerge`; nothing scans for one left out. Where both
  merged areas hold a cell, the first area's stays, which a remap
  says through `vanishedLeads` (`LineupWiringTests` ▸
  `runtimeMergeKeepsTheLead`). A Save writes the stored layer alone
  (`capturedLineups`, through `liveCapture`), never a
  `define_lineup`, and a GuiConfig built from live carries
  `lineups.stored`, since any apply of one installs it
  (`LineupWiringTests` ▸ `seedCarriesStored`). A Settings Save lays
  the draft's lineups over live's through `[Lineup].rebased`, part by
  part, so a merge or a deletion since the draft opened stands in
  every icon, cell and focus the draft left alone
  (`LineupRebaseTests`). What the draft's lineups diff, revert and
  save against is the baseline carried along the draft's logged Space
  renames, lineup renames and area merges (`GuiConfig.carrying`,
  `DraftLog`), never a pairing guessed from list positions
  (`LineupBaselineTests`); a Settings edit of a cell or a focus
  goes through `Lineup.setCell` / `setFocus`, and a rename through
  `GuiConfig.renameLineup`, which its shortcuts and gestures follow
  (`LineupCellWriterTests`, `LineupRenameTests`). A lineup's
  `known_count` marks a count and never refuses one or gates its
  showing (#3867 ruling): judge it against the profile whose
  lineups the surface lists — Settings' edit target, Core's live
  profile — and read no profile as nothing to mark
  (`LineupsCardTests`, `LineupCommandTests`).

## A temporary lineup goes with its Spaces (#4234)

- **Only `LineupStore.temporary` loses a cell when a Space drops or
  follows a held Space's number.** Route the drop through
  `forwardWindows` and the number through `carryStores`
  (`SpaceDropHookNeedleTests`), and leave a stored or declared cell
  there alone, since it names the profile's own Space
  (`LineupStoreTemporaryTests` ▸ `dropsMarkedCells`,
  `rekeysMarkedCells`). A switch drops the marked cells naming a
  Space the incoming arrangement declares, after its hold, which
  moved a held one off that number (`NewLineupSwitchTests` ▸
  `emptyTrap`, `heldRenumber`), and spares one still held under its
  declared number (`NewLineupJoinTests` ▸ `joinedSpaceComesHome`). Write the list through
  `rewriteTemporary` alone, so none stays empty.
- **A temporary cell answers every change of its Space**: its area
  through `followTemporaryLineups` on each settle, since a renumber,
  a merge and a move write no temporary cell, and its recorded id
  through `StateSnapshot.renamingSpaces`. A cell whose Space shares
  another's area stays, dead, until the Space leaves; adding the
  lineup to the profile leaves such a cell out. A Space that joins
  the profile stays the lineup's (`NewLineupFollowTests`).
- **Install a stored list through `installLineups` and a declaration
  through `declareLineup`**: a temporary lineup of a name either
  brings is renamed, on the trail too (`NewLineupSwitchTests` ▸
  `storedTemp`, `NewLineupFollowTests` ▸ `defineRenames`), and read `LineupStore.configured`, never
  `effective`, for what a file or the Lineups card may hold
  (`LineupsCardTests` ▸ `luaCardSkipsTemporary`).
- **`new_lineup` retiles only once every Space it made is shown**: a
  retile between two would retire the empty one
  (`NewLineupTests` ▸ `oneEventEach`).
- **Add one to the profile through the one `LiveProfileEdit.addLineup`
  write**, live settled in `writeThroughLiveProfile`'s `applying`,
  ahead of the announcement at which a clean draft re-reads live
  (`NewLineupSwitchTests` ▸ `addToProfile`). Store only a cell its
  Space's stored pin agrees with, since a stored cell follows no Space:
  an added Space with a cell is pinned where it lies, and pins and
  cells are both numbered in the order of the file the edit lands on
  (`NewLineupFollowTests` ▸ `storesMovedPins`, `NewLineupJoinTests` ▸
  `storesInTheFilesOrder`).
- **Restore a recorded one in `arrangeBootDesk` alone**, under the
  arrangement it was captured in, after the held and temporary Spaces
  are back. Drop a cell whose number the profile declared after the
  capture, and keep the recorded name where it is free
  (`NewLineupSwitchTests` ▸ `restart`, `NewLineupFollowTests`).
