---
paths:
  - "Sources/KiwiDeskCore/Events/MouseTracker*.swift"
  - "Sources/KiwiDeskCore/Events/Pointer*.swift"
  - "Sources/KiwiDeskCore/Events/OwnWindowTiling*.swift"
  - "Sources/KiwiDeskCore/Events/KiwiEvent*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+ModifierGrab*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+LateFlick*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCrossingCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragOverlay*.swift"
  - "Sources/KiwiDeskCore/Tiling/MouseResize*.swift"
  - "Sources/KiwiDeskCore/Tiling/ModifierGrabGeometry*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+ClickProvenance*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Vision*.swift"
---

# Input: the pointer tap, hover focus and own-window presses

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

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
    echoes stay out of the coordinator until a drop that waits
    has settled, since they read as our own animation — every echo arm
    asks the one `modifierGrabTakesEcho(of:)` first
    (`modifierGrabOwns`, `ModifierGrabWiringTests` ▸
    `echoesAreLeftOut`, `lateEchoIsLeftOut`). **A move drops at its
    release, through `DragCoordinator.drop`, and only the grab may
    take that door**: it saw the release and wrote the frame, while a
    hand drag's moves trail its release. Everything else keeps the
    settle: a resize and a move that left its screen, both judged by
    the size the app took, an end that is no release (a stop, a
    config load), and a grab that moved nothing
    (`ModifierGrabDropTests`). A reader on the drop path asks
    `drag.cursor` and `drag.dropFrame`, never `cursorLocation` or the
    app, which have moved on or lag (`DragDropReaderCensusTests`).
    **A move sends
    its position alone between a whole first frame and a whole
    last one, and whole frames once it has left its screen**, whose
    size macOS may clamp on the way (`ModifierGrabPositionTests`).
    **A grab's frames are latest-wins per
    window; never one queued set per pointer event** (#3266): the
    grab's every `applyFrame` passes `latestWins`, and every write
    to the window without it, instant or spring, retires a waiting
    grab frame at its entry point; a glide write merges instead
    (#3997)
    (`ModifierGrabLatestWinsTests`). A grab in flight reads as a
    held button
    through `MouseTracker.leftButtonHeld` and `anyButtonHeld`, so a
    later consumer that must act during a grab's stream — #2764's
    crossing routes it — never stands down on those reads.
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
  [accessibility-observers.md](accessibility-observers.md)'s, because it constrains
  a file under `AX/` that this rule's `paths:` do not reach.
- **A drag marker orders itself again only where nobody reports the
  restack.** `DragOverlay` skips an unchanged marker while its `watch`
  says the WindowServer delivers the dragged window's reorders, and
  `restack(beneath:)` answers each one; without that stream every drag
  event orders it, or a window raised mid-drag buries it. A panel of
  our own ordered beneath that window raises no such report: the ring
  and KiwiVision passes end in `restackShown()`, and a new one that
  orders there owes the same. What a
  marker draws from, resolved, joins `DragOverlay.Drawn`, or a change to it stays
  undrawn until the slot changes (`DragMarkerOrderTests`).
