---
paths:
  - "Sources/KiwiDeskCore/Keys/**"
  - "Sources/KiwiDeskCore/Events/**"
  - "Sources/KiwiDeskCore/Animation/**"
  - "Sources/KiwiDeskCore/OS/HyperKeyRemap*.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier+Hold.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeFloating.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatMove.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceTransition.swift"
  # The mouse gestures live in Tiling/; a grab feeds the drag
  # pipeline these rules govern (#4007).
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+ModifierGrab*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+LateFlick*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCrossingCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/MouseResize*.swift"
  - "Sources/KiwiDeskCore/Tiling/ModifierGrabGeometry*.swift"
---

# Input & animation

Canonical for this subsystem (AGENTS.md §5 indexes it). When
editing here:

- Hotkeys use the **Carbon API** (`RegisterEventHotKey`); the one
  keyboard tap is `KeyboardTap` below (`docs/design-decisions.md` ▸
  *Left and right modifiers are told apart by one keyboard tap*).
  Mouse presses are read through `NSEvent` monitors, save the
  keyboard tap's listen-only mouse-down, which ends a modifier
  tap's count and so must be read on the tap's own thread, in
  order with the modifier changes, and the mouse-down that closes
  an open key sequence (#1871), which must be decided on that
  thread with the keys; both stay on the keyboard tap, never the
  pointer tap. A press that must be SWALLOWED goes through the
  pointer tap below.
- **A menu row drawing a Carbon-bound chord drops only that
  chord's own keyDown, asked of the one `KeyCombo.isCarbonTwin`**
  — Carbon's hotkey already acted, and every other keyboard
  firing, Return on an arrow-picked row, is the row's (#2869). The
  bar menus and the status item read it through an injected
  keyDown defaulting to `KeyCombo.menuKeyDown`, never a check of
  their own (`CarbonTwinSeamTests` ▸ `callersAreNamed`, whose
  map a new caller joins; `BarMenuChordTests`,
  `QuickMenuHubRowTests` ▸ `hubRowOpens` for the behaviour).
- **The running hotkey table is written only from saved files.**
  A new writer — a caller of `applyStructuredKeybindings`, of
  `KeybindingManager.replaceLayers`, or of `keys.bind` /
  `defineLayer` / `reset` — reads what is on disk, and joins
  `ShortcutsApplyOnSaveTests`' census with that source named.
  No Settings control registers a hotkey ahead of Save: a chord
  in effect but not saved outlives the window that shows it and
  dies at the restart (design-decisions ▸ "The recorder stages
  like every control"). The recorder's suspend (#213) is the one
  live touch, and it resumes the saved table.
- **Hover focus is armed by USER pointer motion alone (#1869),
  held by safeguards that all stay.** The `PointerRest` dwell
  starts on a global mouse-moved event, and KiwiDesk moves the
  pointer with a bare `CGWarpMouseCursorPosition`, which posts none
  — a change that synthesizes a mouse event (a moved event after
  the warp, to refresh apps' hover states, is the common one)
  arms the rest from our own move, and owes a stamp the rest
  refuses first (`HoverFocusWiringTests` ▸ `warpPostsNoMotion`).
  And a rest carries the focus its user move ARMED with — a re-arm
  for motion the monitor did not hear keeps it — and stands down
  when the focus has moved since, which is what keeps a warp
  landing inside a dwell from looping (`PointerRestTests` ▸
  `reArmKeepsTheArmedFocus`, `HoverFocusStandDownTests` ▸
  `movedFocusStands`). And after a focus the pointer did not make,
  the windows it is left over are held until a move leaves them,
  read from state frames on the move (`PointerRest.held`,
  `HoverFocusHoldTests`). And a mouse press spends an armed dwell,
  so no rest fires after a click the user aimed — one that
  minimized the window under it came straight back (#3344,
  `PointerRestTests` ▸ `pressSpendsTheDwell`,
  `HoverFocusWiringTests` ▸ `pressesAreHeard`). A new trigger for
  hover focus is a user event too, never a reading of where the
  pointer IS.
  While KiwiDesk is active, the local monitor hears the pointer
  leave Settings only because that window accepts mouse-moved
  events (#2381), and the flag breaks SwiftUI hover in a popover
  over it (#2501). So the flag is written by `SettingsWindow`'s
  derivation alone — off while a window hangs from it, which
  stands hover focus down out of Settings for that while, as
  KiwiHub does (#2378) — and never beside it
  (`SettingsWindowMouseMovesTests`).
- **Scroll gestures take the ONE active scroll-wheel tap,
  `ScrollGestureTap`, reached only through `MouseTracker.scroll`
  (#1656, #1519).** Its creation asks macOS for the
  Accessibility-class `PostEvent` service alone, never
  `ListenEvent` (tccd log, device build, 2026-09-28). Its
  obligations are the bullets immediately below:
  - **One tap, scroll-only.** A mask widened past `.scrollWheel`
    asks macOS for more than the gesture needs; the other taps are
    the keyboard tap and the pointer tap below (`ScrollTapSeamTests`
    for one tap per file and each one mask constant,
    `ScrollSampleTests` for the scroll constant's value).
  - **The tap installs on its own thread and decides there.**
    Every scroll on the Mac waits on the callback, and the main
    actor can block on a slow app's AX reply for seconds; the
    decision is the pure `ScrollGestureRouter`'s, and consumers
    hear it on the main queue (`ScrollTapSeamTests` for the
    thread, `ScrollGestureRouterTests` for the decision).
  - **A consumer's timing reads `ScrollGestureEvent.time`**, the
    tap's clock the router stamps, never a main-actor clock,
    which a busy switch compresses into a burst (#1519;
    `ScrollGestureRouterTests` ▸ `stampsTheClock`).
  - **A step on a row layout, and a swipe on any layout, goes
    through `navigate`, never a layout helper beside it** (#1656,
    #3200): a helper's `nil` means
    "not mine, fall through", and read as a wall it strands a
    floating focus the arrow keys would carry to the float tier
    (`ScrollGestureDeadEndTests` ▸ `floatFocusFollowsTheKeys`).
    A swipe step's axis is the meter's alone
    (`ScrollStepMeter.firedHorizontal`): the axis each step's own
    travel leads, in mm with no point floor and in points from the
    latch's floor (#1873, #3482). A consumer reads it and never projects an
    event onto an axis of its own, nor takes a second reading of
    the travel (`ScrollPanSwipeTests` ▸ `lockReadsTheTravel`,
    `longSwipeTurns`; a projection returning is review's).
  - **Finger travel and point travel meet in `ScrollStepMeter`
    and nowhere else** (#1873 ▸ Ruling 2026-11-16). A consumer
    hands the meter the touch reading beside the event and does
    no unit arithmetic of its own. Finger mm sets only a long
    swipe's step budget, NET as the pad moved, so a move back
    subtracts (#3505): never take a step's axis from the reading,
    and turn a pad move the point deltas' way through the one
    `ScrollStepMeter.pointWay`, read off the event's `reversed`,
    never off a frame's point delta, since the point delta
    carries Natural scrolling's one flip and the pad's axes do not
    (`ScrollStepMeterNetTravelTests` ▸ `wayMatchesTheLatch` holds
    it to `GestureMotionLatch`'s convention). A long swipe's first
    step costs exactly a step length too, with no point floor
    (#3482, owner 2026-11-19). Fix a touch's unit once: mm while
    the reading's pad carries the two fingers
    (`TouchTravel.Reading.touching`), never switching to points
    however fast the points outrun the reading, and a reading lost
    after that steps nothing; points at the latch's floor for a
    touch with no reading, with Long swipes off, or whose reading's
    pad carries no two fingers (a Magic Mouse beside a pad),
    counting at
    `ScrollStepMeter.pointsPerMM` (`ScrollStepMeterFingerTests`;
    a second meeting place is review's). The argument is
    `docs/design-decisions.md` ▸ *Amended (#1873, owner
    2026-11-16)*, its #3482 amendment and the #3505 amendments
    after it.
  - **On the two-finger path a split's axis family runs through
    the whole family's runner** — the pan or the Space step — for
    that gesture, chosen once the travel names its axis, never a
    runner of its own; an arm keeps the once-per-motion latch, and
    the scroll front's flip stays the only flip there (#1873;
    `docs/design-decisions.md` ▸ *A swipe splits by axis*).
  - **What a direction runs once Natural scrolling has had its say
    is the one Core resolver's**, which the runner's flip, the
    ⌃⌥K panel and the tour read; `GestureAction.step(toward:)`
    stays the stored-shape resolver beneath it and
    `GestureAction.split(normalizing:)` the one fold, so a reader
    never re-derives which axis holds a family or which way a
    family turns (#1873).
    The #292 preflight in `execute` is skipped on purpose — the
    gesture acts on the Space under the pointer — which the
    pan's docstring states.
  - **A plain scroll is never consumed**: `ScrollGestureSettings`
    drops an empty chord, the router never owns one whatever it
    is handed, and a chord matches exactly
    (`ScrollGesturesTests`, `ScrollGestureRouterTests`).
  - **Key routes by CHORD, and set them through the one
    `configure` door** — the one handler is wired once with
    `setHandler` and dispatches by the route's action (#3199): a
    profile switch can move a family to another chord, and one
    resolved settings value lands every route; and no tap exists
    while no route has an action, the live factory pinned inert in
    both `makeTestCore` twins (`ScrollGesturesTests`,
    `ScrollTapSeamTests`).
  - **Resolve the gesture bindings in ONE home,
    `KiwiCore.applyGestures`** (#3199): the seeds, the base and the
    live profile's override through `GestureInputs.adopt`, then the
    pointer tap's grab, then the scroll tap and the touch reader
    through `applyScrollGestures`, which reads the resolved list,
    never a map of its own; a scroll setting alone calls that half.
    Nothing scans for a second resolve, so it is review's.
  - **Natural scrolling is applied ONCE, upstream**: the scroll
    front flips a reversed event in `ScrollGestures.receive`, and
    the touch reader's resolve takes the trackpad's verdict, which
    flips a family's swipe there; a consumer reads the event's
    direction and never `isNatural` or the host's setting itself.
    A direction table's arm is the fingers' way, never flipped: it
    reads `ScrollGestureEvent.hand`, and the touch flip skips a
    table (#3199; `ScrollGesturesTests` ▸ `reversedKeepsTheHand`,
    `TouchGesturesTests` ▸ `naturalOffFlipsFamiliesOnly`).
    `"system"` follows macOS's `com.apple.swipescrolldirection`
    through `HostNaturalScrolling`, read at the first start and on
    its distributed change notice alone, its reads pinned in both
    `makeTestCore` twins (`NaturalScrollingSystemTests`,
    `MouseButtonSeamGuardTests`).
  - **Resolve the settings in ONE home,
    `KiwiCore.applyScrollGestures`, the one caller of the front's
    door `ScrollGestures.adoptResolution`** (#1656): the global base with
    the live profile's override on top, run through
    `ScrollGestureBase.sanitized`, since a hand-edited file
    reaches what a verb refuses; a binding's refusals are
    `GestureSeeds.resolved`'s. A path that changes either input reaches
    the tap by calling it; the one deferred writer is the config
    load's `resetInputs`, whose load configures at its tail. The
    inputs stay `private(set)`, and a `ScrollGestureSettings` is
    built only through `tapSettings`, read by the door alone, or
    a path hands the tap a value that skipped the override
    (`ScrollGestureConfigureSeamTests`).
- **The keyboard takes ONE tap, `KeyboardTap`, owned by
  `KeybindingManager` (#2601, #1872), and every system-wide reader
  of key events joins it as a CONSUMER** — a case of
  `KeyboardTapConsumer`, never an event tap of its own (in-process
  `NSEvent` monitors stay outside it). Each case owns one mask
  constant; the tap is created with the union of the live
  consumers' masks, active only while a live consumer swallows and
  listen-only otherwise, and rebuilt when the set of live
  consumers changes. `.pressStamp` is always live
  (`KeyboardTapConsumer.alwaysLive`), so the tap runs with no row
  (#3914, owner 2026-12-14): it stamps only the time of a fresh
  ⌘/⌃/⌥ key-down or a Return or Enter, into the manager's one
  `KeyPressStamp`, on the tap's thread with no allocation, storing
  no key code or flags; boot reads that same stamp
  (`KeyPressStampWiringTests`, `KeyPressStampTapTests`). Its second
  writer is a fired binding (#3919): `firePress` notes the press
  on the manager's `pressClock` BEFORE the binding runs, every new
  binding fire path goes through `firePress`, and `execute` (Lua
  timers, IPC) never stamps (`BindingPressStampTests`). A
  stamp-only tap must be on only while the placement ledger holds
  a live entry, the raise hand-back's focus moment is live
  (`anchorFocusLiveFor`, #3859), or a close emptied the Space or a
  report for a hidden window may run ahead of one
  (`emptiedSpaceGateFor`, #3932, `EmptiedSpaceTests` ▸
  `gateStaysOpen`, `EmptiedSpaceTests` ▸ `earlyReportOpensTheGate`),
  opened at the stamp before the frame write, at the moment, at the
  close or at that report, and
  every re-enable and rebuild honours that gate
  (`KeyStampGateTests`); the measured cost of an always-on tap is
  the #2601 amendment's in `docs/design-decisions.md`. A rowless
  refusal holds only until a row wants the tap. A new always-live
  consumer owes the same ruling. The cases are
  declared in precedence order and the callback asks each live
  one in turn: a swallowing consumer decides the event, and a
  listen-only one hears every event in its mask, swallowed or not
  (`ScrollTapSeamTests` ▸ `oneTapPerFile`, `consumerMasks`;
  `KeyboardTapRoutingTests`). Obligations:
  - **No row, no consumer, save `.pressStamp`.** Every consumer's
    rows reach the tap through the one `KeyboardTapRows` value
    and its `setRows` door; the row consumers are read off its
    non-empty fields, the manager's arming adding `.pressStamp`
    beside them, so a new consumer adds a field there. Which row goes
    to which consumer is `KeyboardTapArming`'s, read by the
    manager's arming and by the conflict readers through the one
    `KeybindingConflicts.tapArming` (`sideReach`, `pressPath`); the
    reach asks each consumer's `rows(for:)` in
    `KeyboardTapConsumer`'s order, as the tap does, and the
    manager builds `.modifierTaps` from the same accessor; a
    new path that routes rows to a consumer goes through it, never
    a row list of its own, save the overview's ⌃↩ (`followRows`,
    #3761), KiwiHub's back key (`backRows`) and an open recorder
    (`recordRows`, #3136), which the conflict readers therefore do
    not see; no
    scan holds that, so it is
    review's (#3278; `KeyboardTapArmingTests` ▸ `sortsRows`,
    `ModifierSideRoutingTests` ▸ `onWithoutSidesStampsOnly`,
    `KeyboardTapRoutingTests` ▸ `noTapRowNoConsumer`,
    `rowsNameConsumers`).
  - **`.sequences` decides an open key sequence on the tap's
    thread (#1871)**, from a leader the tap itself sees — a
    key-down leader through `KeySequenceRouter.press`, a tap
    leader through `.modifierTaps` under `KeyboardTap.leaderID` —
    never from a main-actor hop, or the first keys after a leader
    reach the front app. It is declared first, so an open sequence
    outranks a sided chord, swallows every key-down while one is
    open save a macOS shortcut it passes (#3173, below), which
    `.modifierTaps` still hears, and hands each mouse-down, the
    one click door, to `KeySequenceRouter.mouseDown`, the one judge
    of whether a click closes. A click inside a passed screenshot's
    capture passes and keeps the sequence open; a new
    `SystemShortcut` answers whether it captures through its
    `sequenceTier`. While a capture is open its keys
    (`KeySequenceRouter.captureKeys`) pass to the screenshot ahead of
    every other key and keep it; it ends at a close, at any other
    key-down and at `KeySequenceRouter.captureLimit` (#3412,
    `KeySequenceCaptureTests`, `KeySequenceTapThreadTests` ▸
    `screenshotClickKeeps`). A leader never reaches Carbon:
    activation skips a press row on its chord, and a refused tap
    lists the leader in `activationFailures`
    (`KeySequenceInstallTests` ▸ `leaderWinsItsChord`,
    `KeySequenceTapTests` ▸ `refusedTapFails`). Each decision
    carries the epoch it was made in, and the manager drops an
    older one: new rows start an epoch, since a reload reuses its
    refs, and drop what waited; a main close starts one too,
    through `requestSequenceClose(generation:)`, asked whenever the
    layer holds a sequence, since a leader may be on its way, and
    taken at the tap's next event (`KeySequenceTapTests`,
    `KeySequenceTapThreadTests`). An end key is never disabled on a
    failure: the hint panel reads the stored tree, which would
    still list it.
  - **While a sequence is open, a recorded step key outranks a
    scroll key, and a scroll key outranks macOS's pass-through
    (#3175, #3173).** The router's order is a capture's keys
    (#3412), esc / ⌫, the leader, a
    step key, a scroll key (the plain arrows and page keys, then
    `kiwihub.set_key`'s second chords, matched whole), the macOS
    tiers, the beep. A new kind of key while open takes its place
    in that order in `KeySequenceRouter.press`, and the scroll
    keys reach the router in their own `KeyboardTapRows` field and,
    on a change, through `KeyboardTapHandle.setSequenceScrollKeys`
    alone, never a re-arm, which would close an open sequence
    (`KeySequenceScrollTests` ▸ `stepKeyBeatsArrow`,
    `KeySequenceTapTests` ▸ `scrollKeysKeepItOpen`).
  - **`.sides` answers only the chords a sided row or a sided
    chord leader names**, the either-side row on such a chord
    included, and only while
    `modifierSides` is on, save the `MacOSChords` below and the
    Desktop overview's ⌃↩, armed
    by `followRows` while `ModifierTapHold` reads the overview key
    and no layer row or leader binds ⌃↩ either-side, or sided while
    `modifierSides` is off, and fired to the panel, since macOS
    answers ⌃↩ first (#3761, `KiwiHubFollowChordTests`,
    `KiwiHubFollowWiringTests`); its id and the back key's
    sit in the leaders' range, declared beside `sequenceFireID`, so
    a side row fires through `fire`, never `fireOrOpen`; every other chord stays a Carbon
    hotkey (`ModifierSideRoutingTests` ▸ `onRoutes`,
    `KeyboardTapArmingTests` ▸ `sidedLeaderTaps`,
    `managerArmsTheSort`).
  - **A `MacOSChords` chord (⌘⇥, ⇧⌘⇥, ⌘Space) rides `.sides` for
    any row, and is taken only while a row, KiwiHub's back key or an
    armed recorder asks (#3136).** A chord joins that set only from
    a measurement with real presses, with the version dated in
    design-decisions, and ⌘Space rides it only while Spotlight
    answers the chord, re-read by `recheckSpotlight`.
    Hold them only while management runs, rows and leaders alike:
    the manager starts yielded, `KiwiCore.stop()` hands them back
    and `retryKeyboardTap` alone takes them, on a new tap. End the
    recorder's hold at `resume`, whether or not it let go, and
    record a chord only once ⌘ is released, or a held key's repeat
    reaches macOS. Keep each row's id over a re-arm, or a press
    already on its way to the main actor is dropped (`MacOSChordTests`, `MacOSChordHoldTests`,
    `RecorderMacOSChordTests`).
  - **A modifier tap is decided by the one pure
    `ModifierTapDetector`**, which the recorder calls too, so what
    records is what fires; its timings are its constants and no
    caller re-states them (`ModifierTapDetectorTests`). The
    detector's clock is the tap thread's uptime read in the
    callback, never `CGEvent.timestamp`, whose unit differs by
    architecture. A tap is never a Carbon hotkey: activation
    routes every tap row to the tap, `registerPhysical` refuses
    one, and a refused tap lists them in `activationFailures`,
    the only place a taps-only refusal is told
    (`KeyboardTapRoutingTests` ▸ `tapsNeverReachCarbon`,
    `registerRefusesTaps`). A `KeyCombo.parse` caller that does
    not bind through `KeybindingManager` refuses `isTap`, since a
    tap parses everywhere a chord does (`KeyComboTapTests` ▸
    `kiwiHubRefusesTaps`).
  - **A refused tap hands its side chords back to Carbon**
    either-side, save the overview's ⌃↩, which has no Carbon form
    and is left to macOS (#3761), and is asked again only when the
    switch moves or
    at `KiwiCore.start()`, the grant's door
    (`ModifierSideRoutingTests` ▸ `refusedTapFallsBack`).
  - **A suspended manager answers nothing, save the `MacOSChords`
    it hands an open recorder (#3136)** — `deactivate` hands
    the tap `KeyboardTapRows.empty`, or the tap swallows the sided
    press the recorder reads and fires a tap the recorder is
    recording
    (`ModifierSideRoutingTests` ▸ `offStopsTheTap`).
  - **While an own floating panel is key, no modifier tap fires
    and no tap leader opens, save under KiwiHub a tap bound to one
    of its sides (#1229)**: derive the `ModifierTapHold` from the
    `ownKeyWindow` reading in `KiwiCore.ownKeyWindowDidChange`
    alone, reading KiwiHub off the key window's stamped identifier
    (`KiwiHubSide.panelIdentifier`) and, for KiwiHub alone, its
    side off the window's `KiwiHubSideReporting`; a side switch
    only triggers a re-read through `kiwiHubSideDidChange` and
    carries no value, never a flag a panel pushes;
    mark a side's row by its structured row's Lua
    (`KiwiHubSide(boundLua:)`), never its modifier, and release a
    binding's ref through `releaseBinding`, since Lua reuses it; and
    decide it on the tap thread ahead of `fireOrOpen` and again at
    a single tap's lapse (`KiwiHubHeldTapTests`,
    `KiwiHubSideTapTests`). The why
    is `docs/design-decisions.md` ▸ the #1872/#1229/#1873 amendment.
  - **On its own thread, deciding from the rows handed it** and
    passing every event no swallowing consumer answers; the
    callback does
    no AX and no main-actor hop, and a consumer hears its verdict
    on the main queue. The live factory is pinned inert in both
    `makeTestCore` twins (`ScrollTapSeamTests` ▸ `installsOffMain`,
    `liveFactoryPinned`).
  - **Carbon reads a sided chord either-side**: `carbonMask` and
    `KeyCombo.registered` strip the side bits
    (`ModifierSideComboTests` ▸ `carbonReadsEitherSide`,
    `registeredIsEitherSide`), so the
    switch off fires every sided shortcut through Carbon and a
    collapsing pair is refused as a duplicate
    (`ModifierSideRoutingTests` ▸ `offCollapses`) and named a
    `sideCollapse` conflict (`ModifierSideConflictTests`).
- **A consumer that must swallow a mouse-button or pointer event
  joins the ONE active pointer tap, `PointerTap`, reached only
  through `MouseTracker.pointer` (#2447, #2764 ruling
  2026-11-01); none creates a tap of its own.** Its creation at
  `.cgSessionEventTap` asks macOS for the Accessibility-class
  `PostEvent` service alone, never `ListenEvent` (tccd log of a
  probe at the shipped tap location, 2026-11-08; the measurement
  is `docs/design-decisions.md` ▸ *Every pointer event KiwiDesk
  must swallow goes through one active tap*). A mask that asks for
  more is measured before it joins. Obligations:
  - **One mask per consumer, the tap built from the union.**
    Each `PointerConsumers.Consumer` owns one mask constant;
    the front creates the tap over the union of the LIVE
    consumers' masks and rebuilds it when that union changes, and
    no live consumer means no tap — the live factory pinned inert
    in both `makeTestCore` twins (`ScrollTapSeamTests` ▸
    `pointerMask`, `liveFactoryPinned`; `PointerConsumersTests`).
    A torn-down or refused tap ends every stream its router owned
    through the front, and a delivery from an older tap is dropped
    (`PointerConsumersTests` ▸ `staleTapIsDropped`).
  - **Precedence is the `Consumer` order, and an owner keeps the
    stream it began** to its end, whatever the modifiers do
    meanwhile; `PointerTapRouter.route` asks the consumers in that
    order only while no one owns the stream, so a consumer added
    later (#2764's crossing, #1873's gestures) adds its case there
    and runs after the grab for a grab's stream
    (`PointerTapRouterTests` ▸ `ownsTheStream`).
  - **The callback reads only the event and the snapshot**, save
    the touch reader's live finger count, `TouchFingerCount`, a
    lock-guarded number the gesture consumer reads at a Dock
    stream's begin (#1873). The main actor publishes each consumer's
    settings as a Sendable `PointerTapSnapshot`; the pure
    `PointerTapRouter` decides from the event's own location and
    flags, never a remembered position, and the callback does no
    AX, no window lookup and no main-actor hop
    (`TouchReaderSeamTests` ▸ `fingerCountIsTheReaders` holds the
    count's one writer and one reader). Window lookups and frame
    writes run on the main actor after delivery, and an end no
    event placed carries
    no location (`PointerTapRouterTests`, `ScrollTapSeamTests` ▸
    `installsOffMain`).
  - **One re-enable path.** `tapDisabledByTimeout` or
    `ByUserInput` re-enables the tap, re-seeds the router — ending
    any stream a consumer owned — and logs; while macOS refuses
    the tap no consumer acts, and it is asked again only at
    `KiwiCore.start()` or once a consumer's switch moves the union
    (`PointerConsumersTests` ▸ `refusalWaits`,
    `refusalRetriesOnSwitch`).
  - **A swallow re-delivers to every in-process listener it
    deafens, through that listener's own door.** A consumer that
    swallows a press re-delivers it through
    `MouseTracker.deliverPress` and the press record (`recordDown`
    and its `recordUp`), and any button's press to
    `PointerRest.pressed()`, which spends hover focus's dwell
    (#3344); one that swallows a left drag re-delivers
    it to `ShelfRevealer.moved(to:dragging:)`; a consumer whose
    swallow reaches a listener not named here names it here, with
    its door or why none is owed (`ModifierGrabWiringTests`,
    `PointerButtonWiringTests`). The
    keyboard tap's listen-only mouse-down, which ends a modifier
    tap's count and may close an open key sequence (#1871), has no
    door: a grab or a bound button swallowed ahead of it leaves a
    ⌃ released within `ModifierTapDetector.pressLimit` of its
    press read as a tap, and a sequence open through the press
    still open. Both are residue no test pins, since they ride the
    taps' install order; they are review's.
  - **A bound button press is swallowed with its release, and an
    unbound one passes whole** (#3281): `PointerTapRouter+Buttons`
    takes a press whose button, keys and side the resolved list's
    `PointerButtonSettings` bind, holds it to its release while
    the tap stands, whatever the keys do, and passes every other
    press and its release untouched. A press of a button no grab
    takes — right, or any other — is decided by the buttons before
    the grab's stream is asked, the ruled exception to the
    `Consumer` order above. A held press survives a torn-down tap
    through the front, which ends it as `endGrab` ends a grab, its
    release then the app's: any teardown or re-enable during a
    held press hands its release to the app, which may act on that
    bare up (a browser's Back), an accepted residue that is
    review's. A swallowed left press is the click's,
    re-delivered through `deliverPress` and the press record like
    the grab's; its swallowed drags reach no `ShelfRevealer`, since
    a click binding is no drag (`PointerTapButtonTests`,
    `PointerButtonWiringTests`). Map a button number to its input
    through `PointerButton.gesture` alone, which is review's.
  - **A grab feeds the drag pipeline, never a drop path of its
    own**: it writes the frame through `applyFrame`, hands each
    frame to `DragCoordinator.windowMoved`, and its window's AX
    echoes stay out of the coordinator until the drop settles,
    since they read as our own animation — every echo arm asks the
    one `modifierGrabTakesEcho(of:)` first (`modifierGrabOwns`,
    `ModifierGrabWiringTests` ▸ `echoesAreLeftOut`,
    `lateEchoIsLeftOut`). **A grab's frames are latest-wins per
    window; never one queued set per pointer event** (#3266): the
    grab's one `applyFrame` passes `latestWins`, and every write
    to the window without it, instant or spring, retires a waiting
    grab frame at its entry point; a glide write merges instead
    (#3997)
    (`ModifierGrabLatestWinsTests`). A grab in flight reads as a
    held button
    through `MouseTracker.leftButtonHeld` and `anyButtonHeld`, so a
    later consumer that must act during a grab's stream — #2764's
    crossing routes it — never stands down on those reads.
- **A keypad digit is the same key as its number-row twin
  (#1074), and `KeypadKeys` is the one place that says so.** Both
  readers come to it — hotkey registration and `KeyCombo.keyName`
  — so never re-derive the relation beside a call site. Keep the
  aliased set **closed to the ten digits**; register a twin only
  once the authored key has LANDED, or the keypad keeps firing a
  binding the Settings caption calls ungranted; and never report
  a twin's own refusal, which is not the binding's. The argument
  for each of those is `docs/design-decisions.md` ▸ "The keypad's
  ten digits ARE their number-row twins" — do not restate it here
  (`KeypadKeysTests`).
- **The Hyper remap's ownership record is minted only by
  `HyperKeyRemap`'s set or the user's explicit take-over (#2471),
  never inferred from a mapping's shape** — Caps Lock → F18 is a
  common Hammerspoon setup, so a writer judging by shape would
  claim and later clear another tool's entry. A take-over re-reads
  the mapping at the click and answers through the ordinary
  `apply` when it changed, and whether a mapping is offered is
  Core's `claimable` verdict, never a key comparison in the GUI
  (`HyperRemapRecordWriterCensusTests`, `HyperKeyTakeOverTests`,
  `HyperTakeOverOfferTests`).
- **A Hyper remap re-check is owed through `recheckHyperKey` into
  the coalesced `.hyperRemap` slot, never run inline (#3550)**, at
  the doors `HyperRemapSeamTests` ▸ `recheckDoors` registers; a new
  door joins that register. `start()` and `set_hyper_key` apply
  inline, for the crash clear and the verb's reply. Never owe one
  from a layer activation, `loadConfig` or `appWideLiveChanged`,
  whose skip of an unchanged key keeps a reload from spawning
  `hidutil`; a re-check reaches `hyperStatus` only through
  `applyHyperKey`'s `setHyperState`, and the GUI asks Core rather
  than reading `hidutil` (`HyperRemapRecheckTests`,
  `HyperRowRecheckTests`).
- **A gesture reader learns Hyper only from the one `HyperHold`,
  at its chord build (#3407).** Hyper is a Carbon F18 layer, never
  an event flag, so the scroll tap, the pointer tap and the touch
  reader each pass `hyper: hyper.isHeld` at the chord build, and
  the hold is the keybinding manager's, handed to every reader by
  `KiwiCore.wireHyperHold` and from each front to its factory
  (`HyperHoldFactoryTests`). `HyperLayer.isHeld`
  reads and writes that box, so the watchdog and the disarm reach
  it through `hyperReleased`; never keep a second copy of the
  hold, and never a process-wide one, which parallel suites would
  share (`HyperHoldWiringTests`, `HyperHoldSeamTests`). When a
  hold ends mid-gesture the next event decides, as for a lifted
  modifier: add no re-evaluation on the tap thread.
- **A chord's admissibility is `SystemShortcuts.map`'s to state,
  never prose's (#1075).** That map is the one derivation the
  conflict ring and the Settings keyboard board already share
  (`KeyboardCensus.reservedKeys`), so a modifier base newly
  opened to bindings adds that base's reserved chords THERE in
  the same change — `⌥⌘` did, when size took it. **Enumerate a
  base by reading `com.apple.symbolichotkeys`, not from
  reputation, and date what you read:** `⌥⌘`'s Zoom trio (`8`,
  `-`, `=`) ships gated on an Accessibility setting and OFF,
  which is precisely how a reputation-based list misses it, and
  `RegisterEventHotKey` ACCEPTS a chord macOS holds — a refusal
  (`eventHotKeyExistsErr`) is intra-process only — and an
  enabled symbolic hotkey is then answered by macOS before the
  binding hears the press, with nothing said (#1126, measured
  2026-09-03) — save what `SystemShortcut.answer(on:)`
  answers for the row's press path, a leader, a step key, a
  sided row and a `MacOSChords` row being the keyboard tap's ([gui.md](gui.md) ▸ the tier
  bullet, #3239, #3311). **Judge a row and a step key by that one
  rule, through the path `KeybindingConflicts` stamps from
  `KeyboardTapArming`, never a second verdict**, and move a case
  only from a measurement on its path: a posted press reaches the tap
  but never Carbon, so it proves nothing about a Carbon row, and a
  chord a posted press cannot fire is unmeasured on both
  (`PressPathConflictTests`). **A hand measurement logs what macOS
  did, never only what the row did**: run a poller of the macOS
  effect (the input source through `TISCopyCurrentKeyboardInputSource`)
  on one timeline with the row's fires, beside an unbound control
  press — a "the row fired" reading without it shipped ⌃Space as
  won when both fire (#3504). The product ruling is
  `docs/design-decisions.md` ▸ "Size is not a positional verb"
  (`SizeLayerSeedTests`).
- **KiwiDesk's own windows are discriminated per WINDOW, never
  per process (#678 item 18).** `shouldForceFloat`'s own-process
  arm reads the tiling mark
  (`OwnWindowTiling.identifier`, through the
  `ownWindowIdentifier` seam) rather than floating everything
  the app itself opened: the Settings window tiles, and the
  tour and the Config Issues window do not. So **never widen
  that arm back to a bare `isOwnProcess(pid)`** — the two
  windows the mark separates want opposite fates, and the
  polarity is what keeps the failure cheap: an own window is
  chrome unless marked, so forgetting the mark costs a stray
  float, never a chrome window taking a layout slot. The
  census of which own window is which lives on
  `OwnWindowTiling` — cite it, do not re-list it, since a new
  own window falsifies every copy and reds none of them.
  Two guards, reading different halves:
  `SelfWindowExclusionTests.forceFloatConsultsTheMark` injects
  the seam and pins that the verdict follows it (the flag is
  otherwise unobservable, so a call site that stops consulting
  it reds nowhere else), and `OwnWindowTilingSeamTests`' map is
  the one copy of who may stamp the mark. The product argument
  is in `docs/design-decisions.md`; the GUI half of it, in
  [gui.md](gui.md).
- **A held resize chord glides through one tally, one refusal
  funnel and one release channel (#1056, retimed #1082).** Three
  obligations, each with the same failure mode — the feature
  silently stops meaning what it claims while every fake-driven
  suite stays green — and one guard suite,
  `HoldGlideEligibilitySeamTests`:
  - Every command a hotkey fire runs reaches the hold engine
    through the ONE `KiwiCore.execute` wrapper. Eligibility is
    "what the press DID", so a second `dispatchCommand` caller
    runs commands the tally never sees; the suite pins the
    single call site. Since #1082 that wrapper also carries the
    ARGUMENTS, because the glide re-issues the press's own
    `resize` rather than re-running the binding.
  - A new refusal cue on a glidable verb routes through
    `cueResizeRefusal` (`KiwiCore+SizeLimitPill.swift`) — the
    funnel is what ends a held run, so a cue beside it pills
    once per FRAME. A refusal reaching the funnel during a glide
    ends the run uncued, unless a fire or a pressed write's report
    made it (#3017, `HoldGlideRefusalWiringTests`). The suite holds
    every `refuse*` function to the funnel and the funnel as
    the one `borders.onResizeRefusal` caller.
    **A hold can also end with no refusal, through
    `KeybindingManager.endGlide` (#2709):** only for a glide step
    that would push a window into a run, or that meets a weight's
    limit above the floor, each of which is no limit the window
    has. Anything else that stops a window routes through the
    funnel.
    **Since #1258 the funnel also DRAWS, bumps and sounds**, so
    a new refusal adds a CASE and a sentence, never a body: the
    case carries what the drawing decides from (its axis, its
    discriminators), `ResizeRefusal+Rendering` maps case →
    glyph, sentence and the paired second pill, and a `refuse*`
    function names a case and nothing else. The shape earns its
    keep by making a wrong choice READABLE — a sentence chosen
    inside a `refuse*` body was a wrong CALL rather than a wrong
    value, which no test could see, and five review rounds each
    found one. So a discriminator added to a case owes an
    assertion on BOTH its values; `NothingToDivideCueTests` and
    `RefusalCueSeamTests` (▸ the funnel never sounds ahead of
    its drawing) are where those live. The gate on that
    funnel, in `noteResizeRefusal`, is `isFiring`, `isGliding` or an
    armed hold, not
    `isFiring` alone: a glide runs outside any binding fire, so
    dropping the second term leaves the run with no refusal to end
    it, exactly where the hold needs one (`HoldGlideRefusalWiringTests`), and a
    fixed window's report lands in the key-repeat wait (#2994,
    `FixedSizeWindowWiringTests`).
  - The engine arms only when its registrar conforms to
    `HotkeyReleaseReporting` — a hold with no stop channel
    must never start — so a wrapper or replacement registrar
    that drops the conformance turns the feature off with no
    red anywhere else; the suite pins the production default's
    conformance. **The arm additionally refuses when the press's
    own registration did not survive its fire** (#1082): a body
    that calls `bind` mints fresh ids, so no release for the
    pressed id will ever arrive. The repeat ladder caught that
    one layer down, because a tick looked its registration up in
    order to re-fire the binding; the glide looks nothing up, so
    the question is asked at the arm or nowhere
    (`HoldGlideWiringTests`). A run is also bounded by
    `HoldGlide.maxRunSeconds` against a lost release event —
    the #611 force-settle shape, reported through the
    manager's log seam, never silent (the overrun-to-log
    wiring is pinned by `HoldGlideWiringTests`, since the
    seam defaults silent and every machine harness assigns it
    by hand). That bound is spent in SIMULATED frame time,
    accumulated from frames actually delivered, so a starved
    main queue cannot age a hold it never ticked — the same
    idiom the #611 bullet below states for the animation
    watchdog. It differs from that bullet in owing a SECOND
    net: the watchdog's clock is the animation's own
    integration, while the glide's is a `DisplayLink` bound to
    one `NSScreen`, which display sleep or a disconnect
    mid-hold simply STOPS. So a wall-clock backstop of the same
    length sits under the frame bound — a net must not depend
    on the thing that died — and it can never truncate a
    healthy glide, since frame time is at most wall time
    (`HoldGlideRunTests` ▸ `wallClockBackstopEndsAFrozenGlide`).
    Keep both, or the primary is unreachable in exactly the
    failure it exists for.

  **The glide's two seams are INVERTED, and take the two-sided
  guard** (`HoldGlideSeamTests`): `applyGlideStep` and
  `startFrames` default inert on `HoldGlide` and are opted into
  live by `KiwiCore+HoldGlide`, because a live default would
  build a `CADisplayLink` on a real screen in every suite that
  arms a hold. The inert default is a working no-op rather than
  a crash, so a deleted wiring is the silent direction — which
  is tests.md's inverted-seam rule, and the reason both needles
  are pinned by exact count rather than by "no strays". The two
  are not equally exposed, and that suite's docstring is the one
  copy of which is which: state the asymmetry there when you
  change either seam, rather than averaging the two into one
  claim here.

  **A glide's writes are INSTANT, on every resize path** (#1082,
  extended to the floating one by #1090). The bit a write
  consults is `HoldGlide.isApplyingGlideStep` (read as
  `keys.isApplyingGlideStep`), set around ONE re-issued command
  and cleared on every exit — never `keys.isGliding`, which is
  the hold's lifetime and answers the per-write question wrongly
  in both directions: an unrelated Lua/CLI/IPC resize arriving
  during a hold would lose its animation, and a hold whose frame
  clock dies would leave the bit stuck on for the session. Who
  may read that scope is pinned by count
  (`HoldGlideSeamTests`), because a reader in the resize command
  file inherits two behaviours at once — write instantly, AND
  stand per-frame work down. Springing a glide frame smooths an
  already-smooth signal and generates the #611 retarget storm
  below deliberately — a changed target every frame is what the
  watchdog cannot tell from a long drag — so writing instantly is
  a safety property, not only feel. **Every glide write is also
  latest-wins** (#3997): pass `latestWins` through `retile` or
  `applyFrame` from the glide-step read (`resizeIsGlideWrite`, or
  `isGlideWrite` where the float paths sample it), never from the
  instant decision, which an aspect-locked press also reaches.
  Without it an app slower than the display queues one set per
  frame and keeps moving after the release (`GlideLatestWinsTests`).

  **What each path measures from is what made this conditional,
  and the floating one needed a record built for it.** A tiled
  path writes a stored ratio, weight or length and re-derives
  geometry from it, so an instant write leaves the next frame's
  base exact. `resizeFloating` measures from a FRAME, and its
  only commanded base was the in-flight animation's target
  (#129/#1056) — which an instant write does not create, and
  which `AnimationEngine.animate` never creates at all under
  Reduce Motion, with animations off, or with the engine
  disabled, since it opens `guard isEnabled, !reduceMotion()`.
  That is why Reduce Motion was the configuration where the
  FLOATING path was worst: at glide rate most frames re-based on
  the same stale echo and 71% of a held resize was lost
  (measured, #1090).

  So a floating write now records what it commanded, in
  `GlideCommandedBase` on the animation engine — beside the
  target it stands in for, so a caller asks ONE accessor
  (`commandedFrame(window:includingHeldGlide:)`) rather than
  branching on which store holds the answer. **A commanded base
  stored here must be BOUNDED at both ends of its life, and the
  two bounds do different jobs — keep both.** Only a glide STEP
  may read it, which is what stops a press measuring from another
  press's record (the #1057 objection that refused the #881
  instant stamp as this base). And it is CLEARED at the start of
  every physical press, which is what stops a record an unrelated
  earlier press left behind being read by a later hold that
  reaches the same window.

  **Hang that clear off the PRESS, never off the glide's end.**
  `onGlideEnd` fires only for a run that actually glided, so a
  tap's record would stand forever; and on the refusal path it
  fires synchronously from inside the command that then records
  (`refuseShrinkAtMinimum` → `noteRefusal` → `cancelRun`), so a
  held shrink parked on a floor clears before the write it meant
  to undo. `HoldGlide.onFireBegan` is the seam, pinned by count
  from both sides in `FloatGlideSeamTests` ▸
  `fireBeginSeamClearsTheFloatingBase`, with the sequence driven
  end to end in `FloatGlideAccumulationTests` ▸ `A stale record
  from an earlier press is not read`. That same suite carries
  the headless net for the INSTANT WRITE — a floating write that
  re-decides its animation beside the call site instead of
  taking `resizeWritesAnimated` reds exactly one assertion in
  the whole tree, and that one is display-gated, so the routing
  is pinned by a source scan as well (guard-prover, 2026-08-29).
  One ruled narrowing: an aspect-locked float's press writes
  instantly too, since a spring's steps land short on mpv and cost
  its ratio (#2973, `FloatAspectJudgementTests` ▸
  `lockedPressIsInstant`). A new resize write path
  inherits the instant write and owes the same two questions:
  what is my next frame's base, and what retires it?
  `move_floating` answers them as `resizeFloating` does, and since
  every press of it writes instantly, it always takes the press
  residue below (#2972, `FloatNudgeGlideTests`).

  Two residues stay, deliberately. A PRESS still re-bases on the
  echo-fed frame where no animation is in flight — the accepted
  limitation `docs/accepted-limitations.md` records, and the
  thing the read gate is protecting
  (`FloatResizeAccumulationTests` ▸
  `instantPathKeepsTheEchoBase`). And the record is NOT
  invalidated mid-hold by the #677 ledger's genuine-resize
  classifier: that verdict is a heuristic, and one false
  "genuine" during a glide would re-base a frame on the echo and
  re-open the defect. The hold is the ceiling instead.

  The product rulings (which verbs glide, the tally, the glide, the
  steps-per-second unit) are argued in `docs/design-decisions.md`
  ▸ "A held resize chord glides"; widen
  `HoldGlide.glidableCommands` only with a ruling of that
  shape, and the set's members must name real commands (the suite
  derives them from the API census, so a §5 verb rename reds
  there).
- **The notification path resolves a window from the tracked
  map before asking the app (#1084).** `AXHelper.windowID(of:)`
  is `_AXUIElementGetWindow`, a synchronous MIG round-trip into
  the observed app, and it runs on the thread that delivers the
  `CADisplayLink` callback. Every frame KiwiDesk applies emits a
  move/resize notification, so paying that call per notification
  makes a resize starve its own frame clock: 42 stalls in ten
  seconds of held resize, worst 607 ms, ~37% of main-thread
  samples blocked in it — against 1 stall at 134 ms once the
  arms resolved from `elements[pid]` instead (device,
  2026-08-29). Since #1088 the focus and title arms take the
  same route — a browser storms title changes on that thread,
  every page load and every command — and a new arm on this
  path takes it too: the id from `EventLoop+WindowIDResolution`,
  and every read of the element OFF the main actor through
  `AXReadCoalescer` (#618's shape), delivered after the read
  with the observer and the registration re-checked there.
  The ask is logged (`notify: … asked pid …`) and the focus
  delivery names its read (`focus: w… liveness read …ms off
  main`), so a device trace tells the two paths apart.

  Two properties the map does NOT have, both paid for in
  regressions the same night, so a router owes an answer to
  each:
  - **Liveness.** Asking filtered destroyed elements for free —
    they answer nothing. The map still names a window whose
    entry the destroy sweep has not reached, and the frame read
    that follows answers `.zero`, which folds into state and
    drags the overlays with it. The move/resize arms buy it
    back by dropping a zero frame at delivery
    (`NotificationWindowIDTests`); the focus arm reads a frame
    for exactly that verdict and drops the same way
    (`FocusArmRouteTests`); the title arm drops a FAILED copy —
    `nil`, never the empty string a window can really carry
    (`TitleArmRouteTests`). A new arm states which of the two
    it drops on, or a dead window's stale reading folds into
    state again.
  - **Uniqueness.** The map is keyed by id, so nothing forbids
    two ids pointing at one element, and `Dictionary`'s
    iteration order is undefined — "the first match" is a coin
    flip per notification, and the wrong side moves the wrong
    window. Resolve only an UNAMBIGUOUS match and hand an
    ambiguous one back to the app, which is the party that can
    settle it. A re-key removing its old key first
    (`EventLoop+Tabs.applyTabRekey`) is what keeps ambiguity
    rare; it is not what makes the lookup safe.

  What the hop changes, each held by the suite that drives it.
  **An arm that acts only on a TRACKED window drops a MISS
  rather than asking**, through the one `trackedWindowID` — the
  title arm, registered per window at `track`, so a miss is a
  released window; and the destroy/minimize arm, whose own
  tracked gate an asked id could pass only under a non-equal
  element the map never holds, and whose miss is the COMMON
  case since the focus-change reconcile sweeps a closing window
  first. A consumer of `.windowTitleChanged` that comes to need
  an untracked id owes the title arm its ask back
  (`TitleArmRouteTests`, `NotificationWindowIDTests`). The focus arm keeps the ask for
  a miss, because #21's classification needs the panel's id.
  **The focus read is keyed per APP and rides its own per-app
  lane** (`AXReadCoalescerFocusTests`): `kAXFocusedWindowChanged`
  is a single-valued stream, so a per-window key lets a
  re-report of X dispatch behind Y's read and land LAST, and a
  lane shared with the frame storm parks the report behind
  queue depth × a stalled app's messaging timeout, past the
  wall-clock ledgers its consumers read. **Every gate on a
  focus report is judged at DELIVERY, never at receipt**
  (`FocusArmDeliveryTests`): the #1322 provenance, because two
  apps' reads ride two queues and a slow app's report can land
  after a fast app's activation; and a report older than the
  last focus KiwiDesk COMMANDED is dropped, since the blocking
  read used to serialize the notification ahead of the next
  hotkey and a stale report landing after `focusWindow` dropped
  the scrolling raise —
  `focusWindow` stamps `EventLoop.lastCommandedFocus` for a
  command onto ANOTHER window, after the #1345 refusal, so the
  z-order closing re-asserts (same target) and a refused command
  supersede nothing. **A report the app has since superseded is
  dropped too** (#1930): every report asked for — the focus arm's
  and the activation's — takes a ticket from
  `FocusReportOrder`'s one counter, and one delivered after its
  app EMITTED a newer one is stale. Emitted, never asked: a newer
  report the arm then dropped (a dead element, a shadow, a panel)
  supersedes nothing, or it would discard the activation report
  it raced (`FocusReportOrderTests` ▸
  `droppedNewerReportSupersedesNothing`, `newerReportDropsTheWaitingOne`).
  The gates judged at delivery live beside `reportsFromActiveApp`
  in `EventLoop+FocusReport`, and a new one joins them there.
  The report-reacting re-asserts
  (`+PlacementBounce`, `+AccessibilityReturn`,
  `+MenuBarRevealReturn`, `+FocusEvents`' sibling arm) write no
  stamp BY RULING: each runs inside `handleWindowFocused`,
  restores the focus the report displaced and is bounded by its
  own door, so a stale report meets the arm it would have met
  anyway; a NEW door that moves state focus onto another window
  outside a report stamps, or argues here why not. Priced
  residue: the create fold's spawn focus stamps nothing, so an
  older same-app report landing after ⌘N is corrected by the
  new window's own queued report one read later — in scrolling
  a double pan; stamp at the fold's consumer if a device sitting
  shows it. The #160
  float recheck rides the title delivery, pinned by
  `NotificationArmNeedleTests` because its next read is a
  direct AX call no fixture can answer; that suite also holds
  the whole `Events/` tree to the resolver — its `allowed` map
  the one copy of who may spell `AXHelper.windowID(`, its
  `allowedSeam` map of who may call `resolveWindowID(` directly,
  the blind spot the route suites' log-line channel has — and
  pins the `focusWindow` stamp, which no behavior suite can
  see.
- Use **one `DisplayLink` per screen** (mixed refresh rates).
  Never drive animations from a single global timer.
- **Every `.windowFocused` the loop emits comes from the app
  macOS activated last, and a new emitter in `Events/` asks
  `reportsFromActiveApp` or states why it cannot.**
  `AXFocusedWindowChanged` is per-APP: a non-activating panel (the
  `AXSystemDialog` the Claude desktop app's overlay is) empties
  its app's focused window while up and flips it back to the
  main window on close without the app ever becoming frontmost
  (measured, #1322), so the flip is app-internal, and honoring it
  parked the anchor on a window without the system focus until a
  click. The gate reads `lastActivePid`, which the activation
  channel keeps and `stop()` forgets, with `frontmostPID` — nil
  until `armMachineSeams` wires it from the one frontmost chain,
  a wiring `ClickProvenanceWiringTests` needles — standing in
  before the first activation; it DROPS rather than
  holds, and with no reading at all the report stands (fails
  OPEN). Since #1088 the gate is read at the report's DELIVERY,
  after the off-main liveness read (the bullet above says why).
  `FocusReportProvenanceTests` drives the real branch and
  `FocusReportEmitterCensusTests` is the census of emitters. Stated,
  not held: an app that does activate is re-reported by
  `appActivated`'s own focused-window read, which is what closes
  the ordering race on a real cmd-tab — that read may name a lazy
  app's OLD window, and #465 then converges it.
  The #3876 sheet signal emits none and skips the gate: it opens a
  plated window by command, from a report the app sends while
  behind, so KiwiDesk's own close mark stands in for provenance
  (`SheetFocusSignalTests`, `PlateSheetMarkTests`).
- **A pid LaunchServices cannot name is never an identity
  (#1785).** A process an app starts as its own LaunchServices
  child (Orion's second profile) is listed with pid -1 — even
  looked up by its real pid — and its activation announced under
  its parent's pid or none, while the WindowServer and AX know
  its real one (device, 2026-09-29). So a pid ≤ 0 is never read
  as the active app, and an activation announced without one is
  attributed to the unlisted process of its bundle
  (`EventLoop.process(of:)`), which the launch follow and both of
  `appActivated`'s reconciles — the app just left, the process
  itself — key on as a named activation's would; a Core read of
  the frontmost app takes the one `frontmostPIDProvider` chain,
  never `frontmostApplication` beside it; an activation of an app
  with such a process reports no focus of its own, since its
  announced pid's focused window is the parent's even when the
  user chose the child's; **among sibling processes the gate
  counts a report only while LaunchServices calls THAT process
  active, asked by its real pid** (`ProcessIdentity.isActive`),
  a record missing at that moment being no reading, so the report
  stands — a click on the child is announced under the parent,
  which LaunchServices marks active for 25–190 ms first, and the
  inactive profile keeps reporting focus for its real window, 54
  such reports in two sittings that each provoked a placement
  re-assert (device, 2026-09-30); an announced pid naming a
  process's app is the one `EventLoop.names(_:appOf:)`, which the
  gate and the #292 preflight both take; every AX focused-window
  read goes through `focusedWindowID(pid:)`, which names a
  shadow's front-most tracked sibling; and **a focus report
  naming a shadow is dropped at the arm, never mapped onto its
  host** — the twin takes its process's focus as the process
  DEACTIVATES, so the report says where the user left
  (`ProcessIdentityTests`, `ProcessIdentityWiringTests`,
  `FocusedCommandGuardTests` ▸ `allowsOnSiblingForeground`,
  `ProcessIdentitySeamTests` ▸ `focusArmDropsTheShadow`,
  `announcedPidHasOneReading`, `ShadowWindowFocusTests`).
- **An animation length is app-wide, and is read with its switch
  in one place (#3237).** A reader pairing a profile's
  `animations.on_*` switch with an app-wide length goes through
  `AnimationSettings`' `expandSeconds(at:)`, `revealSeconds(at:)`
  or `windowMS(at:)`, never `appWide.animation*DurationMS` beside
  its own switch check, so a gate that joins the length (#3238's
  Reduce Motion) reaches every reader at once. The window engine's
  two cached lengths are written only by
  `KiwiCore.syncAnimationEngine`, reached from
  `animationPaceChanged` on every change of the live app-wide
  values; the engine's own stored defaults are the app-wide
  defaults until the first change, so a default moved on one side
  is moved on both (`AnimationPersistenceTests`).
- **A Reduce Motion gate in Core reads `ReduceMotion.isOn`, and
  `ReduceMotion.kiwiDesk` has one writer (#3238).** The home ORs
  macOS's setting with KiwiDesk's own Off, so a gate that reads
  `NSWorkspace` itself plays motion while the speed preset says Off
  (`ReduceMotionHomeTests` ▸ `oneRead`). The flag is a mirror of
  `appWide.animationReduceMotion`, written only by
  `appWideLiveChanged`, so a second writer would let the two
  disagree (`ReduceMotionHomeTests` ▸ `gatesAreWired`). The GUI
  tree's side is [gui.md](gui.md) ▸ The Reduce Motion gate.
- **The spring integrator must stay inside its stability bound
  (#599).** `Spring.step` is semi-implicit Euler, which amplifies
  instead of damping once the step is large relative to the
  spring's response — so a 60 Hz tick diverged for every duration
  below ~80 ms, and the position ran away to infinity. It
  substeps to stay under `maxStableStep`; do not "simplify" that
  loop away. **If you re-derive the bound, use the real
  condition** — `k·h² + 2·c·h < 4`, i.e.
  `ωh < 2(√(1+ζ²) − ζ)` — not either term alone; `k·h² < 4` is
  the undamped special case and `|1 − c·h| < 1` is necessary but
  not sufficient. The shipped `1/max(ω, c)` is conservative
  against that for every ζ > 0, and **its margin — including the
  minimum, where that minimum sits, and the two shipped springs'
  values — is computed and asserted by
  `SpringStabilityMarginTests`**, which also proves the halving
  is load-bearing by showing the looser `2/max(ω, c)` lands
  outside the bound at the damping the engine ships. Read the
  numbers there rather than from this paragraph. What the numbers
  are *for*: the engine's spring and `DeadEndBump`'s sit on
  opposite sides of which term `max` selects, so neither can
  stand in for the other. Substepping rather
  than a duration clamp because there is one `DisplayLink` per
  monitor at mixed rates and a spring outlives a cross-display
  move — 120 Hz was always inside the bound, which is why this
  reproduced on some machines only.
  **Why it mattered far beyond one janky window:** a diverged
  animation never satisfies `settled`, so it never leaves the
  engine, `activeCount` never returns to zero and `notifyIfIdle`
  stops emitting `onAllAnimationsEnded` — killing the deferred
  focus raise, the z-order restore and the overlay re-sync for
  the rest of the session. Anything new that waits on that signal
  inherits the same exposure, so keep the integrator honest
  rather than gating each consumer — and read the #611 bullet
  below, which is the net for whatever gets past it.
- **Force-settle non-convergence rather than waiting it out
  (#611).** The bullet above is the one *known* way to wedge the
  settle signal; the watchdog in `tick` is the net under it, so
  the next one — a pathological Lua-supplied spring, an
  integrator change — costs one window a jump instead of three
  subsystems for a session. Past `max(5s, min(12 × response, 60s))`
  of motion an animation snaps to its target and leaves the engine
  through `FrameAnimation.forceSettle`, the same exit a clean
  settle and the non-finite net take. Keep it one recovery shape:
  that is the shape already proven to release the signal.

  Three things about it are load-bearing, each with its own
  guard — and the inverse is guarded twice, because a watchdog
  that fires on healthy motion is worse than none:
  `healthyMotionNeverTrips` sweeps the real `animate` path, and
  `slowestHealthySettleIsPinned` covers the same ground with no
  `NSScreen` — the first returns vacuously on a headless host,
  so the second is what keeps the inverse guarded there:
  - **Both terms of the bound**
    (`bothTermsOfTheBoundBind`). Not for the reason it is
    tempting to give: the floor is *not* slack for a slow-AX
    app, because a blocked app costs wall-clock and ages an
    animation by at most one tick's worth. It is a margin
    argument — each term is the thin one at the end the other
    covers, so keeping both is what holds the worst case clear
    of the slowest healthy settle. Neither term alone would fire
    on today's measurements, so this is headroom against a
    future change to the clamp, the mapping or the integrator
    rather than a live fix. **The ratios are computed and
    asserted by `slowestHealthySettleIsPinned`** — do not
    transcribe them back into this file. A ceiling caps the
    multiple, or a spring built with a large response opts out
    of the watchdog entirely (`hugeResponseStillTrips`).
  - **Age is simulated, never wall-clock**
    (`ageIsSimulatedNotWallClock`). `step` accumulates
    `Spring.integratedSpan(dt)`, so a stalled `DisplayLink`
    ages an animation by what it moved rather than by how long
    the display slept. That span deliberately does **not**
    share `Spring.step`'s other refusal (an unusable
    `maxStableStep`): such a spring integrates to a standstill
    without settling, and ageing it anyway is the only reason
    the watchdog can reach it
    (`aFrozenSpringIsStillRescued`).
  - **`retarget` restarts the clock only on a changed target**
    (`retargetResetsAge`, `unchangedRetargetKeepsAgeing`). A
    live make-room drag retargets its siblings for as long as
    the user holds the mouse, so a new target must reset; a
    retile loop re-issuing the *same* placement must not, or it
    blinds the watchdog to the one wedge it could plausibly
    meet in production.

  Two known holes, both accepted rather than overlooked. A storm
  of genuinely *different* targets defers the bound indefinitely
  — indistinguishable from a long drag from inside the engine,
  which sees one retarget and no history, and the first target a
  storm stops on ages normally. Do not answer it with a second,
  non-resetting accumulator: it cannot tell a storm from a long
  drag either, so it only relocates the threshold and buys a
  false snap during the interaction the reset exists to protect.
  If it ever needs a real fix, that belongs at the retile path,
  which can see retiles per unit time. And the
  watchdog is only as live as the clock it rides: nothing ages
  while a display's `DisplayLink` is stopped, so **never stop a
  driver while animations are still resident on its display** —
  that is the precondition the whole net rests on. Stated as an
  obligation on purpose: "every teardown path drains first" is
  true today and nothing keeps it true, so it is the caller's
  job to hold, not a fact to rely on.

  `DeadEndBump` is deliberately outside this net. It feeds no
  global signal (`BorderBumpAnimator` keeps its own map), its
  input space is closed — clamped impulse, constant target, a
  hardcoded spring `SpringStabilityTests` already pins — and
  `flushAll()` is a real, wired escape hatch. Do not widen the
  engine's watchdog to cover it.

  Report both nets through `AnimationEngine.onLog` (wired in
  `KiwiCore+Bootstrap`, asserted end-to-end by
  `AnimationNetLoggingTests`, in `engineLogReachesTheCore` — a
  seam declared and never wired bypasses the sink in production
  while every unit test that sets it by hand stays green). A
  starved FRAME CLOCK is the third reporter under the same
  argument (#1084) and differs in one way that matters: it
  defaults LIVE on `DisplayLinkDriver` rather than waiting to be
  wired, because there are two driver construction sites and a
  bump-only period would otherwise be silent about a stall both
  can see. `AnimationEngine` redirects it to its own sink; it
  does not enable it. A rescue
  that fires silently removes the symptom that made #599
  findable and leaves only a visible jump.
- **A shrinking axis snaps to target on frame 1 unless the
  caller promised `BatchSizing.allSpringSized` (#593), and that
  promise is opt-in, never inferred.** The full argument — why
  the discriminator is "does this pass place any window at its
  final size in one frame" rather than "is this a resize", and
  why the default has to be the pessimistic one — is the doc
  comment on `BatchSizing` itself, which is where a caller
  reaches it. Do not restate **the discriminator argument or the
  default's asymmetry** here or at a call site — that is the part
  which was three prose copies once. Site-specific eligibility
  reasoning (why *this* pass may or may not promise) belongs at
  the site, because it is not in the type.
  Two things worth knowing before you edit this directory:
  a promise is **enforced**, not trusted, at
  `TilingEngine.retile` (a pass carrying `newlyCreatedWindow`
  is forced back to `.mayInstantSize` whatever it asked for),
  and entering `.allSpringSized` from `.mayInstantSize`
  mid-flight must go through `FrameAnimation.reseatSize` —
  a structural shrink renders its target from frame 1 while the
  size springs keep travelling, so the spring is not a claim
  about the window until it is re-seated.
- **The engine names a frame's `FrameWrite`; the applier picks its
  AX calls (#4060).** A frame that starts, ends or replaces an
  animation — the settle, the snaps, a new window's seed — is
  `.whole`, never `.flight`, so a clamp or a drifted origin
  converges. The applier writes a `.flight` frame's size alone
  only at the origin its own last queued write left
  (`writtenOrigins`), so a write that may not end at its origin —
  a size-led one — records none, and a door that writes an
  animating window's frame outside `apply` clears the record, as
  `applyInstant` and `writeAway` do; a new door is review's, since
  nothing scans for one (`SizeOnlyWriteTests` ▸
  `awayClearsTheOrigin`). Every frame reaches the applier and the
  overlays through the one `animation.apply`, so a second engine
  output is the bug.
- `AnimationEngine.cancelAll(snapToTargets:)` is a **test drain
  primitive**; production has no global cancel by design (`stop()`
  tears down differently on purpose, `displaysChanged()` covers
  the per-display case, `cancel(window:)` the per-window one).
  Read its doc comment before filing it as dead code, and if a
  lifecycle event ever does want it, wire it deliberately and give
  it a test — an untested escape hatch is discovered not to work
  at exactly the moment it is needed.
- **A press on one of our own windows is recorded per WINDOW,
  and reaches every press consumer with its origin
  (#953/#1281).** A **global** monitor
  never sees an event routed to our own windows, which left the
  one tiled own window with no recorded press to classify its
  gesture by — so `isResizeGesture`'s trailing-event branch and
  the resize-vs-move ghost gate both went blind on it while
  working for every other app. Trailing events read the record
  through the one `recentSinglePress`, which #1798's late float
  move shares. `MouseTracker`'s local arm closes that, under two
  obligations:
  - **Gate the recorded press on `OwnWindowTiling.identifier`**,
    read from the pressed window
    (`OwnPressMonitorSeamTests`, and
    `OwnWindowGestureDeliveryTests` for the decision itself).
    This is #678 item 18's per-window discrimination, not an
    exemption from it: the bars' item views take `mouseDown`, so
    do the tour, Config Issues and every `NSOpenPanel`, and only
    the marked window can be in a TILED gesture — an ungated arm
    lets a click aimed at chrome overwrite the one press slot
    the classifiers read.
  - **Close a press only from the arm that opened it**, which is
    `Press.Origin`, never the release event's own window
    (`OwnWindowGestureDeliveryTests`). `press` outlives every
    gesture — only `stop()` clears it — so an ungated release
    re-stamps `upAt` on whatever press is still sitting there,
    and once the down half discriminates that means a click on
    chrome refreshing a third-party press recorded minutes
    earlier, which `isResizeGesture` then reads as a gesture
    that just ended. Fail-closed is the safe direction here and
    the reasoning is easy to invert: the classifier reads the
    press only through `guard let up = press.upAt`, so a press
    left open is INERT while one closed by the wrong arm is
    acted on. Provenance also survives an up delivered with no
    window at the end of a frame-resize tracking loop, which a
    mark-gated release would drop.
  - **The press fan-out hears BOTH arms and carries the press's
    ORIGIN; a consumer that must stand down for an own-window
    press gates on the origin, never on which arm called
    (#1281).** A click beats every focus distrust through
    `recentClickReached` (#687), and that held for every window
    but one: the stamp was wired on the global arm alone, and a
    global monitor never sees a press routed to our own windows,
    so for `PlacementLedger.echoWindow` after the row panned
    Settings out a click on it was #1161's bounce. Both arms now
    deliver through the one `deliverPress` — the local arm
    INLINE, since provenance is a press-time fact and an enqueued
    job's order against our own window's AX report is not
    guaranteed — and the one boot closure takes the one
    `stampLeftClick` unconditionally while `followDisplayUnderClick`
    runs for `.otherApp` only, its bar-overlay exemption being the
    blindness it is built on (#446). Widening what a consumer
    hears is a ruling at the CONSUMER, never a second channel
    named by the arm (`OwnWindowGestureDeliveryTests` ▸ the
    fan-out carries the origin; `OwnPressMonitorSeamTests` holds
    the fan-out to one call site; `OwnPressProvenanceTests`,
    `OwnPressProvenanceSeamTests`; `lastLeftClick` has one
    production writer, `OwnPressProvenanceSeamTests` ▸
    `oneWriter`).

  The delivery half of the same defect — why our own window's
  gesture was not observed at all — is
  [accessibility.md](accessibility.md)'s, because it constrains
  a file under `AX/` that this rule's `paths:` do not reach.

- **A Space switch's motion is DRAWN, and each window still
  moves once (#1956, #2524).** The plate slide is a picture over
  the windows, never an animation of them: keep the switch's pass
  the instant one, since re-animating window frames on a switch,
  or adding a write per window, re-opens the corner slide's
  per-frame AX cost (`SpaceSlideSwitchTests` ▸
  `slideCostsNoExtraWork`). Stage an incoming
  window's writes in `FrameApplier`'s hold through EVERY applier
  write path (`SpaceSlideSeamTests` ▸ `writePathsReachTheHold`)
  and release them from the app's own queue at the landing —
  KiwiDesk's own window, whose queue is main, excepted — once,
  inside one Enhanced UI hold (`FrameApplierHeldTests`); a play
  that ends early releases what it held, whichever activation
  overtook it — asked once at the head of every retile, never per
  activation door (`SpaceSlideSwitchTests` ▸
  `instantSwitchReleasesHolds`, `overtakenPlayEnds`), the one
  ruled exception being `spaceSwitchRetile`'s own
  `endSpaceSlide()`: a navigation that stands the slide down cuts
  a running one. A frame write outside the applier drops every
  hold first, or a landing undoes it — the quit gather is the
  instance (`SpaceSlideSeamTests` ▸ `gatherDropsTheHolds`).
  Move KiwiDesk's own window through AppKit inside the caller's
  turn, never on a later main-queue turn
  (`FrameApplierOwnWindowTests`). Never move the overlay's
  panel during a play: what moves is a layer timed from the
  press, through `BarMotion`'s censused members
  (`BarMotionSeamTests`); the never-moved half is
  review's, since no fixture orders a panel in. On a split screen
  the slide is its target's area's (#3517 ruling 8): the Space it
  leaves is the one that area shows, its page is
  `slidePage`'s, its axis that area's Space Bar edge, and a press in
  another area drops the play (`AreaSpaceSlideTests`,
  `SpaceSlideBurstTests` ▸ `otherAreaDrops`). And play only
  for navigation that passes a `SpaceSlideIntent`, read before
  the switch activates (`SpaceSlideSwitchTests` ▸
  `onlyNavigationPlays` holds the display follow; boot, wake and
  a restore pass none through `spaceSwitchRetile`'s nil default,
  which review holds). A switch a Space STEP made hands its step
  to the intent (`switchSpace(to:warp:step:)`), and the slide
  reads its direction through `SpaceSlideIntent.direction` alone,
  so a wrap slides in the key's direction (#2592,
  `SpaceWrapWiringTests` ▸ `stepReachesTheSlide`, `SpaceWrapTests`
  ▸ `slideFollowsTheKey`); a new step-made door that omits the
  step slides a wrap backward, which the nil default compiles.
  The Space cue (#2143) rides the same
  intent: `spaceSwitchRetile` is its one payer, where no slide
  ran, and the slide and the cue ask the one
  `drawnSpaceTransition(for:)` — the one Core reader of the stored
  `space.transition` and `space.scroll_transition`, picked by the
  intent's `scrolled` (#2971) — so a stand-down or a second reader
  added beside it leaves a switch with neither, or with both
  (`SpaceCueSeamTests`). `stepSpace` takes `scrolled` as a required
  argument and only the gesture may pass `true`, never a scope bit
  like `fromSpaceBar`, which catches inline Lua; below `stepSpace` it
  defaults `false`, so a new gesture door calling `switchSpace` itself
  owes it or reads the keys' pick
  (`SpaceWrapWiringTests` ▸ `scrolledReachesTheIntent`). Slide under
  Reduce Motion reading as Show the Space is stated once, in `SpaceTransition.drawn(reduceMotion:)`,
  which that reader and the Settings rows ask, never a copy of
  its branch beside either. The one ruled stand-down inside the
  payer is a switch the Space Bar picked (#2591): every bar door
  that can switch opens the one `fromSpaceBar` scope beside its
  `withUserMotion`, and only `paySpaceCue` reads the bit, so such
  a pick slides on Slide and draws nothing on Show or under Reduce
  Motion (`SpaceCueSeamTests` ▸ `barDoorsOpenTheScope`). A live read the slide adds is pinned
  inert in both `makeTestCore` twins (`SpaceSlideSeamTests` ▸
  `bothTwinsPinTheReads`). The product ruling is
  `docs/design-decisions.md` ▸ *A Space switch slides, shows the
  Space, or neither*.
- **A screen-sized panel is on screen only while it draws
  (#3944).** Order it in as its play starts and out as the play
  ends, through the overlay's `present` and `dismiss`: macOS's
  window-sharing picker picks an empty panel left over the windows
  instead of the window below it (`SpaceSlideBurstTests` and
  `BriefPocketPanelGlassTests` ▸ `panelLeavesWithThePlay`; a new
  overlay's is review's). One that must stand takes the plate's
  child-window shape ([borders.md](borders.md)). A ring is window-sized and goes dormant
  instead, which is [borders.md](borders.md)'s.
- **Pocketing's motion is DRAWN too, and its window moves once
  (#2680).** `BriefPocketOverlay` draws the brief pocket and the
  app-icon plate that flies to it over the windows; the window
  parks in the pass that pockets it,
  and a take-out's one write waits in `FrameApplier`'s hold until
  the plate lands (`BriefPocketTests` ▸ `pocketingPlays`,
  `takeOutPlaysAndHolds`), and its ring waits with it through the
  state-change hold. Never bring back a slide of the real window to
  its park. When a pocket press raises is the timeline's
  `handOff`, and its obligations are
  [state-and-layout-pocket.md](state-and-layout-pocket.md)'s (#2703, #2845).
  **A panel whose plate wears the Fill on glass under *Tint
  KiwiHub and plates* is an `ActiveGlassPanel`, its
  `wearsActiveLook` set from that tint on every play, and never
  from a Fill worn over the material** — the slide's and the
  flying plate's alike, never a plain `NSPanel`, which draws the plate without the
  key-window rim (#2569, `SpaceSlidePlateAppearanceTests`,
  `BriefPocketPanelGlassTests`, `FrostPlateTests`; a plate's
  material where no glass draws is `FrostPlate.make`'s, which is
  [bars-glass-tint.md](bars-glass-tint.md)'s; the mechanism is
  [os-private-apis.md](os-private-apis.md)'s). The switch follows
  the plate: glass added to anything else in that panel argues its
  own look.
  Its Reduce Motion read is pinned on in both `makeTestCore` twins
  (`SpaceSlideSeamTests` ▸ `bothTwinsPinTheReads`), so no other
  suite plays; a suite that unpins it pins the panel and frame
  clock itself, as `BriefPocketTests` does.
- Env levers for device QA of this subsystem are **listed and
  explained in [tests.md](tests.md)**, which owns that table.
  Named here only because that file is scoped to `Tests/**` and
  so will not load while you are editing this directory. One
  thing from it is repeated because it changes what you are
  looking at rather than merely adding output:
  **`KIWIDESK_NO_WS_TRACKING` kills a production fast path**,
  forcing the overlays onto their AX fallback for the whole run
  (#596). `KIWIDESK_STRAND_LOG` is inert by comparison — it only
  logs (#47).
- **A drag, scroll gesture or hold-glide step is user motion
  (#804)**, and the motion gate reads mouse quiet and buttons
  through seams `makeTestCore` pins — state-and-layout-passes.md ▸
  Window motion says whose it is.
- **Trackpad gestures read fingers through ONE reader,
  `TouchReader`, reached only through `MouseTracker.trackpad`
  (#1873).** MultitouchSupport delivers every frame with no
  permission (probed 2026-10-31, macOS 27) and swallows nothing.
  Six obligations:
  - **Resolve the bindings in ONE home, `KiwiCore.applyScrollGestures`,
    the one caller of `TouchGestures.resolve`**, which hands it the
    trackpad's bindings from `applyGestures`; the config load's
    `resetInputs` is the one deferred writer, configured at the
    load's tail. Nothing scans for a second caller, so it is
    review's.
  - **No touch binding, no reader.** `TouchGestures` starts the
    reader only while the core runs and a bound input is one the
    touch router fires (`GestureInput.isFired`); the live
    factory is pinned inert in both `makeTestCore` twins, with
    the trackpad-preference read (`TouchReaderSeamTests`,
    `TouchGesturesTests` ▸ `unfiredStartsNoReader`).
  - **The decision is the pure `TrackpadGestureRouter`'s, on the
    framework's thread**, fed a Sendable `TouchFrame`; the main
    actor hears only a recognized tap or swipe, and a swipe is one
    discrete step per touch, never a pan (#1656;
    `TrackpadGestureRouterTests`).
  - **A gesture macOS answers and the pointer tap cannot take
    stands down**, read through `TrackpadSystemGestures`: the Look
    up tap, an app's swipe between pages and three-finger drag. A
    swipe axis set to the Dock's gesture owns nothing, since the
    tap takes its stream (owner, 2026-11-14); an unread preference
    owns nothing, so the binding stays live (`TouchGesturesTests` ▸
    `systemOwnedStandsDown`, `systemPrefsParse`).
  - **Consuming a pinch, spread, rotation or swipe is `PointerTap`'s
    `.gestures` consumer, never a tap of its own and never this
    reader**, which cannot swallow. Its mask is CG types 29 and 30,
    measured at `PostEvent` like the grab's (#1873, 2026-11-14;
    `PointerTapGestureTests` ▸ `maskIsGestureOnly`). **A swallow of
    type 30, the Dock's stream, takes only a whole stream decided at
    its phase-1 begin**, never part of one
    (`PointerTapGestureTests` ▸ `dockStreamIsWhole`), and the
    callback stays off the main actor and cheap. A swipe slot
    claims its axis only while the reader that fires it runs, for
    the finger count `TouchFingerCount` reads, or for any bound
    count with no reading (`PointerTapSwipeTests`, `TouchGesturesTests` ▸
    `swipeClaimFollowsTheReader`). **Consuming never takes an
    unmodified gesture**: every consumed input `needsModifier`, and
    `GestureEventSettings` drops an empty chord whatever a file
    holds (`PointerTapSwipeTests` ▸ `emptyChordNeverClaims`).
    It takes the chords it swallows through the one
    `TouchGestures.onGestureEventChords`, wired once in
    `wireGestures`, which hands empty settings while no such input
    is bound or the core is stopped, so no binding arms no mask;
    the pure `PointerTapRouter+Gestures` decides on the tap's
    thread, swallowing a magnification or rotation from its begin
    to its end, and hands each step back through
    `TouchGestures.receive` — a pinch or spread as
    `.gesture(input)`, a rotation as
    `TrackpadGestureEvent.Kind.rotation(clockwise:)`, never
    `.gesture(.rotate)` — so the
    exact-modifier match and the handler stay one
    (`PointerGestureWiringTests`, `TouchGesturesTests` ▸
    `gestureEventChordsReachTheDoor`). It reads the private event
    fields `GestureEventSample` names, whose fallback is that
    nothing matches and every gesture passes. Force Click is unmeasured
    and stays out of the mask.
    Residue: the reader takes the devices connected when it is
    built, and is rebuilt only at a resolve that needs it and at
    the session's return (`rearm`); a trackpad paired mid-session
    waits for one of those. Neither path is measured on a device.
  - **Read the finger travel only through `MouseTracker.trackpad`
    (`TouchGestures.travel`, nil while no reader runs), and let
    the reader be its one writer**, feeding `TouchTravel` under
    its lock on the framework's thread (#1873 ▸ Ruling
    2026-11-16; `TouchTravelTests` for the sum). A long swipe
    never starts the reader: where none runs, the meter counts
    points (the meter bullet under the scroll tap, above). The
    pad size that scales the sum comes from
    `MTDeviceGetSensorSurfaceDimensions`, which is optional: keep
    it out of `MultitouchSupport.isAvailable`, so a missing
    symbol costs the reading alone and never the taps and
    swipes. Nothing pins the door or the exclusion, so both are
    review's.
