---
paths:
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+EmptySizes.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SizesLeft.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SessionRatioWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/Models/HeldRow.swift"
  - "Sources/KiwiDeskCore/Models/WindowShare.swift"
  - "Sources/KiwiDeskCore/Models/RowPlace.swift"
  - "Sources/KiwiDeskCore/Models/Space+TrackState.swift"
  - "Sources/KiwiDeskCore/Models/SessionRatios.swift"
  - "Sources/KiwiDeskCore/Models/BspSplitRatios.swift"
  - "Sources/KiwiDeskCore/Models/Space+Sizing.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+HeldRow.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Pocket*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+GoneAtExit.swift"
  - "Sources/KiwiDeskCore/State/PocketSlot.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Minimize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ApplySettlePass.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GuiConfig.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketClaim.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TrackSeed.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppExit.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayWindows.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutUndoRebase.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResetLayoutSizing.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+StackCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ArrangementCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Profiles/DesktopMemory*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopFocusMemory.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileRename.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileResolution.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceRename.swift"
---

# When a size set by hand ends

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A size set by hand ends once it divides no windows, through one
  pure function (#4236).** `SpaceArrangement.endingEmptySizes`
  decides every layout, for the live state and a stored undo step
  alike, so an undo brings no ended size back (`EmptySizeRuleTests`,
  `EmptySizeCloseTests` ▸ `undoKeepsItEnded`, `EmptySizeAwayTests` ▸
  `exitKeepsHistory`). A new size field joins it, and one keyed by
  window joins `WindowShare` and `WindowShare.without` too, or an
  absent window brings an ended size back (`EmptySizeRowTests` ▸
  `hiddenWeightEnds`).
- **A window that comes back counts as there, in one Space.** Who
  counts is `StateCoordinator.heldRow(of:in:away:)`: the members that
  ever had a share of that row and the windows away from it, each at
  the place it left, one with no recorded place last. A departure that
  keeps a window's place records its share and its Desktop beside the
  rank (`DepartedSlot`, `DepartedOwner.desktop`, `RowPlace`), and its
  return takes the share back (`DepartedShareTests`,
  `EmptySizeRowTests`). A pocket window goes back to its place by the
  same rank rule through `StateCoordinator.returnToRow`, and its slot
  names the member its Track column was lent to: an unmark takes the
  place out of the slot (`takeRowPlace`), then returns the window to it
  or gives it up (`giveUpColumn`). A writer that drops a lent break
  first gives its head the width back (`returnLentWidth`), and a new
  loan ends every older link to its holder (`forgetLoans`)
  (`PocketReturnTests`). Count a full-screen window, a member or an
  absent one, wherever it is hosted: its Space names no Desktop.
- **A minimized window keeps its place, not its Space (#4236).**
  `SpaceMemory.minimized` files the row it left with the rank, share
  and lent column a hide records, and its return takes them only where
  it lands in that Space; anywhere else the fold retires the record and
  `settleMinimizedRow` checks the row it left. A reader that asks where
  a window WILL come back reads `SpaceMemory.returnsTo`, or
  `rememberedSpace(of:)`, which leaves it out; one that asks who holds a
  rank or a share in the row reads `SpaceMemory.space`. A close in the
  Dock sends no event, so a fold that changes a row ends such places
  first (`endClosedMinimizedPlaces`), and a profile switch re-files none
  (`MinimizedPlaceTests`, `SizeCarryTests` ▸ `inPlaceKeepsMinimized`).
- **The check runs where a window leaves a row or an act takes a side
  away, never on a layout pass.** A path that ends a window for good
  calls `KiwiCore.endSizesLeft`; one that files a window into another
  Space calls `endEmptySizes(of:)` for the Space it left; one that
  empties a pocket slot takes `emptyPocketSlot`, or passes
  `endSizesLeft` the row the slot named, as a close and an exit do; a
  write that can change a master count, a whole settings value included,
  goes through `settingMasterCount`, and an arrangement's apply through
  `installSettings`, which checks only where the arrangement stays
  (`EmptySizeApplyTests`, #4468); a Track column merge is checked at the
  act's commit (`endSizesOfMergedTracks`). Keep the check out of a
  prune, a mode change, a profile restore and every pass: it would drop
  a size written on a Space with one window. A new caller, and a new
  writer of whole settings, joins `EmptySizeSeamTests`' register; a
  departure that forgets the door is review's. Accepted: a window left
  alone in a Track column by a move within the Space keeps its weight
  until the next check. So does a window of a profile whose master count
  changed while another profile was live. A Save or a load that raises
  the count and also deletes a Space judges the row before that Space's
  windows join it.
- **A check names the arrangement, Space and Desktop its sizes are
  filed under**, read when the window leaves (`sizeCheck(of:on:)`),
  since it may run after a profile or a Desktop switch
  (`EmptySizeRowTests` ▸ `owedCheckKeepsItsProfile`,
  `hiddenExitElsewhere`). A nil Desktop is one nothing named, never a
  hidden one: a screen no switch filed draws the Desktop-less sizes
  (`unfiledScreenKeepsSizes`). The stored undo steps are the shown
  row's, so they end sizes only with it (`hiddenCloseKeepsSteps`,
  `owedCheckKeepsTheStep`). One that cannot run yet — its arrangement is
  not live, its Space is held, the row still mixes two Desktops, or a
  window filed in no Space is on its Desktop —
  waits in `DesktopMemory.owedSizeChecks`, which
  `payOwedSizeChecks` walks after a switch, an apply, each departure
  and a prune of windows closed while away. A new store of checks joins `DesktopMemory.mapSizeChecks`,
  and a new holder of a `RowPlace` joins
  `StateCoordinator.mapRowPlaces`, so a renumber, a rename and a drop
  reach it (`SpaceStoreDoorParityTests`). A held renumber avoids
  `KiwiCore.expectingSpaces`, or a pocket window counts in the row
  that reuses its Space's (`EmptySizeRowTests` ▸
  `renumberAvoidsPocketSpace`).
- **A move to another Desktop is judged by a reading, not by the
  verb.** `noteSizesLeft` names the row at the send and `paySizesLeft`
  checks it once the window is seen on another Desktop, so a move that
  never lands keeps the window counted where it is
  (`EmptySizeAwayTests` ▸ `unfinishedMove`, `returnSettlesTheMove`).
- **Only an in-place restart carries sizes across a process.** A new
  size rides `StateSnapshot.SpaceSession`, never `SpaceRecord`, which
  a quit and a crash replay too; a wake replays that record as well,
  so `adopt` puts the live sizes back (`SizeCarryTests`).
