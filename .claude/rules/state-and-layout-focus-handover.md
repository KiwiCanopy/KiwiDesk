---
paths:
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RaiseHandBack*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopYield.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopKeyReturn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRaise.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+EmptySwitchHandOff.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceFocusHandoff.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatRaiseDebt.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+WindowActions.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/DesktopKeyHandOver.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RowPan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusDistrust.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopRaiseGate.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturnDebt.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpFullScreen.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HoverFocus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BackgroundHold.swift"
  - "Sources/KiwiDeskCore/App/EmptiedSpace.swift"
  - "Sources/KiwiDeskCore/App/PressedActivation.swift"
  - "Sources/KiwiDeskCore/App/KeyStampGate.swift"
  - "Sources/KiwiDeskCore/State/FocusTrackers.swift"
  - "Sources/KiwiDeskCore/State/WorkspaceManager.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatRaisePasses.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ZOrder*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpRefusal.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayWindows.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PlacementBounce.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AccessibilityReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MenuBarRevealReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpOpenApp.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Launch.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FocusReport*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopFocusMemory*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSettle*.swift"
---

# Focus handed over, and raises across Desktops

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A commanded focus onto another window owes the float-tier
  raise at the command (#2284)** — its report comes back as our
  own echo, which the focus handler's `!selfEcho` arm skips, so a
  Space Bar or App Bar click and a keyboard focus move lifted
  nothing. `focusWindow` schedules it for a focus that changed,
  never for a re-assert of the same window, which is the raise's
  own hand-back, save one that takes the key off another area's tile
  (#3826, `keyLeavingOwesFloatRaise`); scrolling's deferred raise
  schedules it after the tile's. The per-focus raise carries the shown Spaces' passes as
  the landing raise does, a tile's focus gated on the state read
  `shownSpacesHoldFloat`, never a WindowServer read before the
  coalescing (#3826). A door that raises the layer itself supersedes it:
  `raiseFloatsAndSticky` cancels a scheduled or owed raise. The
  raise is OWED, never issued, while the tiled plane still moves
  — a pan, an owed #804 pass, a restore armed or draining — asked
  through the one `tiledPlaneMoving`, and a site where the tiled
  plane comes to rest pays it through the one
  `tiledPlaneCameToRest(restore:focusRaise:)`, never a payer
  beside it — `scheduleZOrderRestore`'s and `focusWindow`'s
  immediate runs being the two ruled non-rest callers (#2343,
  `FloatRaiseLandingWiringTests` ▸ `debtIsPaidAtRest`); the float
  raise's own drain is no tiled restore, so a newer focus still
  supersedes it at once (`CommandedFocusFloatRaiseTests`).
  **The raise lifts only floats the WindowServer draws (#2840).**
  A float drawn with a side of 1 pt or less is left out through
  the one `floatIsDrawn` verdict, which the raise reads through
  `floatRaisePass` and the per-focus gate directly;
  `floatLayerTargets` never asks it, so the target set stays a
  pure state filter. The verdict is read live through the
  watch's `readWindowBounds` seam, never a fact cached at
  adoption, so a float that grows is lifted on its next focus; a
  read with no answer keeps the window
  (`FloatRaiseVisibilityTests`, `FloatRaiseVisibilitySeamTests`).
  **The empty-switch desktop yield stands down for the drawn floats
  on the active Space alone**, read through `drawnFloatTargets` and
  `rendersFloat`: an undrawn float takes no raise and is no focus
  recipient (#2850, `EmptySwitchYieldVisibilityTests`), nor is one
  drawn in another area (#3826, `ShownAreaRaiseSequenceTests` ▸
  `stickyElsewhereStillYields`).
  **Hand the key to the desktop through the one `yieldToDesktop()`,
  never `desktopYield.focus` itself (#3861).** That door stamps the
  hand-over, and the focus Finder reports behind it for a window off
  the active Space is KiwiDesk's own doing: `consumeDesktopYieldEcho`
  drops it ahead of the focus follow and the honored focus, and a
  click on that window, or a later focus KiwiDesk gave it, is
  honored. A hand-over that ended ahead of its front switch leaves
  no stamp, and a fallback that stood down adds none
  (`DesktopYieldEchoTests`, `DesktopKeyHandOverTests` ▸ `pickAheadWins`,
  `refusedFallbackSendsNothing`, `movedOnInTheGap`; the one door is
  `DesktopYieldSeamTests` ▸ `seamHasOneCaller`).
  **End that echo at the first proof the next report is the user's,
  never by the report itself**: macOS reports an app once as it comes
  forward, so a pick dropped here is lost for good. There are two
  proofs beside the age: the desktop read back as the key
  (`desktopTookKey()`, which also outdates a report still being read,
  through `reportOutdated` alone: a debt asks `focusCommanded`, which a
  landing must not answer, `DesktopYieldEchoTests` ▸ `landingIsNoCommand`)
  and another app coming forward, unless a raise of ours from before
  the hand-over brought it (`raisedAhead`, which the hand-over asks
  too). The Finder fallback gives no
  first proof, and never re-read Finder's focus to make up for it:
  the window it names is the one our own activation keyed, so
  following it is the defect again (`DesktopYieldEchoTests` ▸
  `pickAfterTheLandingIsHonored`, `returnIsHonored`,
  `ownLandingKeepsTheEcho`, `laterRaiseEndsTheEcho`).
  **A removal that leaves the active Space nothing to focus arms
  `noteEmptiedSpace(closing:at:)`, behind the close-return's one
  stand-down, and hands nothing over by itself (#3932).** So a hide
  arms nothing (`EmptiedSpaceTests` ▸ `hideArmsNothing`), and a
  removal inside a fold, an app's quit included, arms once after the
  fold's pass, dated at its close (`EmptiedSpaceTests` ▸
  `quitOwesTheSame`, `AppExitOnePassTests` ▸ `emptiedIsDated`).
  The app macOS brings forward behind it is no switch of the user's:
  `consumeEmptiedSpaceReport` drops a report for a window whose Space
  is not shown, every one until the record ends, and yields to the
  desktop once. A window shown on another screen or area keeps the
  key (owner, 2026-12-16), and one made since the removal is an app
  opening it. The record ends at `emptiedSpaceWindow`, an honored
  report, a counted key write, a Desktop switch, or a click or
  stamped key since the removal (`EmptiedSpaceTests`). It keeps the
  key stamp gate open (`EmptiedSpaceTests` ▸ `gateStaysOpen`,
  `EmptiedSpaceTests` ▸ `earlyReportOpensTheGate`), or a ⌘Tab inside
  it is dropped for good. On a ⌘Q the report comes first, so the
  removal takes an honored one back, only for the closing app's own
  window or once that app has exited: an app that closes a panel as
  the user leaves it runs on. A report that stands arms no record,
  since its app may report it again, and it stands with no newer key
  too while its follow is pending (`EmptiedSpaceTests` ▸
  `earlyReportIsTakenBack`, `leftAppTakesNothingBack`,
  `pressSinceStands`, `leftTwoWindowAppArmsNothing`).
- **A raise sequence's closing re-assert asks
  `raiseHandsBack(to:)` first, after its own staleness guards
  (#3847)**, so a focus the user took during the raises wins; a new
  caller of `performZOrderSequence` joins
  `RaiseHandBackSeamTests` ▸ `sequenceHasTwoCallers` and
  `closersAsk`. `payEmptySwitch` hands back no anchor and keeps its
  own stand-down. `raiseVerdict(for:)` is the one judge of whose
  front it is; a new way for KiwiDesk to take the front joins it
  there (`RaiseHandBackTests`). Record `newerKey` only at the honored
  tail of `handleWindowFocused`, never for a self-echo, clicked or
  not, nor for a latched move, nor a sibling of the window just raised
  (`ShownAreaRaiseSequenceTests` ▸
  `selfEchoIsNoNewerKey`, `clickedEchoIsNoNewerKey`,
  `latchedReportIsNoNewerKey`), the sibling unless a click reached it
  (`ShownAreaRaiseSequenceTests` ▸ `siblingReReportIsNoNewerKey`).
  It is stale once `WorkspaceManager.keyWrites` moved: a key write
  counts unless it folds or undoes a macOS report, or re-homes the key
  unchanged, and a new uncounted writer of `lastFocused` joins
  `RaiseHandBackSeamTests` ▸
  `uncountedKeyWriters` and says which. The user leaving for an app
  that writes nothing ends it at its follow with no raise running, or
  at the closing stand-down; never a clock, since an animation
  can hold the raises longer (`ShownAreaRaiseSequenceTests` ▸
  `leftKeyEnds`, `newerKeyOutlastsAnAnimation`). Never derive it from the
  `.focusFollow` slot, which a sticky or latched window never fills.
  A new door that gives the anchor the focus records the moment
  through `noteCommandedFocus` or `noteNewerKey`'s report fallback,
  never a write to `anchorFocus` beside them, and a closing re-assert
  passes `reasserting`, which keeps a fresh moment (#3859,
  `RaiseHandBackTests` ▸ `reassertKeepsTheMoment`); any other focus
  command restarts it, being a focus of its own, and a distrust's
  re-assert takes `reassertOverReport`, which commands none. The moment holds
  the key stamp gate open as a live placement does
  (`KeyStampGateTests` ▸ `focusMomentHolds`, `RaiseHandBackTests` ▸
  `reportOpensTheGate`). The sequence's start splits the time: an app
  newly in front after it counts by the baseline compare, and one
  already in front as it began is the user's switch only where a
  press after the moment brought it, read once at the start through
  `pressedForward` from the one `PressedActivation` pick, never a
  front-app reading and never at the close, which a long sequence
  reaches past the moment (`RaiseHandBackTests` ▸
  `earlySwitchStands`, `keyPressStands`, `pressBeforeFocusIsNoSwitch`,
  `lateReportKeepsTheMoment`, `repeatedCommandRestarts`,
  `longSequenceKeepsThePress`, `unpressedSwitchIsNoSwitch`).
  A settle that re-raises the anchor asks it too
  (`RaiseHandBackTests` ▸ `switchSettleStandsDown`), and stands
  down for a press since it was scheduled, the moment captured
  outside its closure (`SpaceSwitchSettlePressTests` ▸
  `schedulersCaptureTheMoment`, #3913). A placement
  bounce, a sibling distrust or an `open_in_background` hand-back puts
  the focus back on `restoreTarget`, never on the anchor it read, so a
  newer key wins, and an empty switch's payment and the desktop
  hand-over stand down through `desktopYieldStands` once one is
  recorded (#3857, `ShownAreaRaiseSequenceTests` ▸
  `bounceKeepsTheReport`, `siblingKeepsTheReport`,
  `backgroundReportKeepsTheReport`, `backgroundActivationKeepsTheReport`,
  `emptySwitchKeepsTheReport`, `liveHandOverStopsAtTheReport`;
  `DesktopYieldSeamTests` ▸ `handOverAsksTheReport`). A distrust
  puts the focus back through the one `reassertOverReport`
  (`RaiseHandBackSeamTests` ▸ `reassertHasOneDoor`); a hand-back
  that is no distrust takes `restoreTarget`, which is review's. The
  #958 and #1532 returns end at any later report, so a newer key
  can be undone through them only where it was recorded before
  their arm: an arm that names the window to return reads
  `restoreTarget` at the arm, never at the payment. Bring an app
  forward without a window raise through `activateApp`, reopen one
  through `reopenApp`, or record it
  with `noteOwnActivation`, or its late landing reads as the user's
  ⌘Tab (`RaiseHandBackSeamTests` ▸ `activationHasOneDoor`). A dropped
  echo in the active Space restores the trackers through
  `revertFocusEcho`, one of any Space through `undoReport`, never
  `workspaces.focus`, which takes the key from another shown Space's
  window (`ShownAreaRaiseSequenceTests` ▸ `consumedReportKeepsTheKey`,
  `revertLeavesANewerKey`, `selfEchoDropLeavesANewerKey`).
- **A raise of a window the compositor is not drawing IS a Desktop
  switch, and no implicit raise performs one (#1345).** macOS
  switches Desktops to show whatever is raised, and the window
  such a raise names is the one the user just LEFT: it is still
  in state because its app's destroy notification runs seconds
  behind the swipe (Electron, measured 2026-09-08 — the argument
  is the design-decisions entry). So the verdict is TWO compositor
  reads, and either refuses (#1410): the draw list's on-screen
  flag (`kCGWindowIsOnscreen`, whose per-window stand-in owes the
  public read's nil — os-private-apis-windowserver.md, #2634), which composites
  every neighbouring Desktop's windows for the second a gesture runs
  (measured 2026-09-13), AND the Space the compositor hosts the
  window on — ANY of them, since an all-Desktops window is hosted
  everywhere — against the displays' current Spaces, which lag
  the draw list the other way through a switch and let a
  re-assert through on device (2026-09-08); a read that cannot
  answer abstains, so a host without SkyLight keeps the flag's
  verdict — never state, never the away ledger, which that window
  has not reached yet. `KiwiCore.raiseCrossesDesktops` reads them
  through the two seams `windowIsOnScreen` and
  `windowIsOnShownDesktop`, each raw read living in its seam's
  default alone and `makeTestCore` pinning both to nil in both
  twins (`DesktopRaiseGateSeamTests`, `DesktopRaiseGateHostTests`
  holds the two-read verdict over the measured two-display
  topology); `focusWindow` refuses
  the VERB whole on it, ahead of the state write, the warp and
  the pan — a state-only move would split state from key focus
  (#952) — `raiseWindow` re-asks for the deferred raise, and the
  distrust re-asserts (#1161, #465, #958, #1532) stand down
  through the one `reassertCrossesDesktops` and HONOR the report
  instead. Unknown to the server passes: a close in flight raises
  nothing, and a host without the read keeps every raise. A verb
  that means to switch takes `switchDesktop`, never a raise — save
  Jump's full-screen arm below, which no `switchDesktop` reaches.
  `DesktopRaiseGateTests` holds the gate and both consumers,
  `DesktopRaiseGateArmTests` the three arms each beside a shown
  control, and `DesktopRaiseGateSeamTests` the census of files
  that may spell an activating raise (`AXHelper.raise(`, and
  `AXHelper.activateThenRaise(` in its one ruled file) — a new raise
  site joins it and asks the gate in the same file. Further arms follow from
  the same reading that a swipe is not a close — append one here
  rather than opening a bullet of its own: a window that LEFT
  WITH ITS DESKTOP — `vanished`, and not a move verb's own
  departure, which the verb records per window and the gone
  handler claims (`departedWithDesktop`, never the #482 follow
  latch, whose second expires before a slow app's destroy) —
  stands the close-return raise down as one arm of the ONE
  predicate ([state-and-layout-raise-order.md](state-and-layout-raise-order.md)
  ▸ the #936 clause says why that predicate, and no rule file, is
  the census of its arms), since macOS picks
  the focus on the Desktop it shows
  (`DesktopDepartureStandDownTests`); and a report for a FRESH
  return's remembered focus — returned within
  `restoredFocusWindow` and the #1207 memory's entry under the
  compositor's host, `isRestoredDesktopFocus` — is macOS
  restoring it, so the #1161 placement distrust stands down on it
  rather than bouncing the OS's own restore, and on nothing older,
  where the memory names whatever was honored last
  (`DesktopRaiseGateArmTests` ▸ the restored-focus triple); a move
  verb's departure of a window that was not the focus anchor stands
  the raise down too (#2888), asked at the VANISH against the anchor
  read ahead of the fold and ahead of the record's claim, never at
  the command, since an earlier window of a burst can hand the window
  the focus after its verb ran (`DesktopDepartureStandDownTests` ▸
  `burstInheritsTheRaise`); and
  the settle's own (#1364): `desktopSettle` never re-asserts a
  focus the switch itself removed — a window whose departure
  `departedWithDesktop` filed, through the one
  `fileSwitchDeparture`, no earlier than the switch grace before
  the switch and inside `switchDepartureWindow`, asked through
  the one `departedWithThisSwitch` and never by reading
  `DesktopMemory.switchDepartures` at a call site — and that
  record is re-keyed, retired and #634-forgotten with
  `honoredFocus`, since it is id-keyed like it
  (`DesktopSettleDepartureTests`). The arm reads no on-screen
  flag on purpose: the argument is the design-decisions entry's.
  **Jump's full-screen arm goes around the gate on purpose
  (#2939)**: Jump means to switch and `switchDesktop` reaches no
  native full-screen Space (#670), so a Jump to a window hosted on
  one — tracked `isFullscreen`, or away on a census `fullScreen`
  Space (#2930), judged by the one `isFullScreenHost` — goes through
  the one `jumpToFullScreen`, which activates the app FIRST and then
  raises (`AXHelper.activateThenRaise`), never `AXHelper.raise`.
  No implicit raise calls the arm, its seam or its raise. An away
  window's element comes from `AwayElements`, read through
  `KiwiCore.awayElement(of:)` alone and never a remote-token scan,
  which is a ruling of its own; a press on it reads the window id
  beside the act, so no other window takes it (#3951,
  `WindowActionWiringTests` ▸ `awayCloseChecksTheWindow`); and a removal
  path that can vanish a window to any Space nobody shows releases its
  registration BEFORE it emits `.windowDestroyed`, in the same turn,
  since the gone handler claims the element there for Jump and for a
  Desktop move's frame write (#3048). A path whose release must follow
  the destroy notes the element first through
  `AwayElements.noteRelease`, as `departEagerly` does
  (`DesktopMoveCrossingTrackedTests` ▸ `followWritesInItsTurn`). A window with no
  element brings its app forward (`docs/accepted-limitations.md`).
  `JumpFullScreenSeamTests` holds the raise's one home, the seam and
  the arm to Jump and both twins to the pin, `DesktopRaiseGateSeamTests`
  every other raise site to the gate, `JumpFullScreenTests` the arms
  and the sweep's order; the
  argument is the design-decisions entry's.
- **A finger pan's edge raise moves the key and never state focus
  (#4515).** The raised window's report is dropped for as long as the
  pan lives, through `isRowPanRaise` ahead of the self-echo drop,
  whose stamp a resting hand outlives; a click on it still counts
  (`RowPanTests` ▸ `edgeRaise`). So the Space's focus, the Desktop's
  memory and the ring stay on the start window, a split of state and
  key that ends at the lift. A pan that ends on its start window
  raises that window back and owes `raiseFloatsAbove` itself, since
  no focus change pays it.
