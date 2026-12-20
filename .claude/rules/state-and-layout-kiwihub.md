---
paths:
  - "Sources/KiwiDeskCore/App/Jump*.swift"
  - "Sources/KiwiDeskCore/App/DesktopOverview*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Jump*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverview*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveHere.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KiwiHub.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+TradedRecord.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+FocusRecency.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutPicker.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
---

# KiwiHub and the window switcher

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **The window switcher's Move here owes a plain ARRIVAL focus, never a
  follow (#1875).** `JumpState` records it only where a move was
  DISPATCHED for that window — a hop the bridge accepted, an
  un-minimize — so the arrival is certain; the `.windowCreated`
  arm pays it with a bare focus while the Space it was owed for
  is still active. **Its two debts are paid apart (#2883)**: the
  filing — a Move here that landed elsewhere filed there through
  `fileMembership` (a hidden Space parks it), a hopped float
  placed through `reanchorFloat`, both only while that Space
  exists and the sticky gate passes — is the move the user asked
  for and is paid at the arrival whatever was pressed, focused
  or switched since, never ahead of the arrival, which may not
  come; only the focus stands down off that Space or after a
  press or a commanded focus since. Past
  `FollowFocusIntent.drainWindow` neither is paid
  (`JumpFocusTests`, `JumpMoveHereCrossScreenTests` ▸
  `pressStillFiles`). KiwiHub's swap with a window on a hidden
  Desktop (#2884) pays both of its halves through these same
  doors, never a payer beside them. The hop goes first, so no
  refusal leaves yours on another Desktop. The two windows trade
  their departure records whole, rank and break provenance as one
  value: the away window's record is taken unpromoted
  (`takeDepartureRecord`) and rides your pending name
  (`carry(_:to:)`), and `redirectDeparture` hands your own record
  to the hop while it is still away, so its arrival fold returns
  it into your slot; an arrival ahead of your departure is seated
  through `Space.seat` on that debt (`JumpState.SwapSlot`)
  (`JumpSwapAwayTests`, `PendingSpaceSeamTests`). Its swap with a
  minimized window rides Move here's un-minimize the same way and
  writes nothing to yours before the arrival; at the arrival, after
  the focus payment and off the handler (`JumpState.afterArrival`),
  yours is minimized first and the arrival seated only once that
  write took, so a refused minimize leaves a plain Move here, never
  yours without its slot (`JumpSwapMinimizedTests`). The hidden-app Move here never takes that
  split: its window is named by the app's first honored focus
  report, not by a dispatch, so a press or a commanded focus
  since stands it down whole (`JumpHiddenAppTests` ▸
  `pressStandsDown`). Keep it off `followFocus`: that debt
  pays as a Space switch and, while it stands, holds the #1207
  return and the #1564 sticky return down — the follow's
  register therefore names no Jump site
  (`JumpActionsTests` ▸ `moveHereAwayPaysAtArrival`;
  `JumpFocusTests` holds each stand-down arm). **KiwiHub's "here"
  is the Space the area under the pointer shows, read through the
  one `moveHereSpace(in:)` over the `PlacementID` `jumpArea()`
  answers** (#3572) by its list's rows, its Move here and its
  Layout line alike, and its Desktops side reads the overview over
  that same area; never a `DisplayID` read, which names a split
  screen's first area — `awayFilingSpace(on:)` is the Desktop
  move's, not KiwiHub's (`JumpHereAreaTests`,
  `JumpMoveHereTargetWiringTests`, `DesktopOverviewAreaTests`);
  and an arm makes that Space active through
  `enterMoveHereSpace` only once its move is dispatched, so a
  refusal switches nothing and the arrival pays in the active
  Space (#2791, `JumpMoveHereScreenTests`); the `move_here` verb
  has no panel and keeps the focused Space. Move here's hop
  (`hopAwayWindows`' `only:`) may take a window from any screen's
  Desktop while `gather`'s keeps its own screen's, and the hop owes
  its focus with `relocates`, since a landing on another screen —
  or under one shared Desktop set — is not certain (#2770,
  `JumpMoveHereCrossScreenTests`). A hop that lands where it was
  filed owes no filing, so its payment places a float through
  `reanchorFloat` itself — a ruled exception beside the #492
  drop-commit, since macOS moved the window with no write of ours
  and an app may report its pre-move frame — and only for a hop,
  never a plain Jump's un-minimize (`JumpMoveHereTargetWiringTests`).
  A Move here on a
  HIDDEN app owes its second debt, `JumpState.owedApp`, to the
  window the unhide brings back focused, and it is paid at that
  app's first HONORED focus REPORT rather than an arrival — ahead
  of `rememberHonoredFocus`, so the #1207 memory files the Space
  the window now holds, and ahead of the focus follow, which would
  otherwise switch away to it; the handler, not the payer, decides
  whether that report retiles (`JumpHiddenAppTests` ▸
  `reportWiring`, `onePass`).
- **An app's recency is stamped only by `noteAppActivation`, on
  the shared `focusTick`, and ended only by the app's exit through
  `forgetRecency` (#3135).** KiwiHub's app strip reads it through
  `appRecencyRank` and `jumpApps` alone; never add a second
  app-recency store, and never let the strip's order and
  `focus_app_window`'s cycle share one (`docs/design-decisions.md`
  ▸ KiwiHub's app strip; `JumpAppStripTests`).
- **KiwiHub's "your window" is one reading per snapshot (#3168):**
  the window the list leaves out and the greyed current window it
  names are both `jumpFocusedWindow()`, drawn only where it is also
  `jumpSwapPartner`'s answer so the row and ⌥↩ never name two
  windows, and its app's tile is
  placed first in `jumpSnapshot`, never left to recency; a second
  reader of "the window you are in" in the list takes that value
  (`JumpYoursTests`).
