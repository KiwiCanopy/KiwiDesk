---
paths:
  - "Sources/KiwiDeskCore/Power/CrashRecovery.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot*.swift"
  - "Sources/KiwiDeskCore/Models/HeldOrigin.swift"
  - "Sources/KiwiDeskCore/Models/ScrollRest.swift"
  - "Sources/KiwiDeskCore/Models/SessionRatios.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Models/WindowModel.swift"
  - "Sources/KiwiDeskCore/State/CrossSessionMatch.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
  - "Sources/KiwiDeskCore/State/PocketSlot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Restore*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CrossSession.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+InPlaceRestart.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Teardown.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/BootRun.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalStage.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AwayBootSeed.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Columns.swift"
---

# Snapshots, restarts and restore

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A new stored property of `Space`, of `ManagedWindow`, of
  the session value types inside them, or a new WindowID- or
  SpaceID-keyed store on `StateCoordinator`, `TilingEngine` or
  `KiwiCore` answers whether an in-place restart carries it
  (#930).** The in-place snapshot (`StateSnapshot+InPlace`)
  carries the session memory a relaunch otherwise starts fresh,
  because a restart that lays the desk out differently is
  visible after all; it is written by the in-place stop's
  capture ALONE, so a quit and a crash still start sizing fresh,
  while a wake keeps the live sizes (#4236, `SizeCarryTests`), and a boot more than `CrashRecovery.inPlaceSessionBound`
  after the capture drops it. A store that changes what a layout
  draws rides it, or is named with its reason in a register:
  `SnapshotCarryCensusTests` round-trips every field of `Space`
  and `ManagedWindow` — `ScrollRest` leaf by leaf — and
  `SessionRatioCarryTests` every Desktop's `SessionRatios`, the
  older one-entry record adopted on the Desktop shown included; `SnapshotStoreCensusTests` classifies every
  id-keyed store the shared `idContainers` walker reaches,
  `floatFrames` (#1675) and the size-bound learner's ledgers
  named as left behind. A Space's session is adopted AFTER its
  membership: re-filing a window drops its weight.
- **A new window-keyed stored property on `StateCoordinator`,
  `TilingEngine` or `KiwiCore` joins `WindowStoreDoorParityTests`'
  register (#4001)** and answers each door — a tab's re-key, a
  close, an app's exit after a hide, the census prune, the #634
  reset — or gives its reason there. One wrapped in a type of its
  own (`PlacementLedger`) is outside the roster: its doors are
  paired by hand, which review checks
  ([state-and-layout-focus-distrust.md](state-and-layout-focus-distrust.md)).
- **A change that widens the quit gather carries what it
  overwrites through `CrashRecovery.stopCarry` (#1864).** Session
  state the next launch owes back because the gather moved the
  window rides EVERY stop's capture — a quit's, an in-place
  restart's and the logout freeze's kept file — and never a plain
  autosave, so a crash, which moved nothing, still starts it
  fresh — save a debt owed to a window not yet arrived, which
  rides every capture, its float with it (#2008,
  `QuitFloatReturnTests` ▸ `owedFloatRidesACrash`); the stop
  captures BEFORE it gathers
  (`StopCaptureOrderTests`). The hand float is the one carried,
  since the gather places every float (`QuitFloatReturnTests` ▸
  `onlyAStopCarries`), and `SnapshotStoreCensusTests` names such
  a store's `.stop` tier.
- **The in-place payload is a stored cross-version shape
  (#930).** Build N writes the session file and build N+1 reads
  it, so `SpaceSession`, `WindowSession`, `SessionRatios`'
  coding, the per-Desktop `DesktopRatios` record with
  `SpaceSession`'s `desktop_ratios` (#2921,
  `SessionRatioCarryTests`), `ScrollRest`'s and `StickyScope`'s
  raw values are
  stored values in AGENTS.md §5's sense — and so are the held
  record's `StateSnapshot.HeldRecord`, `HeldOrigin` and
  `HeldOrigin.Arrangement` keys, the pocket's `PocketSlot` keys and
  `Phase` raw values (#2446, `PocketEdgeTests` ▸
  `storedKeysArePinned`) and the snapshot's `pockets` list, whose
  decode keeps reading a 4.0.0 file's single `pocket` slot while a
  4.0.0 capture can reach it and drops an unreadable slot alone
  (#2678, `PocketSnapshotCrossingTests`), and the snapshot's own
  `arrangement`, which every snapshot carries (#1646,
  profiles-space-holds.md), each window record's `app` and `title` — the
  stable key a cross-session match reads (#1385) — and its
  `floating`, the stop-carried hand float (#1864) — and the
  snapshot's `frozenForLogout` mark, and its
  `arrangementRecords` — #1230's record
  per saved profile and per composed Standard, keyed by the
  arrangement and Space name (#1802, #1829,
  `ProfilePartitioningRestartTests` ▸
  `unreadableRecordIsIsolated`), its `temporaryLineups` (#4234,
  `NewLineupSwitchTests` ▸ `unreadable`), and each Space record's
  `pending` key. A snapshot field that names a Space is renamed in
  `StateSnapshot.renamingSpaces` with the records. Every Space record a capture builds carries
  the windows that Space filed and that have not arrived —
  `pending`, or a held Space's `held.remembered` — through the
  one `StateCoordinator.spaceRecord(of:session:)`, quit and
  in-place stop alike (#2008, `PendingFilingCarryTests`). The
  list's ORDER is the stored slot order, so every writer and
  reader of the `pending` and `held.remembered` shapes keeps it,
  the capture sorting through the one `slotOrder`; the start
  gives each window its place as its slot, and the boot census
  resumes a carried filing it finds up on an away Desktop as the
  departure it was, through the one `resumeCarriedDeparture`, so
  its return is ranked (#2907,
  `PendingSlotCarryTests`, `AwayBootSeedTests` ▸
  `carriedFilingResumes`). Each
  record decodes its
  payload on its own and a payload it cannot read costs only
  itself — sizing starts fresh, the arrangement restores
  (`SnapshotCarryCensusTests` ▸
  `unreadablePayloadKeepsTheArrangement`, and for the stamp
  `HeldSpaceRestartRecordTests` ▸
  `unreadableArrangementCostsOnlyItself`); so a change to these
  shapes may lose one restart's sizing and nothing else, and a
  change that must not owes the old spelling a decode.
- **Any path that makes KiwiDesk relaunch itself announces it
  through the one door, or it gathers (#930).** The in-place
  intent is SENT, never inferred — a stop and a restart reach
  the app as the same SIGTERM — through `announceUpdateRelaunch`
  (Sparkle's relaunch) or `prepare_restart` (`service restart`,
  identity-gated), and only `stop()` consumes it, within its
  bound (`InPlaceRestartTests`, `InPlaceRestartWiringTests`).
  Announce again before a quit is sent again, since Sparkle
  announces once and the quit question withdraws the intent
  (#4345, `UpdateSessionTests` ▸ `retryAnnouncesFirst`).
- **A snapshot write honours the logout freeze through
  `CrashRecovery.isFrozenForLogout` (#1385).** On the macOS 27.0
  restart measured on 2026-10-07, macOS closed the other apps'
  windows before KiwiDesk's own stop, so a write once
  `NSWorkspace.willPowerOffNotification` has posted saves an
  emptied desk over the last real arrangement; only an announced
  in-place restart outranks it (`LogoutAutosaveFreezeTests` ▸
  `frozenStopKeepsTheAutosave`, `InPlaceRestartTests` ▸
  `inPlaceOutranksLogoutFreeze`). The freeze's own write is the
  second sanctioned exception: macOS quits the apps about 14 s
  before the notice (2026-10-09), so the freeze writes back the
  autosave from before the burst of closes — or the last one
  when there was none — marked `frozenForLogout`
  (`LogoutRollbackTests` ▸ `closesRollBack`, `appExitsRollBack`,
  `onlyTheFreezeMarks`). The burst is read off the departures the
  gone handler classified, a quit app's among them, so a new path that
  removes windows from state reports each departure to
  `CrashRecovery.noteDeparture` with whether it was a close.
- **A snapshot is read only in the login session that wrote it
  (#1385).** A logout without a reboot passes the boot gate
  (#633) and reuses window ids, so a write stamps the session
  through `CrashRecovery`'s `write`, refusing when the session
  is unreadable, and a read goes through its `readGated`, which
  drops a file from another login beside the boot gate; an
  unstamped file is admitted only as an older build's announced
  relaunch (`LoginSessionGateTests` holds the two doors'
  verdicts). A new snapshot file, writer or reader owes the same
  two doors. That is review's, not a guard's: no suite can see a
  third door, and the structure is what keeps one rare —
  `fileURL` and `sessionURL` are private to `CrashRecovery`, so
  any new door is written inside that file, beside the two.
- **A file the id gates refuse never has its ids replayed
  (#1385).** It reaches boot only as `takeCrossSessionCandidate`,
  and only when a logout's freeze wrote it or a plain Quit's
  boot or login began inside `CrashRecovery.quitCrossingBound`
  (#1864, `QuitCrossingTests`) — consumed with the file, so
  once; and it
  is applied only through `CrossSessionMatch` and
  `StateSnapshot.rekeyed`, pairing by bundle id, then title once
  the title pass has run, then rank, its late arrivals paid
  through `remember` and `restoredFrames` like #1362's, its title
  pass re-filing through `fileMembership(restoring: true)`, whose
  callers `CrossSessionSeamTests` lists. A user filing while the
  match is open stamps it
  through the one seam, `addFocusedToSpace` — a drop's
  positional filing takes its `after:` form — so no late phase
  undoes it; a new `workspaces.add(` call site is classified in
  `CrossSessionSeamTests`. The match is pinned to the
  arrangement live at arming, never the snapshot's: a login
  under another arrangement than the logout's — docked, then
  undocked — would otherwise starve both late phases
  (`CrossSessionArrangementTests` ▸ `foreignBootFilesByName`). A
  late phase files exactly as the ordinary restore does:
  membership by name into a Space that exists, never a mode,
  never a new Space; any later arrangement change closes it
  (`CrossSessionRestoreTests` ▸
  `arrangementChangeClosesTheMatch`). An
  in-place file that passes the gates is replayed by id and the
  match never arms beside it (`CrossSessionRestoreTests` ▸
  `sameSessionIsNeverMatched`, `plainQuitCrossesInsideTheBound`,
  `secondLaunchMatchesNothing`, `oldIDNamesNothing`,
  `titlePassRespectsTheUser`). A new reader of a refused file
  owes the same, and a new field of the snapshot's records is
  classified for `rekeyed` (`CrossSessionRekeyParityTests`).
- **A restore pays an untracked window's frame at its arrival
  (#1362).** The replay sets frames on TRACKED windows only; a
  slow app's window adopted later kept the boot scan's tile on
  the main display while its Space, a floating one on the
  other display, assigned nothing. `restore` files
  `state.restoredFrames` for every untracked id `adopt`
  remembered (a corner record is no original there either);
  the create fold consumes it ONCE into
  `AppliedEffects.restoredFrame`, and `payRestoredFrame` seeds
  it — never sets it, since the park that follows would capture
  the tile as the original — so the arrival retile's restore
  delivers it on a shown Space and the park keeps it for the
  activation; a layout frame outranks it on a tiled Space. It
  is id-keyed like `rememberedSpaces` and shares its lifetime
  and its rekey (`WindowRekeyParityTests` counts it). Its second
  writer is `claimCrossSessionArrival`, which files a paired
  arrival's Space and frame the same way before the fold
  (`CrossSessionRestoreTests` ▸ `lateArrivalUntilTheClose`). The
  screen-home stand-down stays on the FLAG by ruling: a
  floating-mode member returning on another display follows
  the screen — the flag travels with the window and survives a
  re-file, while floating-mode membership is the space's and is
  exactly what a re-file changes (`FloatFlagReaderCensusTests`,
  whose `ruledToStay` class is the site's census entry). Held
  by `RestoredFrameDebtTests`.
