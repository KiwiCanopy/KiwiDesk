---
paths:
  - "Sources/KiwiDeskCore/App/Jump*.swift"
  - "Sources/KiwiDeskCore/App/DesktopOverview*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Jump*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverview*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveHere.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KiwiHub*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+DepartureRedirect.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+FocusRecency.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Minimize.swift"
  - "Sources/KiwiDeskCore/Models/WindowModel*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowAway.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketAway.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutPicker.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
---

# KiwiHub and the window switcher

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **The window switcher's Move here owes a plain ARRIVAL focus, never a
  follow (#1875).** `JumpState` records it only where a move was
  DISPATCHED for that window — a Desktop move followed onto a shown
  Desktop, an un-minimize — so the arrival is certain; the `.windowCreated`
  arm pays it with a bare focus while the Space it was owed for
  is still active. **Its two debts are paid apart (#2883)**: the
  filing — a Move here that landed elsewhere filed there through
  `fileMembership` (a hidden Space parks it), a followed move's float
  placed through `reanchorFloat`, both only while that Space
  exists and the sticky gate passes — is the move the user asked
  for and is paid at the arrival whatever was pressed, focused
  or switched since, never ahead of the arrival, which may not
  come; only the focus stands down off that Space or after a
  press or a commanded focus since. Past
  `FollowFocusIntent.drainWindow` neither is paid
  (`JumpFocusTests`). KiwiHub's swap with a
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
  (`JumpFocusTests` holds the payment and each stand-down arm). **KiwiHub's "here"
  is the Space the area under the pointer shows, read through the
  one `moveHereSpace(in:)` over the `PlacementID` `jumpArea()`
  answers** (#3572) by its list's rows, its Move here and its
  Layout line alike, and its Spaces side reads the overview over
  that same area; never a `DisplayID` read, which names a split
  screen's first area — `awayFilingSpace(on:)` is the Desktop
  move's, not KiwiHub's (`JumpHereAreaTests`,
  `JumpMoveHereTargetWiringTests`, `DesktopOverviewAreaTests`);
  and an arm makes that Space active through
  `enterMoveHereSpace` only once its move is dispatched, so a
  refusal switches nothing and the arrival pays in the active
  Space (#2791, `JumpMoveHereScreenTests`); the `move_here` verb
  has no panel and keeps the focused Space. A move followed onto a
  shown Desktop owes no filing where it lands in its Space, so its
  payment places a float through
  `reanchorFloat` itself — a ruled exception beside the #492
  drop-commit, since macOS moved the window with no write of ours
  and an app may report its pre-move frame — and only for such a move,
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
- **A door that brings a window here asks `windowIsAway` first, and
  leaves an away one where it is (owner, #4233).** `gather`,
  `move_here`, Move here and Swap here cross no macOS Desktop: only a
  verb that names a Desktop does. `windowIsAway` takes the compositor's
  answer over the ledger's, so a slow app's window still tracked after
  the switch, or minimized on another Desktop, is refused too; never
  read `awayWindows` alone for it. Refuse through
  `awayMoveBlock`, ahead of the pocket, sticky and un-minimize arms,
  each of which would open the window on its own Desktop, and cue
  `cannotMoveHereOtherDesktop` on the focused window. KiwiHub's Swap here
  asks for your own window too, through `jumpSwapPartner`, never
  `focusedWindowID` or `jumpHereFocus` alone (#4262,
  `SwapHerePartnerAwayTests`); the swap verbs do not. A KiwiHub list
  row asks no compositor read per tracked window; the press does.
  `move_here` never falls through to `launch` while the app has a
  window elsewhere, since that reach switches Desktop. A hidden app's
  window is judged at its report against the Spaces shown at the press
  (`JumpState.OwedApp.shown`), never the ones shown then, since the
  unhide may have switched (`WindowStaysOnDesktopTests`,
  `JumpHiddenAppTests` ▸ `otherDesktopStandsDown`).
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
  `jumpYourWindow`'s answer so the row and ⌥↩ never name two
  windows, and its app's tile is
  placed first in `jumpSnapshot`, never left to recency; a second
  reader of "the window you are in" in the list takes that value
  (`JumpYoursTests`).
- **A reader of `JumpSnapshot.entries` that speaks for the open list
  skips `JumpEntry.isUnderMore` (#4525, #4539)**: the
  entries also hold the rows of More windows, such as
  picture-in-picture, which take no strip tile, no count and no
  "used last" (`JumpExtraRowTests`, `JumpExtraWindowTests` ▸
  `outsideTheStrip`). A reader that asks what the window IS — its
  section, whether its app has a real window, a move or swap refusal —
  reads `isExtra` instead, and "used last" reads both; the two differ
  on a minimized extra window and wherever a window rule (#4526)
  says so (`JumpExtraRowTests` ▸ `fieldsAreApart`,
  `JumpExtraWindowTests` ▸ `minimizedOne`). Admit such a window through
  `ManagedWindow.isExtraWindow` alone, never its title's words or
  `isPopup` (`ExtraWindowCorpusTests`), and any other overlay only
  where `KiwiHubWindowRules.titledRule` names it, through
  `jumpPlace(_:)` (#4539). `isExtra` is the row's fact and covers
  both; the verdicts the verbs and the Spaces side share stay on
  `isExtraWindow`, and the Windows side refuses such a row through the
  `listSwapRefusal` and `listMoveHereRefusal`
  (`KiwiHubTitledRuleTests` ▸ `otherSidesStand`, `jumpOnly`). Every builder of a row asks
  `jumpPlace` for the flag, and one of an extra window that is not
  minimized says so through `openExtra`
  (`KiwiHubWindowRuleListTests` ▸ `minimizedExtra`). Never list,
  count, rank or search `JumpSnapshot.leftOut`, the windows on `never`;
  a reader that concludes an app or the list has no window counts them,
  and a re-read of `yours` looks there too (`KiwiHubNeverRuleTests`,
  `JumpLeftOutTests`). A dialog, panel or popup on `never` is in neither
  list, as without a rule.
