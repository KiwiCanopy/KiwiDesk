---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+IgnoredPanel.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AccessibilityReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MenuBarRevealReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DelayedCloseReturn.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusDistrust.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PlacementBounce.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ClickProvenance.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OwnFront.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HoverFocus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturnRestack.swift"
  - "Sources/KiwiDeskCore/App/PressedActivation.swift"
  - "Sources/KiwiDeskCore/App/KeyStampGate.swift"
  - "Sources/KiwiDeskCore/App/EmptiedSpace.swift"
  - "Sources/KiwiDeskCore/Tiling/PlacementLedger.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier+Ledgers.swift"
  - "Sources/KiwiDeskCore/Tiling/InputQuiescence.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Echo.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Issue.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRaise.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusWindowCommand.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ZOrderFloats.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+EmptySwitchHandOff.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RaiseHandBack*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RekeyEvent.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RestoreHold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Teardown.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LetGoWindow.swift"
---

# Focus reports: distrust and echo ledgers

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **The ignored-panel distrust mutates through its ONE state
  machine** (#21/#244/#951): `armIgnoredPanel` and
  `shouldConsumeIgnoredPanelReport` in
  `KiwiCore+IgnoredPanel.swift` are the only writers of
  `KiwiCore.ignoredPanel`, and `handleWindowFocused` the one
  consulting site — the #292 command guard is a read-only
  consumer. An inline `.insert` / `.removeAll` beside a focus
  call site is exactly the shape #951's disarm race grew from,
  and nothing scans for a new one, so each new focus-path
  author owes the routing deliberately. The #958
  accessibility-steal return is that machine's SIBLING, not a
  second writer: `KiwiCore+AccessibilityReturn.swift` owns its
  own debt the same one-machine way
  (`AccessibilityReturnTests`), and a new consumer of either
  latch routes through the owning file rather than reading the
  stored state beside a call site. The #1532 menu-bar reveal
  return is the third of the family and takes the same one-home
  shape: `KiwiCore+MenuBarRevealReturn.swift` owns the arm and
  its debt, decides at the report and again at the payment — the
  arm's docstring is the roster of what it reads at the report,
  `payMenuBarRevealIfDue`'s of what it reads at the payment, and
  a new stand-down joins the roster of the moment it reads at
  rather than a call site — OWES the return while the bar shows
  or KiwiDesk's quick menu is open — and at the OPEN for the one
  report the arm declined only for the menu being shut, since
  the quick menu's activation reports ahead of `menuWillOpen`
  and its press reaches no local monitor (#2224, measured
  2026-10-13 on macOS 27.0.1): `statusMenuDidOpen` looks back
  within `menuBarRevealOpenGrace` on `oweDeclinedReveal`'s
  roster, the open's — the candidate ended by a report for
  another window at the arm, by a commanded focus or a click on
  the revealed window since, and the owe cancelling the Space
  follow the honored report scheduled — never a second arm
  beside it — and never raises
  before the
  bar hides, since a return raised at once was taken back every
  ~1.3 s (#2224), then pays it once with the
  STAMPED raise, `raiseWindow`, so the report that follows is our
  own echo (#1281) and the scrolling placement distrust does not
  bounce it (#1414's class): never a bare `AXHelper.raise(`, and
  never the focus command, whose displacement note would arm
  that bounce against every later report. The
  live strip read stays behind `mouse.pointerInMenuBarStrip`,
  and both `makeTestCore` twins pin it false, since a live default
  reading the developer's pointer would return foreign reports
  in every focus suite. The #2002 delayed-close debt is the
  fourth member and takes that shape:
  `KiwiCore+DelayedCloseReturn.swift` is its one writer, noted
  at its one consulting site in `handleWindowFocused`, marked
  by the focus follow's landing and consumed by the
  close-return tail (`DelayedCloseSeamTests`). A
  further member takes the same one-home shape with its own
  consulting site there, and a new live host read on any arm
  takes a `MouseTracker` seam pinned in both twins
  (`MenuBarRevealReturnTests` the arm's verdicts,
  `MenuBarRevealPaymentTests` the payment's,
  `MenuBarRevealSeamTests` the stamped raise and the arm's place
  between #1161 and #958 and the quick menu's GUI wiring,
  `MouseButtonSeamGuardTests` the read's
  home and the pins).
  `IgnoredPanelGraceTests` pins the machine's transitions (the
  dismissal grace, the click-provenance escape, expiry, the
  re-arm reset); the trade the grace accepts is argued in
  `docs/design-decisions.md`.
- **An echo ledger is age-bounded and NEVER consumed by its
  echo** — `zOrderRaiseEchoes` (#689) and `selfRaiseStamps`
  (#887) alike. A lazy app reports a raised window's focus
  twice, ~150 ms apart, and the duplicate lands after the
  user's next step; a stamp the first echo consumed left it
  honored as deliberate focus — ring, pan and pointer snapping
  back (#887 device trace, 2026-08-31, on the very ledger the
  #689 fix left consuming). With nothing consumed, a reader
  telling "our raise" from "theirs" asks the ORDER of the
  stamps, never their presence: the #465 sibling distrust fires
  for a sibling raised AFTER the reported window
  (`siblingRaiseOutranks`), and a self-raise vetoes the z-order
  revert only when NEWER than the z-order stamp
  (`selfRaiseVetoesRevert`) — a presence test threads the
  restore's own echo past both nets. A presence read needs
  its own ruling here; the one so far is an own window the GUI
  fronted, which escapes the revert (`ownFronts`), since the
  front is an intent and the close-return restack stamps the
  window AFTER it — minted through `forceFront`'s hook into
  `noteOwnFront(number:)` alone and retired once focus is
  honored on a tracked window of another app (#1861, `OwnFrontEchoTests`,
  `OwnFrontWiringTests` ▸ `doorHasOneCaller`). A ledger is cleared where
  its id dies (`forgetGoneWindow`) and rekeyed on a tab switch —
  the doors `WindowStoreDoorParityTests` drives
  ([state-and-layout-snapshots.md](state-and-layout-snapshots.md)) —
  and a CONSUMER of the self ledger reads a stamp's liveness
  through `selfRaiseStamp(_:now:)` rather than comparing the stamp
  itself; every raise MINTS its stamp through the one
  `stampSelfRaise(_:now:)` — `PlacementBounceSeamTests` ▸ the
  write-site census holds the minter, the gone clear and the
  rekey as the only writers — while the click readers
  (`recentClickReached`, `recentClickInside`, `recentLeftPress`)
  borrow the constant as a click window, which is not a stamp
  read;
  nothing scans for a new reading, so a new reader owes the
  routing deliberately. `SelfRaiseDuplicateEchoTests`,
  `RaiseEchoClickTests` and `ActivationReReportTests` hold the
  three arms. One ledger of this shape answers by GEOMETRY
  instead of order, there being no second stamp to rank against:
  `TilingEngine.placements` (#1161), stamped at `applyFrame` and
  `setFrame` — the two leaves the retile, the stash and the
  App-level placers share, so a NEW placement path routes through
  one of them rather than writing a frame beside them (the quit
  teardown's direct `WindowControl.setFrame` is one ruled exception:
  the app is exiting, no focus report follows; a Desktop move's
  `FrameApplier.writeAway` is the other: the window is on no Desktop
  anyone sees, so nothing reports it, and its arrival's retile places
  it through those leaves, #3048) — with
  the window a focus command moved focus OFF noted in the same
  ledger by the one `focusWindow` path (`noteDisplaced`, kept
  across the pan's later placement), and read by
  `KiwiCore.placementBounce`, which `handleWindowFocused`
  consults ABOVE the focus-follow and BELOW the z-order revert.
  It fires for a clickless report, after focus moved on: in the
  ACTIVE scrolling Space on the live entry ALONE — a pan that
  moved the window, on screen or off, or a focus command that
  stepped off it — because every narrower discriminator honored
  a bounce on the device (the argument is the design-decisions
  entry; a narrower arm owes a device sitting that shows the
  case it exempts is not one the app answers) — and anywhere else
  only where the placement lay past the edge AND the window
  refused it by origin, a clickless focus being how a user
  reaches a parked window. It re-asserts the intended window with
  a direct raise, since no sequence's closing re-assert will, and
  RENEWS the placement through the ledger's one `renew` door —
  never a stamp — whose chain ends at a ceiling measured from the
  placement itself, so a user's own retries cannot extend their
  lockout past twice the window (`PlacementLedgerTests`). The
  ledger's liveness also decides when a stamp-only keyboard tap
  runs (#3914): every write that makes an entry live goes through
  `stamp` or `noteDisplaced`, whose `onStamp` hook opens the gate
  and never reads or writes the ledger, since it runs inside the
  ledger's mutation, and the gate closes on the ledger's own
  `liveFor()`, the raise hand-back's focus moment
  (`anchorFocusLiveFor`, #3859; `KeyStampGateTests`) and the emptied
  Space's record or early report (`emptiedSpaceGateFor`, #3932,
  `EmptiedSpaceTests` ▸ `gateStaysOpen`). These
  discriminators are FORGEABLE, unlike #465's ordering, and the
  trade is priced in `docs/accepted-limitations.md`. Its forget
  and rekey pair with the other ledgers' by hand, which review
  checks; `PlacementBounceTests` holds the two arms, the on-screen
  placement bounced, the renewal, the click escape and the bound,
  `PlacementDisplacementTests` the displacement and its wiring,
  `PlacementBounceSeamTests` the two leaves, the renew door, the
  one displacement recorder, the consult, the write-site census
  and the raise. A report from the app a left press brought
  forward — a Dock click reaches no window — is the user's, never
  a bounce (#3905): `PressedActivation` binds a press to the
  FIRST activation within `LaunchFollowIntent.pressGrace`, and a
  press a bar absorbed binds nothing (`PressedActivationBounceTests`,
  `PressedActivationBarTests`); the activation's pid names the app
  through `EventLoop.names(_:appOf:)`, never a bare compare. A key
  press binds the same way within `keyGrace`, read through its
  `lastKeyPress` seam over the keyboard tap's `KeyPressStamp`, and
  is honored only where it came after the window's placement
  (`placedAge`), so the key that panned the row never excuses a
  self-focus (#3914, `KeyPressActivationBounceTests`); a fired
  binding is its second writer, input-and-animation-keyboard.md's (#3919,
  `BindingPressBounceTests`). Feed
  it from `stampLeftClick`, `noteAppActivation` and that seam
  alone: a new
  press or activation door feeds that record rather than a second
  one, which is review's, since nothing counts its writers. The
  raise hand-back's `pressedForward` reads the same pick (#3859), and
  the switch and move settles read it through `pressedForward(after:)`
  (#3913), so a change to how it binds or spends a press, or to
  `pick`'s life, decides every reader of `pick`, and a new reader
  compares a press with its moment through `pressedForward(after:)`
  rather than a comparison of its own. That answers WHICH app a press
  brought forward; only where no activation may follow the press, or
  the pick may be spent, ask `userPressed` whether there was one at
  all (#3932, `EmptiedSpaceTests` ▸ `longHeldPressIsHonored`). A
  report the focus command already INTENDED is never bounced —
  `intended != id` is the consult's first clause
  — and `focusOwnWindow(number:)`, beside the arm, is the door a
  GUI raise of an own window takes so its report arrives that way
  (#1281, `PlacementIntentTests`) — a raise CORE starts (hover
  focus, #1869) commands the focus itself and asks the GUI only
  for the front, once that focus moved, which is gui-windows.md's ▸ "A raise
  Core starts" (`HoverFocusOwnWindowTests`): the command for a tracked
  window; a CLOSED one — re-shown under the number it kept —
  arrives as a return from a close, which the fold grants the
  focus a new window gets, so the report is intended before it
  lands (#1414, [state-and-layout-away.md](state-and-layout-away.md) ▸ a window
  returning from a close; #1380's own-window
  debt retired with that rule). A further ledger joins this
  bullet rather than earning its own consume.
