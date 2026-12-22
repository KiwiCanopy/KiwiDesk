---
paths:
  - "Sources/KiwiDeskCore/Tiling/FrameApplier*.swift"
  - "Sources/KiwiDeskCore/Tiling/EdgeBandWrite*.swift"
  - "Sources/KiwiDeskCore/Tiling/SizeLedWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/StashDepartures.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Issue.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Stash*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Echo.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FixedSize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeFloating.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/MotionGate.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameWriter.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+FrameDoor.swift"
---

# Writing frames to other apps

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A layout frame reaches another app inside an
  `AXEnhancedUserInterface` hold, and an instant one owes its own
  settle (#2187).** Route a frame with no animation through the
  instant set, never `animate`'s no-animation write, which holds
  nothing — Reduce Motion is the instance
  (`ReduceMotionInstantWriteTests` ▸ `animatedFrameHoldsEUI`). A
  write path that lands a layout ask instantly takes the #677
  settle probe from `applyFrame`'s returned verdict, never a copy
  of its branch, through `onInstantLayoutAsk` after `recordAsk`;
  a re-issuing pass owes none, and neither does a pass inside
  `MotionGate.exemptingSwitch`, so a new caller of that scope
  forgoes the probe on purpose (`ReduceMotionInstantWriteTests` ▸
  `instantAskOwesTheProbe`, `SizeBoundGateNeedleTests` ▸
  `instantAskProbeIsWired`). An instant set onto another screen
  writes its frame again after `crossScreenResendDelay`, since an
  easing app clamps the first to the screen it left; a newer write
  cancels it, a park or an unpark owes none, and a new hold that
  must stop it joins `FrameApplier.resendStandsDown`, wired once in
  `TilingEngine`'s init (`ReduceMotionInstantWriteTests` ▸
  `newerWriteCancelsTheResend`, `unparkOwesNoResend`,
  `parkOwesNoResend`, `dragStandsTheResendDown`). A write the
  Space slide's hold stages owes none either: it lands once, at the
  slide's landing (#2524, `FrameApplierHeldTests` ▸
  `heldSetOwesNoResend`).
- **Route an applier write with a size through
  `EdgeBandWrite.write`, never `writer.setFrame` (#2894)**, or
  through `SizeLedWrite`'s `Lead.write` for a floating keyboard
  resize, which lifts through `EdgeBandWrite.lift` (#2981,
  `EdgeBandWriteSeamTests` ▸ `sizeLedTakesTheLift`). `EdgeBandWrite`
  moves a window ending near a screen's bottom or right edge
  clear of it before sizing it, which macOS would otherwise
  refuse; its docstring carries
  the measurement. A window with no room to move is sized clear
  first instead, so a new way for a lift to give up owes that size
  (#4224, `EdgeBandFullExtentTests` ▸ `fullExtentShrinkLands`). Pass
  `landing: false` for a spring's mid-flight frame, or its tail
  redraws the window per frame (`EdgeBandFullExtentTests` ▸
  `onlyTheLandingFrameIsSizedAhead`), and for no instant step, since
  any may be the last. An echo can be read back between any two of
  those steps, so an ask ending in a band records it
  (`SizeBoundLearner.Ask.endsInBand`) and only a settled read
  answers it: never tell our own steps apart by their geometry
  (`EdgeBandEchoTests`). Lift
  only an edge `EdgeBandWrite.bands` names
  (#2966, `EdgeBandGateTests`); its docstring carries where a band
  is measured and where it is not. A lift that runs where nothing
  refuses is a visible jump per press. A band answers for the frame
  it was asked with, at enqueue; anything read from the window's
  current frame is decided on its queue. The screens it reads come
  from `TilingEngine.allScreenFrames`, never a live read in the
  applier, and the setting through `FrameApplier.separateSpaces`.
  Whether a write shrinks the window is the window's own frame,
  read on its queue for every sized write ending near an edge
  with a band — never a record of what was asked or echoed, which an
  app's own resize or a spring's overshoot leaves behind. A merge
  over a waiting write keeps its band through the one
  `EdgeBandWrite.mergedBand`, held and queued alike
  (`EdgeBandWriteSeamTests` ▸ `mergesTakeTheOneRule`).
  `EdgeBandWriteTests` ▸ `applierWritesThroughTheBand` drives the
  three doors, `unaskedGrowIsLifted` the window's answer,
  `EdgeBandRightEdgeTests` ▸ `rightEdgeShrinkLands` the right
  edge, and
  `EdgeBandWriteSeamTests` ▸
  `appliersTakeTheBand` reds a `FrameApplier` file spelling the
  writer's frame call. The quit gather's direct
  `WindowControl.setFrame` is the one ruled exception: nothing
  learns from a frame written at quit.
- **A floating keyboard resize's origin follows the app's answer to
  its size (#2981, `SizeLedWriteTests`, `SizeLedResizeWiringTests`)**:
  its frames reach `TilingEngine.applyFrame` with `sizeLedFrom`, and
  `SizeLedWrite` judges each one on the app's queue. Keep it per
  write: a stored verdict about a window is what that issue's rejected
  branch was (`docs/design-decisions.md` ▸ *A floating keyboard resize
  is symmetric*). A window macOS says cannot be sized is
  reported by that write and kept nowhere; only that statement ends a
  refused ask, never a short answer, which a cell grid or a late app
  also gives, and a report at or below `cuedThrough` draws nothing
  (#2994, `FixedSizeWindowWiringTests`). A report sounds through
  `soundRefusal`'s gate, never a second speaker
  (`RefusalCueSeamTests`).
  A new keyboard path takes `sizeLedFrom`, which is
  review's, since the parameter defaults to nil. A reader asking
  where a press left the window asks `SizeLedWrite.origin` too, as
  the #2973 judge does, not the press's base and target alone.
- **A re-issuing pass forces only the parks a departure owes
  (#1508)**, or every switch re-parks every hidden window — the
  per-switch cost `get_work_counters` measures as
  `parks_issued`. A new reason to force a park records it in
  `StashDepartures` rather than passing a Bool beside a call
  site; that ledger owes a departure the next two forcing
  passes, whichever they are, which is what keeps a settle
  re-sending a park a slow app dropped. Every other hidden
  window takes the "already parked" check, and that check asks
  the last frame SENT as well as the state frame, so a window
  whose unanswered ask is not the corner is never read as
  parked — the net for a departure the ledger cannot name (a
  verb's move into a hidden Space, a renumbered held Space). A
  reader of "the last frame we sent" takes
  `TilingEngine.commandedFrame(of:)`, never the instant ledger
  and the animation target spelled in its own order
  (`CommandedFrameSeamTests`), and "at the corner" is read
  through `parked(_:at:)`, which `looksStashed` asks per corner.
  Accepted residue: a self-echo clears the instant target
  whatever frame it carries, so a late echo of an earlier park
  can vouch for a corner the window has left until the next
  pass that moves it (`StashOutgoingOnlyTests`).
- **Every frame-queue dispatch joins the in-flight count**
  (#4139): `inFlight.begin(id)` at dispatch, `defer {
  inFlight.end(id) }` inside the block, so the settle probe never
  reads past a write the app has not yet performed. Count blocks,
  not writes; the EUI toggle's block writes no frame and stays out
  (`FramesInFlightCensusTests`, `FramesInFlightTests`).
