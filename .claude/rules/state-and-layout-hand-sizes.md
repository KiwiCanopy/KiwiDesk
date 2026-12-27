---
paths:
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+EmptySizes.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SessionRatioWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/Models/HeldRow.swift"
  - "Sources/KiwiDeskCore/Models/WindowShare.swift"
  - "Sources/KiwiDeskCore/Models/SessionRatios.swift"
  - "Sources/KiwiDeskCore/Models/BspSplitRatios.swift"
  - "Sources/KiwiDeskCore/Models/Space+Sizing.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+HeldRow.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Pocket.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+GoneAtExit.swift"
  - "Sources/KiwiDeskCore/State/PocketSlot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppExit.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayWindows.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutUndoRebase.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+StackCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpaceBoot.swift"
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
  window joins `WindowShare` too.
- **A window that comes back counts as there.** Who counts is
  `StateCoordinator.heldRow(of:away:)`: the members that ever had a
  share and the windows away from the row, each at the place it left.
  A departure that keeps a window's place records its share beside the
  rank (`DepartedSlot.share`, `PocketSlot.Place`), and its return
  takes it back (`DepartedShareTests`).
- **The check runs where a window leaves a row, never on a layout
  pass.** A path that ends a window for good calls
  `KiwiCore.endSizesLeft`; one that files a window into another Space
  calls `endEmptySizes(of:)` for the Space it left. A prune, a mode
  change and a profile restore call neither, and a pass that did would
  drop a size written on a Space with one window. A new caller joins
  `EmptySizeSeamTests`' register; a departure that forgets the door is
  review's.
- **A move to another Desktop is judged by a reading, not by the
  verb.** `noteSizesLeft` names the row at the send and `paySizesLeft`
  checks it once the window is seen on another Desktop, so a move that
  never lands keeps the window counted where it is
  (`EmptySizeAwayTests` ▸ `unfinishedMove`). A check met inside a
  Desktop switch, whose row still mixes two Desktops, is owed to the
  pass after it; one for an arrangement that is not live, to that
  arrangement's next apply.
- **Only an in-place restart carries sizes across a process.** A new
  size rides `StateSnapshot.SpaceSession`, never `SpaceRecord`, which
  a quit and a crash replay too; a wake replays that record as well,
  so `adopt` puts the live sizes back (`SizeCarryTests`).
