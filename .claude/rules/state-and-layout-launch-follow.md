---
paths:
  - "Sources/KiwiDeskCore/App/LaunchFollowIntent*.swift"
  - "Sources/KiwiDeskCore/App/BackgroundHolds.swift"
  - "Sources/KiwiDeskCore/App/ArrivalProvenance.swift"
  - "Sources/KiwiDeskCore/App/WindowCreateLedger.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchFollow.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LaunchRiders.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalProvenance.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+QuietDesktop.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BackgroundHold.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionAutoOpen.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpNewWindow.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+JumpOpenApp.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LateTitledRule.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Launch*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+OpenInBackground.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusAppWindow.swift"
  - "Sources/KiwiDeskCore/State/ArrivalFocus.swift"
  - "Sources/KiwiDeskCore/State/AppliedEffects.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+WindowActions.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServer.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Events.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ArrivalStage.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+FocusEvents.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+BootBudget*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ProcessIdentity*.swift"
  - "Sources/KiwiDeskCore/Events/ProcessIdentity+Table*.swift"
---

# Following an opened app, and its window ring

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **Opening an app follows its window into its app rule's Space,
  and only an OPEN owes it (#1599).** The debt is
  `LaunchFollowIntent`, keyed by the app's bundle id because the
  window does not exist when it is owed, and owed through the
  one `oweLaunchFollow` door: by Open or Focus, by `new_window`
  (#1518, which retires its own debt when the app answers that
  it opened nothing) and KiwiHub's ⌘↩ (#3704), both pressing
  through the one `pressNewWindowRow` (`JumpNewWindowTests`), by
  the window switcher's un-minimize (#1875, an open by the same
  rule), and by `noteAppActivation` for an
  activation within `pressGrace` of a click or key-down, of a
  process started within `launchGrace` or showing no window (a
  reopen, an un-minimize — owner ruling 2026-09-23), or of a
  process that started at most `pressGrace` AFTER the last press
  and activates within `coldStartGrace` of its start — a slow
  cold start (#2201) — outside a Desktop switch. That press-keyed
  arm reads the press timing through `pressBefore` alone, and a
  press older than `watchedFor` (KiwiDesk's own start) never
  counts, or the login password launches every restored app
  (`LaunchFollowColdStartTests`) — never on "the app is
  active" or "a press just happened" alone, which the boot scan,
  a switch's arriving app and any app that activates while the
  user types satisfy (the measurements are
  `docs/design-decisions.md` ▸ *Opening an app follows its
  window into its rule's Space*). The fold's only input is
  `AppliedEffects.placedByAppRule`, set where the RULE chose a
  Space other than the active one; the arrival arm CLAIMS and
  pays with `followSwitch` IN PLACE of its own event retile — a
  whole switch, settle included, since no native switch rides
  along, and never after that retile, which parks the new window
  for the switch to bring back (`LaunchFollowSeamTests` ▸
  `paidInPlaceOfTheArrivalRetile`). A window that lands BEFORE
  its app's activation is noted as the ledger's one placement and
  paid by that activation, only where it arrived after the press
  (`LaunchFollowReopenTests`); a press that opened nothing
  retires its debt (`LaunchFollowRetireTests`). Open or Focus owes only where
  nothing of the app is up; one already showing is merely
  focused. A new route that should follow an open owes through
  that door, and a new moment that is "not an open" retires
  through `forget(` beside those there — `LaunchFollowSeamTests`
  counts them, since both seams default inert and a lost wiring
  turns the feature off with `LaunchFollowTests` green. Its bound
  is derived from `FollowFocusIntent.drainWindow` plus one
  adoption-heal period and must stay above the measured heal
  latency (`LaunchFollowIntentTests` ▸ `boundCoversTheHeal`).
  **A NEW window follows owed nothing (#2478)**, decided at the
  claim by the one `spawnVerdict` and never by teaching the
  #1161/#465 distrusts to stand down. What makes it new is
  WindowServer's create, not `.windowCreated`, which a boot
  sweep, an unlock's heal, a re-track and a Desktop reveal also
  emit. Feed `WindowCreateLedger` from `windowServerChanged` alone
  (`LaunchFollowSeamTests` ▸ `ledgerHasOneFeeder`); it reads
  closed until that route reports itself active
  (`LaunchFollowSpawnTests` ▸ `deadRouteStays`), so a new
  adoption pass owes no guard of its own here, and a host
  without the route follows only an open. The process-age and
  press clause is the one `LaunchFollowIntent.spawnFollows`, the
  age read through its `processAge` seam over
  `ProcessIdentity.startAge`, never LaunchServices on the arrival
  path; a create trailing its arrival pays through the one
  `spawn` slot within `lateCreateBound`, as a whole
  `followSwitch`. Which filings may follow stays the fold's
  `placedByAppRule` alone, so a door that must not follow keeps it
  unset rather than adding a check at the claim
  (`LaunchFollowSpawnTests`, `LaunchFollowSeamTests`).
  **A launch's popups ride the owed follow (#3189).** The fold
  names the rule it skipped for a popup
  (`AppliedEffects.popupSkippedRule`) and files it where the user
  is, as before; the claim's door notes it on the debt only
  while that app's debt stands, and
  `payLaunchFollow` files each rider still in the Space it opened
  in through `fileMembership`, ahead of the switch
  (`LaunchFollowSeamTests` ▸ `ridersFiledAheadOfTheSwitch`). Keep
  the riders inside the debt's one value, handed out by its claim
  alone, so nothing that ends the debt can leave them, and the
  unowed arm carries none (`LaunchFollowRiderTests`,
  `LaunchRidersLedgerTests` ▸ `endersRetire`).
  **A lens's quiet open (#3122) is owed through the same door**,
  `oweLaunchFollow(quietly:)`, onto the ledger's `quietOpen` slot:
  one focus move, claimed ahead of the follow at the first member
  arrival and paid by a bare focus, never a switch, within
  `quietBound`. Its apps' activations owe no follow while the mark
  stands, `record` and `forget(keeping:)` retire it with the debt,
  and a new owe or retire of it joins `LaunchFollowSeamTests`'
  register (`KiwiVisionAutoOpenFocusTests` holds each cancel).
  **`open_in_background`'s hold (#3141) is the ledger's
  `holds` slot**, per app and stamped per app, never the lens's
  `quietOpen`: owed at the verb beside the quiet mark, lifted by
  `record`, never retired by an activation. It is claimed ONCE per
  app at whichever door comes first, the app's activation
  (`noteAppActivation`, since its first window is adopted late) or
  the focus report of its tracked window, which sits ahead of the
  #1161 re-assert. The activation's own report, asked after the
  door ran, is handed back with it inside `echoGrace`, never by a
  second claim: the echo is marked by the activation door's
  hand-back alone and ended by that app's next activation
  (`holds.noteActivation`), unlike the hold, which no activation
  retires. The hand-back is `focusWindow`, the command
  path (#1281), and drops the app's windows from the #1161 ledger
  so a second take is honored. **A Space the open named (#3152)
  is the quiet mark's own** (`noteQuietApps(_:at:place:)`, read as
  `.quiet(into:)`): it takes the app rule's place in the fold,
  below `held` and through the rule's gate, is re-checked against
  a living Space there, and never follows. A new quiet-mark writer
  files a Space or a Desktop only through that `place`, and a new "the user took
  the app" moment lifts it with `liftQuietSpace`, beside the two
  doors' click reads and `record`, whatever the hold's state
  (`OpenInBackgroundSpaceTests`). The arrival's #1322 read is the
  one arrival read that may ask LaunchServices, for sibling-process
  apps only, and is no precedent for another. **A Desktop the open named (#3153) is the
  mark's own place too**, one `QuietPlace`, so the fold never files
  a window the arrival also moves. The arrival sends only an arrival
  the provenance door reads as new, never a reveal or re-track, and
  only through `moveQuietArrival`'s call of `moveToDesktop`'s own
  body, never a copy, in place of the arrival retile, which still
  runs when the send is refused. The verb asks every check that
  needs no window up front (`spaceLandingRefusal`, shared with
  `resolveSpaceTarget` and held by `DesktopMoveSpaceGateTests`; a
  Desktop already shown), so a refusal left for the arrival is the window's own
  (`OpenInBackgroundDesktopTests`, `LaunchFollowSeamTests` ▸
  `wiringsArePinned`). A create trailing its arrival waits through
  the door's hold: `settleArrival` hands it to `settleQuietArrival`, which sends it
  through the same `sendQuietArrival` once it lands, standing down
  on `departing`, and logs an expired one where it stays. Accepted residue: on a host with no
  create route, a re-track of a window moved back by hand is sent
  again. A new door claims through
  `holds.claim(` and joins `LaunchFollowSeamTests`' register
  (`OpenInBackgroundHoldTests`, `OpenInBackgroundSeamTests`).
  **Every reader of "was this arrival created" goes through ONE
  door with ONE late-create resolution (#2630)** — the follow,
  the `window_created` reason, and any pocket claim (#2629, #2612)
  take the provenance `handle` reads once ahead of the fold
  (`KiwiCore.arrivalProvenance` over `ArrivalProvenanceDoor`, the
  one reader of `WindowCreateLedger`), and a consumer
  that must wait for a create waits through the door's hold,
  settled once in `settleArrival` by the create (off the
  WindowServer drain), by `lateCreateBound`, or by its window's
  destroy, re-key or app exit — never by a consumer's own timer
  or ledger read. A boot step's adoption answers existing on every
  host (`EventLoop.adoptsAsBootStep`). Never hold an id
  WindowServer already created, since a re-show gets no second
  create (#2867): a close return reads new on every host, and
  every provenance consumer takes it as new save the spawn follow,
  which stays (`LaunchFollowSpawnTests`), the door taking
  the fold's `closedDepartures` mark — a pocket window's close
  included — as an input and never keeping a set of its own; any
  other id whose ledger create is at least the bound old reads
  existing (`ArrivalKnownWindowTests`). Only what a consumer owes
  waits; placement, focus and the retile never do. A new consumer
  adds its arm to `settleArrival` — an arm that changes state
  ahead of the owed event, so the event reports where the window
  landed, and the follow last — and stands down on `departing`. A
  consumer inside the fold takes the value `handle` read, never a
  read of its own (`ArrivalProvenanceSeamTests`,
  `LifecycleArrivalReasonTests`).
- **An app's windows are walked through ONE ring (#637, #3131).**
  Open or Focus's repeat press and `focus_app_window` step it through
  the one `cycleAppWindow`, which builds it with `cycleRing`; a verb
  that walks an app's windows — a follow variant, a bar chip's cycle
  — takes that step or that ring, never a ring of its own, which
  would drop the away reach, the frontmost check, the sticky arm or
  the overlay exclusion the day one copy changed. A new reader of
  either joins `AppWindowCycleSeamTests` ▸ `sitesArePinned` with its
  reason; the step's outcome names each refusal
  (`AppCycleStep`), so a new caller answers each case.
