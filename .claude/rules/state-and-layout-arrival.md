---
paths:
  - "Sources/KiwiDeskCore/State/ArrivalFocus.swift"
  - "Sources/KiwiDeskCore/State/AppliedEffects.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+WindowCreated.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+ScreenHome.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+ScreenChangePlacement.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ReturnedScreens.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorSettle.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+TitledRules.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalFocus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LateTitledRule.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AreaAtPoint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalStage.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PreFold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GuiAdopt.swift"
  - "Sources/KiwiDeskCore/Models/WindowModel.swift"
  - "Sources/KiwiDeskCore/Models/AppTitleRule.swift"
  - "Sources/KiwiDeskCore/Models/TitledSpaceRules.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AppRuleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMove.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusSpaceWindow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/App/ArrivalProvenance.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalProvenance.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragRelocate.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
---

# Window arrival and app rules

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- The **create fold's spawn grant** — the focus a fresh window
  gets for existing, not one macOS reported — consults
  `ManagedWindow.isTransientOverlay`
  first, and asks **state** rather than the incoming snapshot,
  because the create fold clears the flag when a remembered-tiled
  restore heals the window. A popup that surfaces as an AX window
  collected the whole apparatus of being focused, dismissal
  handoff included, from a grant nobody asked for (#671).
  Weigh the reach before widening this to a slot-wide rule: the
  same flag covers layer-0 dialogs and panels, which `#300`
  ruled behave correctly and want their focus, so barring them
  from the slot would put every focused command on the window
  behind the one being typed in.
  `TransientOverlayFocusTests` pins both arms; the product
  argument lives in `docs/design-decisions.md`. **How an arrival
  may take the focus is ONE mirrored value,
  `StateCoordinator.arrivalFocus` (#3122, #3152)**, written once by
  `KiwiCore.arrivalFocus(of:)` ahead of the fold, as `arrivalDisplay`
  is, and consumed on every arrival. A quiet open's window
  (`.quiet`) takes neither the grant nor a rule follow; a NEW
  window takes the grant only where its app holds the keys
  (`.foreground`), read through the #1322 gate
  (`reportsFromActiveApp`), never a bare `lastActivePid ==`, and
  KiwiDesk's own windows always do (#1281, #1414). The nil arm
  stays for every case but `.quiet`, and `.background` keeps its
  rule follow. A new fold arm that grants focus or sets
  `placedByAppRule` reads that value, never a flag beside it
  (`KiwiVisionAutoOpenWiringTests` ▸ `foldReadsTheMirror`,
  `BackgroundArrivalFocusTests`, `KiwiVisionAutoOpenFocusTests`).
  The fold's TARGET skips the App Rule for a POPUP only —
  `ManagedWindow.isPopup`, an overlay on a raised layer (#1602)
  or with no title-bar button (#2475, a Chromium extension
  popup) — since filed into an unshown Space a popup is parked
  the moment it opens; it asks state, as the grant does. A
  layer-0 overlay with a button, or whose button read did not
  answer, keeps its rule by owner rulings (2026-09-23,
  2026-10-20), so a change widening the skip to the whole flag
  owes that ruling again (`TransientOverlayRuleTests` holds both
  popups, the button and unread controls, the state read and the
  tracker's writes on the no-arrival path). The verdict is an
  ADOPTION fact: its layer and button are never refreshed, so a
  reader past the create fold refreshes both on the recheck path
  first or does not ask it. The fullscreen arm's button read is
  ruled adoption-scoped: a stale `false` keeps a close's verdict
  (#2935, accessibility-removals.md).
- **A window that lands on another screen takes THAT screen's
  space, through the one shared predicate** (#1010):
  `StateCoordinator.screenHome(of:leaving:landingOn:)`. Two
  call sites ask it about the same defect, and **each must gate
  itself so that exactly one answers a given move**: the create
  fold answers only for a departure it WATCHED (never a
  `.restored` filing), and `moveToDesktop` only for a Desktop
  its screen is ALREADY showing (`target.isCurrent`), which is
  the case that produces no departure at all. Answering a hidden
  target in the verb as well is not redundant but WRONG — the
  destination would be the space that screen shows now, while
  the reveal can activate a different one, and the reap would
  then remember the window on the arrival's own display and
  stand the fold's rule down. A third site that needs "which
  space does that screen show for a window landing on it" joins
  the predicate rather than re-deriving it; the stand-downs —
  float, sticky, same display, nothing shown — live on it,
  once. A hand DROP is not that question: it is a verb resolved
  from the cursor, not an arrival resolved from the frame, so
  `relocateDroppedFloat` (#1686) answers it beside the predicate
  and never through it. The product ruling is
  `docs/design-decisions.md`'s.
  **The screen wins only over a window that moved (#4451)**: a
  screen change moves the window's Space away from it, or macOS moves
  the window off a gone screen. `KiwiCore.noteScreens` notes the
  change for each departed window through
  `StateCoordinator.noteScreenChange`, ahead of the report's fold,
  and `noteReturningDeparture` for one leaving before the return
  settles. Read where a window stands in `settleScreenChanges` alone,
  never at the report: macOS still moves windows after it, and a
  parked one may lie where the returned screen now is. It runs from
  `settleMonitorChange` ahead of the profile choice, never from
  `settlingReturns`, and a change no settle closed stays open and
  decides by the screens it named. The create fold judges the note,
  so no
  renumber or profile load in between needs to know of it. A new
  ender or re-key of a departed record handles
  `screenChangePlacements` too; a re-file or a renumber of its Space
  keeps it (`ScreenChangeArrivalTests`, `ReplugAwayWindowTests`).
- **Resolve the arriving frame's screen ABOVE the pure core,
  and let the fold decide from it** (#1010). `KiwiCore.handle`
  writes `StateCoordinator.arrivalDisplay` inside the
  `.windowCreated` arm and BEFORE `state.apply`, which consumes
  it; the decision itself stays in the fold, on pure state. A
  frame is AX coordinates (y grows DOWN) while `Display.frame`
  is AppKit's (y grows UP), so comparing them inside this
  actor-free core is silently wrong on exactly the topology
  that needs the rule — a second screen at a negative y.
  `TilingEngine.screen(containing:)` resolves the pair
  correctly, over `GeometryUtils.axVisibleFrame(of:)`, which
  owns the flip. **Hand it the frame through the one
  `KiwiCore.arrivalFrame(of:)` (#3052)**: a departed window's
  answer is the WindowServer's, since its app's AX frame can still
  read the screen it left when the arrival lands (measured on a
  follow, 2026-11-07, macOS 27.2, separate Spaces on), and the net
  would stand down (`DesktopFollowAcrossScreensTests`). Its gate
  mirrors the fold's `arrivalScreenHome`: widen them together.
  A frame names an area only through `areaPlacement(holding:)`,
  and a parked frame names none there, while the screen read keeps
  the park, whose corner is its own screen's (#3517 ruling 6); a
  caller with no area for a park falls back to the window's own
  area on that screen before the lead's (#3839,
  `AreaDesktopReturnHomeTests`).
  Re-home through `workspaces.add` — the fold's
  own, or `addFocusedToSpace` at the command altitude — never
  `moveWindow(_:to:follow:)`: it fires a focus hand-off, the
  move latch and the #446 wallpaper focus yield, and both
  callers have already chosen their own focus policy.
  A command-altitude re-home also owes what `moveWindow` owes:
  the destination's focus stamp (#22 — `workspaces.add` nils
  `lastFocused` and hands the origin's `focused` to a
  successor) and a retile of its own, since the branch it rides
  may stand down without one. `ArrivalScreenHomeTests` and
  `ScreenHomePredicateTests` pin the rule and each stand-down;
  the verb's re-home reaches no unit test, and
  `ArrivalDisplayWiringTests` and `DesktopMoveRehomeWiringTests`
  pin the two production wirings.
- **An app rule files a window at most once, and never after the
  user acted on it (#3341).** The create fold reads the rule through
  the one `StateCoordinator.appRuleSpace(of:)` — a titled rule over
  the bare one. A window whose title matched no titled rule there is
  recorded in `titledRulePending`, and only where the fold's rule
  gate was open, no follow was owed, neither a Pocket key's claim
  nor a quiet open held the window, and the arrival's provenance
  read `.created`, `.awaitingCreate` or `.closeReturn` (the stamp
  `handle` mirrors in, `watchedOpen`), so a boot
  sweep, a re-track or a heal records nothing. A match found while
  the arrival's create is still due waits for `settleArrival`,
  whose arm runs after the pocket claim's, pays it on a created
  settle and ends the record past the bound; a departing settle
  leaves the record to the departure's own fold. A host whose
  create route is not live records only a close return, every
  other arrival reading `.unreported`
  (`TitledRuleLateMatchTests` ▸ `closeReturnRecords`). Its first
  matching title
  report files it through `payLateTitledRule`, which reads the press
  and the `CrossSessionMatch.titleSettle` bound against the arrival
  stamp mirrored in like `arrivalDisplay`, and stands down for the
  focused window, which a move without a follow would strand. A
  late filing goes through `fileMembership(restoring: true)`, never
  `moveWindow`, and sets no `placedByAppRule`, so it owes no follow
  and stamps no user filing (review's). A user filing
  (`stampUserFiling`), a destroy, the app's exit and the #634 reset
  end the record, a rekey moves it (`WindowRekeyParityTests`) save
  for an arrival whose create is still due, which it ends, and a
  new door that
  files a window for a rule ends it the same way
  (`TitledRuleLateMatchTests`, `TitledSpaceRulesTests`).
- **A new writer of focus recency alone stamps a window its app has
  focused (#3971).** A launched app reports its first window before
  KiwiDesk observes it, so `stampArrivalFocus` asks the app which
  window that is and `followLaunch` stamps the one it went to.
  Neither stamps a background or returning arrival, nor the boot
  scan's or a switch's first fold, and a stamp whose window is read
  later takes the place it reserved, never a newer one
  (`ArrivalFocusStampTests`; `LaunchFollowTests` ▸ `launchFollows`).
