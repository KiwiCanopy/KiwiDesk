---
paths:
  - "Sources/KiwiDeskCore/State/LastSwitch.swift"
  - "Sources/KiwiDeskCore/State/LineupHistory.swift"
  - "Sources/KiwiDeskCore/State/SpaceHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LineupHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverview*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutChange.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Emitters.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShownSpaceLayout.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollSpaceStep.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DelayedCloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ConfigReload.swift"
  - "Sources/KiwiDeskCore/App/DeferredTasks.swift"
  - "Sources/KiwiDeskCore/Commands/LineupReading.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusSpaces.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Lineup*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceOrLineupLast.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LayoutCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ModeCycle.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusSpaceWindow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
---

# Space switches and `layout_change`

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- A Space switch that shows several areas at once hands the others
  to `switchSpace`'s `alsoShowing`, never a `show(_:on:)` loop
  beside the switch: a loop retiles and emits per Space, and a show
  on the active area takes the focus (#3821, `FocusSpacesTests` ▸
  `onePass`, `FocusSpacesTests` ▸ `seamSkipsTargetArea`). A follow
  hands them to `followSwitch`'s `showing` (#4472); both write through
  `showSwitched`, whose callers `SpaceShowDoorCensusTests` lists.
  A switch that leaves the active Space and every area's shown
  Space as they were emits no `space_change` (#3845). Keep that
  gate in `announceSwitch`, which both doors end on, never in
  `emitSpaceChange`: a config
  apply, a restore, a wake or a window drop owes its event with the
  shown Spaces unchanged (`UnchangedSwitchEventTests` ▸
  `emitterIsUngated`). It skips the event alone: the retile and the
  lineup settle still run (`UnchangedSwitchEventTests` ▸
  `focusSpacesShown`, `UnchangedSwitchEventTests` ▸
  `lineupOverTheSameSpaces`), and so does the history visit, which
  is review's.
  A door that rearranges the Spaces without switching — a split, a
  screen made whole, a reload — runs through
  `sendingSpaceChangeIfRearranged`, which sends one `space_change`
  where `ShownSpaceLayout` moved and its own work sent none; that
  check too stays at the door (#4116,
  `SpaceArrangementEventTests`). Nothing scans for a door left
  outside it, so a new one is review's. A `lineup_change` judge
  compares the name and the cells through `LineupHistory.settle`,
  never the name alone (#4117, `LineupRedefineEventTests`).
  A door that activates a Space and wants `lineup_change` after
  its `space_change` runs its retile inside
  `holdingLineupSettle`, never a flag of its own, and settles at
  its tail even where it emits nothing; a config load
  settles the lineup once at its tail, and the lineup trail is
  pruned to `lineups.effective` at settle, so a trail reader
  settles first (#3821, `LineupTrailEdgeTests` ▸ `eventOrder`,
  `LineupTrailGapTests` ▸ `holdNests`,
  `LineupTrailEdgeTests` ▸ `reloadKeepsTheTrail`,
  `LineupTrailEdgeTests` ▸ `deleteDrops`,
  `LineupTrailGapTests` ▸ `nextSettlesFirst`,
  `LineupMovePickTests` ▸ `commandSettles`,
  `LineupMovePickTests` ▸ `overviewSettles`).
  **A door that shows a Space by the user's own act records it
  through `recordingSwitch`, around the state write alone, ahead of
  its retile (#3821 ruling 24).** Every other show — a macOS Desktop
  switch, a screen change, a profile load, a heal, an edit of the
  arrangement (a Space pinned or deleted, a screen split), a follow
  paid after one of them — records nothing; never derive the record
  from a retile or a trail. A follow the user did not ask for hands
  `followSwitch` `byUser: false`, and one that undoes our own
  earlier follow takes that follow's record back through `takeBack`,
  on the branch that returns, as the delayed close does. Each caller
  of `workspaces.activate(`, `show(` and `followSwitch(` states which
  it is in `SpaceShowDoorCensusTests`. Answer "what was shown just
  before" from that one record, never by comparing the Space trails
  with the lineup trail
  (`SpaceOrLineupLastTests`, `LastSwitchDoorTests`,
  `LastSwitchDesktopTests`, `LastSwitchScreenTests`).
- **Never emit `layout_change` from a door that writes a mode
  (#3989).** `settleLayouts` is its one emitter, after the pass,
  against the mode it last announced. A door that writes a mode
  twice — the reset of a config load and what follows it — holds
  the settle to its tail with `holdLayoutSettle`, or a subscriber
  reads the reset as a change (`LayoutChangeSettleTests` ▸
  `unchangedReloadSendsNone`, `LayoutChangeSettleTests` ▸
  `adoptionSendsNone`, `LayoutChangeSettleTests` ▸
  `bootSettlesOnce`).
