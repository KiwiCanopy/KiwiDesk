---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutUndoRebase.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PreFold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RekeyEvent.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HoldGlide.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverviewDrop.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ButtonGestures.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Config.swift"
  - "Sources/KiwiDeskCore/State/LayoutUndoStacks.swift"
  - "Sources/KiwiDeskCore/State/AppliedEffects.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowDestroyed.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Rekey.swift"
  - "Sources/KiwiDeskCore/Models/SpaceArrangement*.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Models/Space+*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LayoutUndo.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Execute.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+BspSplitSession.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Events/KiwiEvent.swift"
  - "Sources/KiwiDeskCore/Events/LifecycleReason*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpace*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileSpaces*.swift"
---

# Layout undo

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A user act that changes a Space's arrangement runs inside a
  layout undo bracket (#3515)** — `recordingLayoutStep`, or the
  gesture and glide brackets in `KiwiCore+LayoutHistory`. A door
  that rearranges without `execute` opens one, or its change reads
  as unrecorded and clears that Space's history. A rewrite no user
  chose — a config load — takes `undoable: false`, which clears
  rather than records. The undo stacks are a per-Space store that
  CLEARS at `moveMembers` and `forwardWindows(of:to:)` rather than
  rekeying, since every step names the old Space id. A profile rename
  leaves the steps under the old name, and the next undo clears them.
  A new `Space` field
  joins `SpaceArrangement` or that suite's ruled-out list
  (`SpaceArrangementParityTests`), and its reason there also
  answers for a held Space's renumber, which carries the same
  type (`KiwiCore.moveMembers`, #4338). A window opening or closing,
  a minimize, a hide and their returns included (#3878, #3882,
  `LayoutUndoMinimizeTests`, `LayoutUndoHideTests`), rebases the
  stacks rather than clearing them (#3601), through
  the event fold's rebase in `KiwiCore.handle` (`layoutUndoFold`
  ahead of `state.apply`, `rebaseLayoutUndo` after the handler's
  last write; `LayoutUndoRebaseTests`). A native tab's rekey
  renames the window in every step and an open act's before
  through `rekeyLayoutHistory` in the rekey handler (#3996); a
  new window-keyed field of `SpaceArrangement`, or a new id-keyed
  store in the undo ledger, joins that rename
  (`LayoutUndoRekeyTests` ▸ `rekeyMovesEveryWindowField`). A new
  door that changes
  membership outside an act and should keep history goes through
  that rebase, and a new spawn branch that should rebase sets
  `AppliedEffects.spawnPlaced`; a return by rank that should
  rejoin the steps sets `AppliedEffects.rankPlaced`, only where
  its departure left the steps; all three are review's,
  since no scan can name a membership door. Which departures
  leave the steps is `WindowGoneReason.leavesStoredSteps`, never
  a list of reasons in the rebase; a departure event whose arm
  classifies nothing joins `layoutUndoFold`'s event list and
  answers `KiwiEvent.impliedGoneReason`, or it clears lazily. A
  rank return puts the window in the step the fold found at its
  live index, so the top step meets live, and in an older step at
  its rank among that step's windows (`LayoutUndoHideTests`). A
  rebased removal forgets a window's BSP splits exactly where the
  live store does, both reading
  `WindowGoneReason.endsWindowRecords`, or the next undo goes
  inert; a new ender of `forgetBspSplits`, or a gone reason the
  rebase starts admitting, decides both together
  (`LayoutUndoMinimizeTests` ▸ `minimizeKeepsTheSplit`). The argument is
  `docs/design-decisions.md` ▸ *Layout undo validates instead of
  hooking*.
