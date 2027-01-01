---
paths:
  - "Sources/KiwiDeskCore/App/PendingSpaceAssignment.swift"
  - "Sources/KiwiDeskCore/App/FollowFocusIntent.swift"
  - "Sources/KiwiDeskCore/App/MoveIntentLatch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveWindow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveToWindow.swift"
  - "Sources/KiwiDeskCore/Commands/FilingSlot.swift"
  - "Sources/KiwiDeskCore/Models/Space+Place.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverviewDrop.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverviewPreview.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StateProbe.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceMoveBlock.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+StickyCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Swap*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+DepartureRedirect.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverviewMoves.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverviewRefusal.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FloatReanchor.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceChipLifecycle.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier+AwayWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FloatPlacement.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceDisplays*.swift"
---

# Moving a window to a Space, screen or Desktop

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **`moveWindow` re-files a window into its own Space, so a door
  that must not re-file asks the window's Space first** — after the
  sticky gate, which answers a sticky window's own Space with its
  pill — as `move_to_space` does (`MoveToOwnSpaceTests`).
- **A command door that files through `moveWindow` never answers
  `.ok` over a refusal its gates drew** (#3990): it asks
  `spaceMoveRefusal` and `stickyMoveRefused` — the latter at the
  landing it hands `moveWindow` — before the call, as
  `move_to_space` does, or judges the membership after it, as
  layout undo does (`MoveToSpaceStickyAnswerTests`,
  `TravelerFocusedCommandTests`).
- **A window put beside another goes through `Space.place`, in its
  own Space and as a `FilingSlot.beside` in a move** (#4528): it
  counts tiled neighbors, joins the target's track, and releases the
  scroll slot, which an index into `windows` does not
  (`SpacePlaceTests`, `MoveToWindowTests`,
  `ScrollSlotReleaseTests`).
- **An explicit `space:` on a Desktop move is a PENDING
  assignment, paid at the DEPARTURE (#1150)** — never an eager
  membership write for a hidden target, which the reveal
  reconcile would fight (#890's arrival ruling). The command
  records the name (`PendingSpaceAssignment`), the gone handler
  claims it and re-files the departure the fold just recorded
  (`StateCoordinator.redirectDeparture`, which also drops the
  #1207 slot rank, meaningful only in the Space it was taken
  in), and the arrival's remembered-space rule pays it; a
  Desktop its screen ALREADY shows files NOW through
  `addFocusedToSpace`, on the same `isCurrent` gate the #1010
  re-home splits on, and the explicit name outranks that
  re-home. A Space assigned to another screen than the
  Desktop's is REFUSED at the parse — the layout would carry
  the window back (#1010) — and a Space no screen owns yet (one
  not yet created: a live one is placed before anything reads
  its screen, see profiles-screens.md for #1994)
  is accepted on ONE screen only: with more it has no settled
  screen (the layout falls back to the key window's, the
  placement resolve to the menu bar's — two readings, and
  #1150's review found them disagreeing), so it is refused with
  the pin hint, never hand-assigned, because the next
  `resolveSpaceDisplays` would move it back and re-open the same
  undo. A shared Desktop names no screen and macOS moves no frame with
  a window, so a move naming a Space off the window's screen writes
  the frame across before the arrival, or that net drops the name
  (#3048). A tracked window writes at its departure, its frame carried
  on `PendingSpaceAssignment`; an away window writes ahead of its move,
  which waits on the write, so a second Desktop move of it refuses
  until the first lands and its command answers from the parse. A new crossing
  route writes through `writeCrossingFrame` and `FrameApplier.writeAway`
  rather than a write of its own, which is review's, and a read-back
  asks `readWindowBounds`, never `screenHolding`, whose fallback passes
  a failed write, and stands down once the window arrived. A window the
  write cannot reach is refused through `canWriteCrossing`
  (#3033, `DesktopMoveCrossingTests`, `DesktopMoveCrossingTrackedTests`,
  `FrameApplierWriteAwayTests`, `DesktopMoveSharedSpaceTests`). A
  window already away produces no
  departure: its filing is written at once through
  `StateCoordinator.fileAwayMove`, always `.departed` so the #1010 net
  answers its arrival, a follow onto a shown Desktop owes Move here's
  plain arrival focus and never a #1007 debt, and its move re-reads
  the ledger's hosts in the reap, with no prune, rather than writing
  `nativeSpace`; a plain move is the one reader that takes a parked
  entry, and a follow refuses one (#3034, `DesktopMoveAwayTests`).
  Carry the screen a
  Space lands on ON the resolution
  (`SpaceTargetResolution.space(_:landing:)`) and hand it to the
  sticky gate as `landingOn` — the gate reads a nil assignment
  as "elsewhere", so the thread is load-bearing exactly where
  the carried value and the ledger read disagree
  (`DesktopMoveSpaceGateTests` ▸ the single-screen landing case
  is that arrangement; the assigned case cannot red it). Create
  the Space where it is FILED — the shown route's filing, the
  hidden route's CLAIM at the departure — never at the parse or
  the record, or a refused move or an expired name leaves an
  empty Space (`DesktopMoveSpaceTargetTests` ▸ the bridge
  refusal and the expired name); `livingRememberedSpace` drops a
  record whose Space is gone. At the ARRIVAL the #1010
  screen-home net outranks the name — a Space moved to another
  screen between the command and the reveal is what that net
  exists for — and a change that lets the name win owes that
  suite's arrival-precedence case a new verdict. The explicit
  Space is a MEMBERSHIP write where a bare Desktop move is not:
  it takes `stickyMoveRefused` before anything moves, and every
  membership filing — this route, `moveWindow`, the #1010
  re-home, the Space Bar spring drop — goes through the one
  `fileMembership` (add, float placement or else re-anchor,
  focus stamp, emit), save a swap's trade (#2509), which moves
  two windows in one step through the one `fileTrade` — both
  doors settling through the one `settleFiling`, which
  `PendingSpaceSeamTests` counts —
  never a hand copy of that list, which is how the re-anchor went
  missing once; no fixture can see a float cross fake screens, so
  `PendingSpaceSeamTests` counts the callers and pins the
  re-anchor inside the helper. The ONE ruled exception is the
  #492 drop-commit (`relocateAcrossDisplay`), which files where
  the POINTER placed the window — a float since #1686 — and so
  must never re-anchor; routing it through `fileMembership`
  would move the float off the drop, and
  `PendingSpaceSeamTests` ▸ `dropCommitNeverReanchors` holds its
  body free of both. A float trade (#2887) is the third: the
  window that floats takes the float's frame, already on the
  target's screen, through `settleFiling`'s `placedAt`, handed by
  `fileTrade` alone and placed by `placeFloating(_:at:)`, never
  centred or re-anchored; its flags move ahead of the trade in
  `writeFloatTrade` (`PendingSpaceSeamTests` counts the caller,
  `SwapFloatTradeTests` holds the trade). The ledger is bounded
  and per window, rekeyed on a tab switch; a new route that produces a departure
  claims through the gone handler rather than beside it, and
  `PendingSpaceSeamTests` is the register of those wirings.
  `DesktopMoveSpaceTargetTests` drives both routes and the
  control through the real dispatch and fold,
  `DesktopMoveSpaceGateTests` the refusals and the gate;
  `PendingSpaceAssignmentTests` holds the record.
- **A follow owes the window it sent away a focus, and pays it
  at the ARRIVAL** (#1007). `move_to_desktop_and_follow` onto a
  Desktop nobody is showing cannot focus the window at the moment
  of the move — AX does not list a window on an unshown Desktop —
  so `FollowFocusIntent` records the debt and the `.windowCreated`
  arm pays it, that being the moment the window is addressable
  again. Three obligations, and violating any of them leaves
  the behavioural suites green — `DesktopFollowTests` drives the
  paid path end-to-end and stays green through all three
  (guard-prover, #1007): the debt is recorded **only** for a
  switch that HAPPENED
  (a Desktop already shown produces no vanish and no reveal, so a
  debt recorded there is never drained); paying it is a space
  SWITCH — activate, focus, emit — because a bare focus leaves
  `focusedWindowID` naming the space the user left, so their next
  command acts there; and the departure stands the close-return
  raise down through the one `closeReturnRaiseStandsDown`
  predicate ([state-and-layout-raise-order.md](state-and-layout-raise-order.md),
  the #936 clause) rather than beside it.
  Key the drain to the arriving WINDOW, never to the reveal: a
  reveal is not scoped to the window that owes, so an unrelated
  switch inside the drain window would pay the debt and yank
  focus mid-swipe.
  A follow's eager departure takes its presence from the host
  `departEagerly(_:to:)` names, hosted and unshown, over any answer
  `gonePresence` read, never over no answer, where a ledger entry
  would have no census behind it (#3052,
  `DesktopFollowAcrossScreensTests` ▸ `departureIsNoClose`,
  `noAnswerFilesNoEntry`); a new eager route names its host the same
  way. The argument is `docs/design-decisions.md`'s.
  `FollowFocusSeamTests` is the register of the production
  wirings — add a site there in the same change, since deleting
  any one of them leaves `FollowFocusIntentTests` fully green
  while the follow silently stops carrying focus. The ruling is
  `docs/design-decisions.md`'s.
- **Preview a move with the code that makes it** (#4528): the same
  `place(…by:)`, its leaf on a copy of the state under `onProbe`.
  Write nothing there that `onProbe` does not put back: no log, no
  undo history, no event (`SpaceOverviewSeamTests` ▸
  `oneStateSwap`), and compare the preview with the act per layout
  (`OverviewPreviewTests` ▸ `sameAsTheDrop`).
