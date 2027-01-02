---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayWindows.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayBootSeed.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusSeed.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverviewFullScreen.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarItems.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PreFold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RekeyEvent.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Reset.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WakeFocus.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+PocketPlace.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+DepartureRedirect.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowDestroyed.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Rekey.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+EffectiveMembers.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
  - "Sources/KiwiDeskCore/Models/Space+TrackState.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Models/Space+Rekey.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Pending.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarRun.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarContent.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BootUnknownWindows.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Minimize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppExit.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+GoneAtExit.swift"
  - "Sources/KiwiDeskCore/State/AppliedEffects.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Adopt.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/LifecycleReason*.swift"
  - "Sources/KiwiDeskCore/Events/AwayElements*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopFocusMemory*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSettle*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpaceBoot*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ShownDesktop*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+StickyReturnFocus*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalStage.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Columns.swift"
---

# Departed and away windows

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A Desktop switch is not a close (#1207).** Leaving a Desktop
  folds its windows as destroys, and the close-return walk moves
  `Space.focused` down the departing windows to nil — or onto a
  carried sticky window (#1145), the one member that stays — so
  on the return the first re-track used to take the vacancy
  (#636's nil arm) and the settle asserted it. Each space's last
  HONORED focus is remembered in `DesktopMemory.honoredFocus`,
  written at the focus REPORT (`handleWindowFocused`, after the
  honored verdict) under the native Space the WindowServer hosts
  the window on (`NativeSpaces.nativeSpace(of:)`) — a writer
  other than the report goes through `rememberHonoredFocus` and
  joins `ReturningFocusSeamTests`' register; the frontmost seed
  (`seedStartupFocus`: boot, the AX grant, the wake restore) is
  that one other writer, OS truth about the window focused NOW,
  and so retires a standing return debt as a report does (#1345,
  `StartupFocusSeedTests` ▸ the seed's two cases) — never a fold,
  never the switch handler, and never under a cached
  Desktop: the device showed a fast app's own AX observer folding
  its windows BEFORE the switch notification, so a handler-time
  read remembers a focus the walk already moved, and a report
  that beats the handler would be stamped with the Desktop being
  LEFT (log, 2026-09-02; the same measurement is the #40 caveat
  on `WindowGoneReason.classify`'s stamp). The arrival arm owes
  the target space's entry for the snapshot's `mainCurrentSpace`
  — the main display's current native Space, with the global
  fallback where the topology cannot name that display (shared
  mode) — as
  `DesktopMemory.returnFocus`, a second `FollowFocusIntent`
  INSTANCE (same drain key, the arriving window; same
  cardinality), only for a window GONE from state: a present one
  — a carried sticky, or a window macOS restored and KiwiDesk
  already honored — needs nothing, which is how the restore
  never prefers the sticky and never yanks a focus the OS got
  right; and a focus HONORED in the active space while the debt
  stands RETIRES it (`rememberHonoredFocus`, the third reader of
  the debt) — the report is the OS's or the user's own choice,
  and the owed window's later arrival must not pay over it (CI,
  2026-09-02: `OpenOrFocusRingTests` ▸ the re-track after the
  focus report). The payment claims BEFORE it raises, so its own
  echo finds nothing to retire. A return owes one more window,
  outside that memory: the sticky window its Desktop was LEFT with
  (#1564), carried, or focused away from its home Space (#4233).
  While that window is on the arriving Desktop and not listed yet, owe
  it alone, and past the settle pay it at its arrival, within
  `FollowFocusIntent.drainWindow` and in the Space it was deferred in
  (`StickyVisitorReturnTests`). It is filed at the DEPARTURE by
  `rememberDeparture` from `lastHonoredOn` — macOS's restore report beats the handler and
  overwrites the memory, so the departure's filing is what
  survives; the handler only COPIES that report-time memory and
  never reads a live focus — owed by `oweStickyReturn` behind the
  follow's precedence, taken at the head of every settle and paid
  there by `payStickyReturn` once the window is here, standing down
  on a press or a commanded focus since the return — never on a
  focus REPORT, unlike the #1207 debt, since macOS's own restore
  may land after the handler and is the report this debt
  overrides; a ⌘-Tab inside the settle's 600 ms is the residue
  (`StickyReturnFocusTests`, `ReturningFocusSeamTests`). The `.windowCreated` fold takes the debt mirrored in as
  `returningFocus` (the `arrivalDisplay` pattern) and rules two
  clauses: the owed RETURNING window takes the focus even beside
  a non-nil one — and into the ACTIVE space only
  (`ReturningFocusFoldTests` ▸ `returnIntoInactiveSpaceIsNotPaid`)
  — and while it is still `.departed` from that space no other
  returning window may claim the vacancy. The arrival arm
  RETIRES the last return's debt before deciding whether to owe
  a new one — a debt lives from one return to the next, never
  across a return that owes nothing — and owes nothing while a
  follow (#1007) stands: the verb named its window, and two
  debts paid on one arm would let the last re-list win. The
  payer runs in the `.windowCreated` arm, where the owed window's
  arrival ENDS the debt either way — raised with the settle's own
  shape (`refocusRetile: false, warp: true`), so the state pick
  becomes the OS's and the arrival retile pans to it, or dropped
  where the fold declined; `desktopSettle` stands its refocus
  down while the debt is owed — raising `Space.focused` there IS
  the first-in-row jump — and an unpaid debt expires at the
  follow's bound, macOS's own restored focus standing (the
  accepted-limitations row); the #634 arrangement reset forgets
  the memory with `rememberedSpaces`. A window returning from a
  CLOSE is a NEW window (#1414/#1561): the gone handler marks the
  departure through the one `rememberClosedDeparture`, inside its
  `closed` arm and nowhere else — a Desktop `vanished` keeps
  #636's rule, a hide #913's — and the fold, consuming the mark
  on EVERY arrival, drops the departed memory, the slot record
  and any restore filed over them since — frame included, the
  close outranking a snapshot adopted after it
  (`ClosedReturnPlacementTests` ▸
  `restoreFiledAfterTheCloseDoesNotOutrank`) — and takes the
  new-window path: the app rule, else the active
  Space, the focus a new window gets there, its old slot and
  break given up (`ClosedReturnPlacementTests` ▸
  `closedReturnLandsWhereYouAre`, `closedReturnFollowsTheAppRule`,
  `closedReturnGivesUpItsSlot`); the departed memory and the
  slot record are read at a return only where no mark was filed
  — a Desktop `vanished`, a hide — and a placement path that
  reads them for a marked return re-opens #1561. The mark rides
  the re-key with the departed memory
  (`ClosedReturnFocusTests` ▸ `markFollowsRekey`, and
  `WindowRekeyParityTests`' count) and a path retiring that
  memory retires the mark beside it; and the report
  that follows is intended, never an exemption in the #1161
  predicate (`ClosedReturnFocusTests`, `ClosedReturnSeamTests`
  the one writer inside the arm). The ROW comes back too: a
  departed window carries its slot in `departedSlots` —
  written at a departure by `rememberDepartedSlot`, and at a
  restart by `rankRestoredRow`, `seatTrackedPending` and
  `refilePending` alone, whose
  ranks order the restored row and then the carried list and
  carry no hand-off link, an in-place restart adding the share and
  a sole head's own break (`adoptDepartedShares`), so
  `forgetRestoredFiling` retires one with nothing to promote
  (#2907; the residue is `docs/accepted-limitations.md`'s).
  Write a `.restored` filing only through `remember` or
  `refileAway`, which retire any older slot,
  `renameRememberedSpace` being the one carry that keeps its
  rank, so no `.restored` filing inherits a slot no restart gave
  it (#3879, `RestartRowOrderTests`,
  `CrossSessionSeamTests` ▸ `restoredHasThreeWriters`) — and the
  fold re-inserts a `.departed` return, and a `.restored` filing
  the restart ranked, by RANK against the members already back,
  a departure counting both as siblings — never at the index,
  which a later slot already back would overtake
  (`ReturningSlotFoldTests`) — and AHEAD of the track spawn
  rule, which placed a return as a new
  window, at index 0 in re-track order under `own_track`/`first`
  (#1387). The return takes back the BREAK it had too:
  `Space.remove` hands a departing head's break to its successor,
  so the record carries the break's provenance
  (`Space.BreakProvenance` — member, head, or handed), read off
  the Space's own `handedBreaks` set, which is the LIVE truth for
  a member still in the row — the record is the copy for a window
  no longer in it. The hand-off has ONE door,
  `handTrackBreakToSuccessor`, which every membership writer
  reaches through `Space.remove`, and a handed break is NEVER
  handed on (owner ruling, 2026-09-15) — the door drops it
  instead, so the hand-off is one hop, its head re-inserts its
  own on return, and a stray break lives at most one Desktop
  stay. The door hands as an OWN break; a writer that MARKS one
  handed (`markHandedBreak`) records its holder on the departure
  record first, in the same fold, and marks from THAT record —
  never from a link an earlier departure left
  (`DepartedSlot.handedTo`, read through the one `handOffTarget`
  ahead of the removal, and spent on EVERY arrival whatever the
  route, since a restore or a re-home returns a window outside
  the departed branch and a mode flip while the head was away
  is where a stale link came from) — so a head quit or
  moved hands for good, no record being able to reclaim it
  (`HandedBreakEnderTests` ▸ `unrecordedHandOffIsOwn`,
  `staleLinkNeverMarks`, `restoredReturnNeverMarks`). The link
  is consumed by the return's
  take-back and by the promotion, which both refuse a holder
  that dropped the break —
  never a positional guess, since a member back ahead of its
  head sits between the two and a head whose successor already
  held a break handed nothing. A head gone for good makes its hand-off permanent: a
  departure record ends only through `retireDepartureRecord`,
  which promotes the named holder — live, in the Space; away, on
  its record — ahead of dropping it, `DepartedSlotRetireSeamTests`
  refusing a bare `departedSlots[id] = nil` anywhere else, the
  gone handler's `.closed` arm being the one promote-without-retire
  since the rank is kept for later arrivals
  (`HandedBreakEnderTests` ▸ `everyEnderPromotes`,
  `ClosePromotesHandedBreakTests`) — while a hide or a Desktop
  departure keeps it revocable. The residue the ruling accepts: a
  departing window of ANOTHER Desktop, live in the same-named
  Space for the settle's beat, hands its break into this row the
  same way, and the stray column lasts until that holder's next
  departure (`docs/accepted-limitations.md`). Keep the rank and the provenance
  ONE value, so every ender and the re-key carry both or neither
  (`ReturningSlotTrackFoldTests` ▸ `rekeyCarriesTheProvenance`).
  The secondary-display arm owes nothing — not because it activates
  no Space, which stopped being true in #1230, but because the
  debt is recorded per SPACE at the focus report and paid by the
  create fold, while that arm moves a DISPLAY
  (`SecondaryDisplaySpaceTests`; `accepted-limitations.md`
  carries the residue). `ReturningFocusFoldTests` pins the fold and
  `DesktopFocusMemoryTests` / `DesktopFocusPaymentTests` the path
  through the real handlers, so
  a DELETED site reds there; `ReturningFocusSeamTests` is the
  register of the wirings' placement and order, which is what it
  adds: a site MOVED or DOUBLED still pays in a fixture whose
  events arrive in one order. Add a site there in the same
  change; the follow's own register pins that the follow
  instance never calls `forget()`. The ruling is on the issue and
  in `docs/design-decisions.md`.
- **A window on an away Desktop is KNOWN, in a ledger beside
  the state — never a member (#1146).** `StateCoordinator
  .awayWindows` (pid, app, bundle id, native Space) is written
  on a `vanished` (`KiwiCore.handleWindowGone`) — confirmed by the
  compositor, or named by a follow's verb, which the census then
  reconciles (#3052, [state-and-layout-window-moves.md](state-and-layout-window-moves.md)
  ▸ the #1007 bullet) — and by the boot seed (`seedAwayWindows`) — a new FILING goes
  through one of those two, never an assignment beside a call
  site (review's: nothing scans for one). **The BOOT SEED admits
  only a window that is UP** (#1234, `AwayBootSeedTests` ▸
  `skipsParked`, `allParkedArmsNothing`): every reader requires
  it, so a parked entry serves nobody, and it can only LEAK —
  nothing tracks such a window, so no return ends it, and the
  compositor still hosts it, so no prune does either. An immortal
  entry keeps the 5 s census armed for the life of the process,
  which is why this is a leak with a cost rather than clutter.
  The gone handler needs no such clause and carries no guard for
  one: it writes only for a window that WAS tracked, and a
  tracked window that is minimized stays tracked, so it never
  reaches that path parked. A THIRD writer would owe the seed's
  clause and a case of its own — the two above see
  `seedAwayWindows` alone (measured, `guard-prover` 2026-09-03). The enders differ by
  what they mean: the RETURN pays whatever named the window (the
  create fold and the arrival arms), the #634 reset forgets the
  memory with everything else (`forgetDesktopFocus`), and the two
  enders for a window GONE FOR GOOD — the census prune
  (`pruneAwayWindow`) and the app's exit (the `.appTerminated`
  pre-fold in `KiwiCore+Events.swift`) — retire what still names
  it through the one `retireAwayDebts(of:)`: the #1207 memory
  and every arrival debt (`AwayLedgerTests` ▸ `pruneRetiresDebts`,
  `exitRetiresDebts`). The gone handler makes the same call for a
  window its app's quit closes (#4002, `AppExitDoorTests` ▸
  `exitRetiresTheDesktopFocus`); a new gone-for-good ender takes the same
  call. The departure's space and rank stay in #1207's two
  records, and the three are read together. An
  entry ENDS on the return (the create fold), on a census that
  no longer hosts the id (`refreshAwayWindows`, which emits the
  corrective `closed` — at the Desktop settle and on the 5 s
  `awayCensus` task while the ledger is non-empty — at
  `awayBackstopInterval` while WindowServer's destroys are live and
  the per-window read resolves, since a destroy of an away id then
  prunes it on `readWindowSpace`'s `.gone`, accessibility-heal.md's ruled
  exception (`AwayDestroyPruneTests`) — on the app's
  exit, on the #634 reset with `rememberedSpaces`, and moves on
  a re-key (`WindowRekeyParityTests`' fixture populates it, so the
  reflection scan discovers the container; `AwayLedgerTests` ▸
  `rekeyFollows` holds the move). A prune retires all three
  records through the one `StateCoordinator.forgetGoneForGood`.
  **What an app's exit decides about a live window is decided at
  that window's close (#4002).** The event loop closes each one ahead
  of `.appTerminated`, at the one door `EventLoop.retireExited`, all
  under one layout pass (#4433, `AppExitOnePassTests`), so a
  new exit route takes that door, and an arm of `.appTerminated` that
  reads `state.windows` runs over nothing. A close that must tell a
  quit asks `KiwiCore.quitsNow(_:)`: the gone handler does, so a
  window still registered at the quit is `closed` whatever the
  compositor says, and so does the close-return, which leaves a
  quitting successor to its own close. A read that finds an
  observed app whose process no longer runs lets it go through
  `EventLoop.letGo(pid:)`, which tells an exit from a running app. A
  test holding a `KiwiCore` quits an app through
  `KiwiCore.quitApp(_:)`, never by folding the event over live
  windows (`AppExitDoorTests`).
  **An app's exit ends every departed window of that app, a
  HIDDEN one included (#3988).** Read which through the one
  `StateCoordinator.goneAtExit(of:)`, ahead of the fold, and end
  each through the pair a prune takes: `forgetGoneForGood` in the
  `.appTerminated` fold and `retireAwayDebts(of:)` in
  `prepareAppExit` (`HiddenThenQuitTests` ▸
  `quitEndsTheHiddenDeparture`, `quitEndsTheHiddenSplit`). Report
  each to subscribers as one `window_destroyed` `closed`, after the
  fold, from `AppliedEffects.closedAtExit`; a departure record
  therefore carries its app's name and bundle id beside the pid
  (#4046, `DepartedAtExitTests` ▸ `listenerReadsTheEndedState`). A new
  kind of departure that names its app's pid joins that accessor,
  never a loop beside it. A filing that crosses a restart arrives
  with no pid: name its owner at boot, in `recordRestoredOwners`,
  under `DepartedOwner.Kind.restored`, and read an arrival as an
  unhide only from `.hidden` (#4042, `RestoredThenQuitTests` ▸
  `quitEndsTheFiling`, `arrivalIsNoUnhide`).
  **A reader that takes a census absence as gone first asks
  whether the window is hosted on one of the census's
  `fullScreen` Spaces** (#2930): the census lists user Desktops
  alone, so a window left on its native full-screen Space is
  absent but alive — the prune keeps it and the Open or Focus
  reach lists it (`AwayFullScreenTests` ▸ `fullScreenHostIsKept`).
  A boot filing for a window on a hidden full-screen Space reads the
  census's `hiddenFullScreenHosts`, never `hosts`, and goes through
  the seed's one admission, `admitBootAway`, which both arms share —
  the UP clause and the carried departure's resume included — and
  files no Space of its own (#2949, `AwayBootSeedTests` ▸
  `seedsFullScreenUnfiled`, `fullScreenResumesCarried`).
  **The ledger is reach and bookkeeping, never a bar row**
  (#1228): the Space Bar draws the Desktop in front of the user,
  so `spaceBarApps` reads `state.effectiveMembers` alone and a
  new bar derivation that merges the ledger is the bug, not a
  feature. A reader that needs a Space's row as it WILL return
  takes `withAwayMembers(_:of:)` — the fold's own rank insert —
  never a hand merge, and a profile's PARTITIONING record is such
  a reader, since a record that omits what is away forgets it on
  every switch (#1248) — and it also takes every window filed
  there that has not arrived, the snapshot's one
  `pendingFilings(in:)` set, a restored filing and a parked away
  window included (#2015, `PartitioningPendingFilingTests`); a
  reader keyed by app takes
  `awayWindows(bundleID:)`. An entry with NO Space (a boot-found
  window nothing has filed) is UNFILED: every reader carries the
  skip branch — `awayMembers(of:)` omits it, `get_state` lists it
  only at the top level — and a new reader owes the same branch.
  A per-away-id side store prunes itself to the ledger at each use
  and re-checks the id, so it takes no ender or re-key wiring
  (`AwayElements`, #2939). What the ledger must never become: a member of `space.windows`
  with a flag (every `space.windows` consumer would gain an
  exclusion, and the return-by-rank fold above would be
  reworked), or a reason for the sweep to remove anything
  ([accessibility-removals.md](accessibility-removals.md)).
  `AwayLedgerTests` pins the writers, the enders and the merge;
  `SpaceBarAwayTests` the bar's ABSENCE of them (#1228);
  `OpenOrFocusReachTests` the reach and the ring;
  `AwayBootSeedTests` the boot filing order;
  `GoneReasonEventTests` the classification through the handler.
  The ruling is on the issue and in `docs/design-decisions.md`.
  **Two residues on that #1228 clause, both measured by
  `guard-prover` 2026-09-03 and neither closable by a scan.**
  First, `SpaceBarAwayTests` pins `spaceBarApps` and nothing
  else: a merge added in another bar derivation — a new item
  builder, the front-app segment — reds nothing, so each new
  author owes the branch deliberately. KiwiHub's Spaces side
  (#1229) is the ruled ledger reader beside the bars, and it reads
  only what belongs to a Desktop its screens hold: list no window
  of a Desktop no screen shows (#4229, `DesktopOverviewTests` ▸
  `hiddenDesktopIsAbsent`). Two readings are ruled (#3486): a
  window away on a full-screen Space lists on its remembered
  Space's line on its host screen, and while that screen shows a
  full-screen Space its column lists the members, then the ledger
  windows of the Desktop `heldDesktop(on:in:)` names —
  `tilingToggleDesktop`'s record, never a store of its own — by
  rank, then the full-screen ones; the overview's jump asks the
  same resolver at the press (`DesktopOverviewFullScreenTests`,
  `DesktopOverviewMoveTests`). Its moves cross no Desktop: refuse an
  away window there, a swap included (#4233,
  `DesktopOverviewAwayMoveTests` ▸ `awayIsRefused`,
  `DesktopsMoveRefusalTests` ▸ `otherDesktop`).
  Second, the bar is kept clean at TWO independent points — the
  member list (`state.effectiveMembers`, which never yields an
  away id) and the resolution (`state.windows[id]`, which drops
  one) — so EITHER alone suffices and restoring only one is
  invisible: re-wrapping the member list in `withAwayMembers`
  left all three cases green until the away-resolving lookup
  came back too. A reviewer reading a half-revert as harmless is
  the failure mode; the pair is the guard, not either half.
