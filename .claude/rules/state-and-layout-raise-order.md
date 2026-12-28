---
paths:
  - "Sources/KiwiDeskCore/Commands/ZOrder*.swift"
  - "Sources/KiwiDeskCore/Commands/RaiseFlight.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ZOrder*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatRaise*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRaise.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRetile.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScrollingRestore.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScrollingStep.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+EmptySwitchHandOff.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceFocusHandoff.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Swap*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Track*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResetLayoutSizing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DelayedCloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ResyncFold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TeardownRaise.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Settle.swift"
  - "Sources/KiwiDeskCore/App/TeardownRestack.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragCrossing.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSettle*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+RemovalDistrust*.swift"
---

# Raise order and restacks

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- A switch that **can land on a Space it un-stashes** raises
  that Space's float layer once, after its own retile, through
  `raiseLandingFloats(thenFocus:)` — or through
  `raiseFloatsAndSticky` where an empty float layer still owes
  its direct hand-off (#412, #1727). A stash
  restore repositions but cannot re-order, so a landing without
  the raise leaves its floats buried under the tiled plane until
  the next genuine focus. A Space shown beside the active one, in
  another area or on another screen, is lifted in the same
  sequence as a pass of its own, judged against its own tiles
  alone, never a union floor, which lets one screen's stacking plan
  raises on another. The one `floatRaisePasses` builds them: give
  each float at most one pass, the Space `renderSpace(of:)` names —
  a sticky float's included, never geometry — save the focused
  float, which rides the active Space's; order the shown Spaces
  by id, then the active one, whose floats a spent shared budget
  therefore costs first; and give no pass to a shown Space with no
  floor or on a screen not showing a user Desktop (#1345). A shown
  Space's pass spares the key window, so a focus that takes the key
  off such a Space's tile — a hand-back, or a float's own focus —
  owes another raise behind it (`keyLeavingOwesFloatRaise`,
  `ShownAreaRaiseSequenceTests` ▸
  `leavingTheOnlyTileRaisesAfterwards`, `floatClickPaysTheAreaLeft`),
  scheduled only where that focus landed: a refused one leaves the
  key and would owe itself for good (`refusedHandBackEnds`).
  `focusWindow` and the focus report alone decide that debt, so a
  door adds no raise of its own (`hoverPaysTheAreaLeft`); one that
  moved `lastFocused` ahead of its focus command hands `focusWindow`
  the window it left as `leaving` (`moveIntoAShownAreaLifts`), read
  before the first write that moves it, an arrival fold's focus
  grant included (#3850, `ShownAreaRaiseSequenceTests` ▸
  `gatherOneWindowLifts`, `lateMoveHereLifts`); where a drag's
  crossing writes a turn ahead of the drop, the gesture carries the
  key to every layout drop's focus command
  (`keyLeftByCrossing`, `ShownAreaRaiseSequenceTests` ▸
  `crossedDropElsewhereLifts`, `crossedDropOnATravelerLifts`);
  a move that empties the active Space yields to the desktop and
  lifts nothing, so that float waits for the next focus. Where
  the focus moved ahead of the raise, the shown passes name it as
  their `front` and wait for it (`followWaitsForTheKey`). A raised
  float's report is an echo, so its Space keeps the focus it
  remembers (`echoKeepsTheOtherSpacesFocus`), and a switch onto a
  Space with nothing to focus decides its hand-off ahead of the
  raises and pays it behind them, through `EmptySwitchHandOff`
  (`emptySpaceYieldsAfterTheRaise`). A Desktop switch re-lists every
  area, and a re-asserted focus raises nothing, so the settle, and a
  return focus paid after it, lift them through the one
  `raiseFloatsAtSettle` — only where the settle re-asserted the focus
  or the active Space has no focus anchor, since the hand-back would
  undo a stand-down (`settleStandsDown`, `settleOnAnEmptySpaceLifts`);
  under a sticky visitor the other areas' floats wait for the next
  focus (`settleUnderAVisitorRaisesNothing`). An
  empty switch's hand-off never activates an app whose windows are on
  another Desktop (#1345, `crossingHandBackIsDropped`).
  Readers that mean the focused Space alone — the per-focus gate's
  `floatLayerTargets` clause, KiwiVision's request — keep
  `floatLayerTargets` (#3826, `ShownAreaFloatRaiseTests`,
  `ZOrderDrainPassTests`). The raise is paid on every landing of
  such a path, an already-shown Space included, where it is
  harmless; a path that can ONLY land on a shown Space (the #446
  display follow, `handFollowFocus`) un-stashes nothing and
  states that it owes none, save the per-focus raise `focusWindow`
  owes, also where only the key leaves another area's tile (#3826,
  `hoverPaysTheAreaLeft`); a Desktop follow whose window held no
  focus, or whose Space is not shown, takes `followSwitch`
  (#2888, `DesktopMoveNamedFocusTests` ▸
  `focusedFollowToUnshownSpace`); a profile restore's follow
  takes `followSwitch` too (#3191, profiles-space-holds.md). The
  focus the raise hands back, and the one
  `raiseFloatsAbove` re-reads, is the focus ANCHOR, never the
  Space's slot, or a sticky traveler loses it
  (`FollowSwitchFloatRaiseTests`; the focus-follow's deferred
  call, which no unit test reaches, is
  `ZOrderSequenceWiringTests`' needle).
- **A focused float schedules no float-tier raise of its own, save
  where it takes the key off another area's tile (#3826,
  `ShownAreaRaiseSequenceTests` ▸ `floatClickPaysTheAreaLeft`), so a
  raise owed ahead of it and any mode's restore ending under it pay
  through `raiseFloatsForFocusedFloat` (#2985,
  `FocusedFloatRaiseTests`)**, and a Space with no tile owes none,
  save where another shown Space's floats ride the same raise
  (#3826, `ShownAreaRaiseSequenceTests` ▸ `floatWithNoPlanePays`).
- A mutation that can change **which windows overlap** — a
  reorder, a swap, a focus move that crosses more than one slot
  or, in Scrolling, moves the row and shows another window (#2985,
  below) —
  **arms the matching z-order restore after its own retile**
  (`scheduleScrollingZOrderRestoreIfOverflowing`,
  `scheduleTrackZOrderRestoreIfOverflowing`, or
  `scheduleZOrderRestore`), or `requestZOrderRestoreAfterDispatch`
  when the retile belongs to the command dispatcher rather than
  the call site. Arming *before* the retile lets the settle
  callback consume the restore off the pre-mutation frames
  (#153). A Desktop switch's re-sync, and one app's reconcile
  (#4017), fold `handle`'s event retiles into one pass
  (`foldingResync`), so work in the handler's tail that must
  follow its retile goes through `oweCloseReturn` for the
  close-return raise and, for an arm,
  through `afterResync`, never beside it (`ResyncFoldTests`,
  `ResyncFoldSeamTests`). An apply of one app's listed windows
  goes through `foldsResync(.reconcile)`, as an app's quit does at
  its one door, `retireExited` (#4433), and a fold's pass owes
  what the per-event retiles it replaces carried: the press they
  answer and the newest arrival (`AppActMotionTests`). The
  close-return is one per fold (`CloseReturnDebts`), and it picks its
  window and counts its slot when it is paid, never from inside the
  fold, save to skip a window that is quitting too: a later close can
  end the one picked there, and the pass can retire its Space
  (`AppExitOnePassTests`). A
  synchronous `reconcile(` — the AX notification arms, the heal,
  the launch reach, `reconcileAll`, the boot scan — folds only on
  a ruling (#4017).
  Nothing scans for a mutation that forgot to arm, so
  each new one owes its own arm deliberately — three have now
  shipped without one (#150, #153, #674).
  Arm **narrowly**: a restore drains a verified raise sequence on
  the blocking ordered queue — holding the mouse warp for as long
  as that takes — re-asserts the focus at the end of it, and
  leaves the tiled plane above the float layer until a float raise
  owed behind it is paid (#418, #2284), so "harmless, it re-raises
  the same order" is not an argument for arming on a mutation
  that scrambled nothing.
  And the close-return stand-down governs the ARM, not only the
  direct raise (#936): a removal whose return raise stood down
  arms no track restore either, because the drain ends in a focus
  re-raise of the very anchor the stand-down refused, one settle
  later; the next genuine mutation's arm heals the pile. **Which
  removals those are is
  `EventLoop.closeReturnRaiseStandsDown`
  and not a list here** — this row carried one, a third arm landed under it
  (#1007), and a rule file that reads as instructions was
  carrying a false census until review caught it. A new arm goes
  in that predicate rather than beside it, so the raise and the
  arm can never disagree about which removals are exempt.
  Command-driven arms are exempt by ruling — an explicit user
  command is not an event-driven return raise; the product
  ruling (and which arms that covers) is
  `docs/design-decisions.md`'s. `CloseReturnStandDownWiringTests`
  pins both consulting sites.
  **The raise keys on the focus the removal LOST, and only on
  that (#1930).** The activation reconciles the app the user
  left off the main actor, after the new app's focus report
  whenever that app's list read is slower, so a close it never
  reported lands with the focus already moved and raises
  nothing; where the report was dropped instead, it lands as it
  did before, removal and raise alike. A change keying the raise
  on anything but `focusLost` owes that order a test.
  **One re-filing reaches `focusLost`, and through the tail
  alone (#2002):** a close the #1157 census refusal delayed —
  read through `EventLoop.delayedCloseOpened(_:)`, the cause and
  opening instant the machine records when the episode OPENS,
  never the raw episode map nor the arms' state now — confirmed
  after macOS keyed the same app's window on ANOTHER Space and
  our own follow switched there, is re-filed by
  `healDelayedClose` as the focus loss it was when the episode
  opened, with the Space the return is owed in. The heal changes
  FACTS only: the one Space switch is the close-return tail's,
  on the branch where its raise runs and after its stand-down
  verdict, through the one follow-shaped `followSwitch`, so the
  Space's float layer lifts (#412) and the raise takes no retile
  of its own (#11). Nothing else switches for the debt. It
  stands down for a press since the episode opened, a commanded
  focus since the successor's report, any third honored report
  (our own raise's echo is none), a switch that was not that
  follow, an owed Space with no raisable fallback, and past
  `delayedCloseBound`. Inside a fold it lapses too where a handler
  commanded a focus or showed another Space between the close and the
  fold's pass (`CloseReturnDebtTests`). The debt dies with its episode —
  re-listed or re-keyed — and an undelayed close or a same-Space
  successor never reaches it (`DelayedCloseReturnTests`,
  `DelayedCloseLetOutTests`, whose undistrusted case is the
  #1930 order's test).
  An arm in `focusWindow` guards against its own re-arm (the
  restore's closing re-assert calls back in) **semantically** —
  refuse because the focus is unchanged (`previousFocused !=
  id`, the jump test), never by gating on
  `zOrderRestoresInFlight`: that counter is warp-scoped, a
  drain holds it for its whole verified span, and a counter
  gate then drops GENUINE restores for exactly the window a
  double-target correction clicks into — the monocle arm
  shipped that way twice (#689). `ZOrderMonocleArmTests` and
  `ZOrderFocusJumpTests` pin one arm each.
- **A scrolling restore raises only what shows, above what does
  not (#2985)**, through the one `KiwiCore.scrollingRestorePlan`,
  judged on the slots: a whole row's sequence outran the drain's
  budget and left the shown windows, raised last, unverified. A
  window off the area or inside one window stacked over it is
  buried, its order cannot show, and it is the plan's floor, the
  previous focus too when it is buried; a new reason to raise a
  window joins the plan rather than a filter beside it. An empty plan lifts the
  anchor over the floor, as Monocle's restore does, so the reliable
  raise and the closing re-assert still run.
  **The buried order is no longer kept, so a door that moves the
  focus and the row owes a restore where it would not have before,
  through `scrollFocusMoveOwesRestore`** — the row moved, by
  `Space.scrollRest`'s offset read ahead of the pass, and
  `scrollingRowShowsOthers` answers, whose area share is its own and
  not the App Bar's strip test. The door hands that ask the
  `leftWindowOwesRaise` answer, read before it drops or replaces
  `pendingFocusRaise`: a step inside the last step's pan replaces
  that window's deferred raise, so it never came to the front, and
  only a raise that also lifts the floats pays it
  (`ZOrderScrollingUnraisedLeaveTests`) — or, on a focused close,
  through
  `scrollingRowShowsOthers` alone, with the float raise the close
  owes. **A door that keeps the focus arms nothing**: a restore ends
  in a focus re-assert, and under a tiled focus owes no float raise
  (#936, #418), so it states its residue in
  `docs/accepted-limitations.md`. **A new window arriving with the
  focus arms through `arrivalScrollArm`** (#3024): its fold moved the
  focus, so the report asks of no move, and the fold's new-window
  grant records the focus it took in `AppliedEffects.focusBefore`,
  which the arm hands `scrollFocusMoveOwesRestore`, owing the float
  raise a focused close owes (`ZOrderScrollingArrivalArmTests`). A
  fold arm that grants an arrival the focus records `focusBefore`
  only where its arrival owes this arm, and one that owes none, as
  the #1207 return does, states its residue in
  `docs/accepted-limitations.md`.
  **The deferred focus raise pays ahead of the restore in
  `tiledPlaneCameToRest`, and the drain waits on it through
  `ZOrderDrain.front`**, since a quiet raise cannot beat the old
  key window (`ZOrderScrollingRestoreTests`,
  `ZOrderScrollingRestoreWiringTests`,
  `FloatRaiseLandingWiringTests` ▸ `debtIsPaidAtRest`).
- **Several raises that must land in a given ORDER go through
  `raiseSequentially` / `performZOrderSequence`** — never a loop
  of bare `AXHelper.raiseQuietly` calls. The AX call returns once
  the app has *accepted* the raise, not once it has performed it,
  so a loop issues the whole sequence inside the window where
  none of it has happened yet and the apps land it in whatever
  order they reach it — the pile settles scrambled (#684).
  `ZOrderDrain` owns the verification, the budget and the timings
  they are sized from; read them there rather than quoting them
  here. What earns the sequence is a landing worth verifying — an
  order to keep, or a floor the raise must clear; a raise with
  neither needs none of it. A further order with its own floor
  rides the same sequence as another `RaisePass`, judged against
  that floor alone, its floor exempting the key window through
  `raiseFloor` as every floor does; the passes share one
  generation and one budget (#3826). Nothing scans for a bare loop, so a
  new ordered raise owes this deliberately. Weigh a teardown
  raise harder than a live one, and buy it a bigger budget: the
  quit-grid restack's raises run after management stops, so no
  later restore can correct a miss and this rule's usual "the
  next restore heals it" does not apply there (#688,
  `KiwiCore+TeardownRaise`). Weigh, for any sequence, what the
  frontmost app's key window costs inside it: a quiet raise
  cannot beat that window, so it never costs only its own slot —
  every window the order puts above it waits out a whole
  `landingLimit` that can never be satisfied. The two shipped
  sequences answer that differently *because its role differs*,
  and a third must say which it is. The teardown restack drops it
  from its TARGETS, since the circle would otherwise order
  windows above it. The float raise and the monocle restore keep
  it out of the FLOOR instead (`raiseFloor`, which owns the
  measurement) — and knowingly leave it among the targets, the
  same class of residue `floatLayerTargets` already records for
  mixed CGWindow layers. Price that residue as **n ×
  `landingLimit`, not one**: the landing check carries the
  unbeatable window in every subsequent comparison, so a plan of n
  raises pays the limit n times and can spend the whole budget
  with the mouse warp held for all of it (architect review,
  2026-08-03). The two guards are
  `ZOrderTeardownDrainTests`
  (`aPinnedMemberIsDroppedNotAbsorbed`) and `ZOrderRaisePlanTests`
  (`floatFloorExcludesTheFocusedWindow`), and
  `ZOrderSequenceWiringTests` pins that the teardown call site
  still drops it.
