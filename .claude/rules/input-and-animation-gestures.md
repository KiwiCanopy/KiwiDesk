---
paths:
  - "Sources/KiwiDeskCore/Events/Scroll*.swift"
  - "Sources/KiwiDeskCore/Events/Touch*.swift"
  - "Sources/KiwiDeskCore/Events/Trackpad*.swift"
  - "Sources/KiwiDeskCore/Events/Gesture*.swift"
  - "Sources/KiwiDeskCore/Events/HostNaturalScrolling*.swift"
  - "Sources/KiwiDeskCore/Events/MouseTracker*.swift"
  - "Sources/KiwiDeskCore/Events/PointerTap*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+Gestures.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollGestureSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GestureRunner*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollPan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RowPan.swift"
  - "Sources/KiwiDeskCore/Tiling/RowPan.swift"
  - "Sources/KiwiDeskCore/Layouts/ScrollPan*.swift"
  - "Sources/KiwiDeskCore/Config/GestureInput*.swift"
  - "Sources/KiwiDeskCore/Config/ScrollGestureConfig*.swift"
---

# Input: scroll and trackpad gestures

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **Scroll gestures take the ONE active scroll-wheel tap,
  `ScrollGestureTap`, reached only through `MouseTracker.scroll`
  (#1656, #1519).** Its creation asks macOS for the
  Accessibility-class `PostEvent` service alone, never
  `ListenEvent` (tccd log, device build, 2026-09-28). Its
  obligations are the bullets immediately below:
  - **One tap, scroll-only.** A mask widened past `.scrollWheel`
    asks macOS for more than the gesture needs; the other taps are
    the keyboard tap
    ([input-and-animation-keyboard.md](input-and-animation-keyboard.md))
    and the pointer tap
    ([input-and-animation-pointer.md](input-and-animation-pointer.md))
    (`ScrollTapSeamTests`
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
  - **A swipe on a Scrolling row that can move takes no step: it
    goes through `handleRowPan`, whose lift focuses one window**
    (#4515, `RowPanTests`). Where it lands and what it raises is
    the pure `ScrollPan`'s, and a push off the row's end is
    `navigate`'s, so the float tier, the wrap and the bump stay the
    keys'. A row that cannot move, and a wheel, step. A pan takes no
    step, so its axis and speed are `ScrollFingerTravel`'s, not the
    meter's.
  - **The fingers' lift is `.lifted`, told at once; `.ended` waits
    for the momentum, and one with no `.lifted` before it is an
    interruption** (#4515, `ScrollGestureLiftTests`). A consumer
    that resets on a kind other than `.changed` names `.lifted`
    first, or a lift reads as a new touch. A path that can lose the
    lift ends the gesture itself: resting fingers send nothing, so
    no timeout finds it.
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
