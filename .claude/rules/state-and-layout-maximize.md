---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+Maximize*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionMaximize.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HoverFocus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketPlace.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Maximized.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+VisionFill.swift"
  - "Sources/KiwiDeskCore/Models/Maximize*.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Maximized.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+PlacedFrames.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+MaximizeWindows.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Maximize*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeFloating.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatMove.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MonocleCommands.swift"
  - "Sources/KiwiDeskCore/Layouts/Monocle*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+RunRest.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusRetile.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResetLayoutSizing.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LayoutCommands.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Models/Space+*.swift"
  - "Sources/KiwiDeskCore/Models/SpaceArrangement.swift"
  - "Sources/KiwiDeskCore/Layouts/Space+StackZones.swift"
  - "Sources/KiwiDeskCore/Layouts/TrackLayout+SpaceState.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Vision.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatSize.swift"
---

# Maximize

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **Whether a window is maximized is read through the one
  `StateCoordinator.maximizedWindow(of:)` (#2448)**, never the
  stored `Space.maximized`, which outlives the focus that ended it
  until `retireEndedMaximize` runs; a raw spelling outside the
  register reds `MaximizedReaderCensusTests`, whose `allowed` map
  is the one copy of who may. **KiwiVision's fill (#3064) is the
  verdict's second half, derived in `StateCoordinator+VisionFill`
  and never written to `Space`**: what it asks is
  `StateCoordinator.visionFill`, and a door that changes
  KiwiVision's look calls the one `KiwiCore.refillVision`, as
  `retile()` does at its head; a reader that means the hand
  toggle alone — its press, its retire, its follow — asks
  `handMaximizedWindow(of:)`, and every other reader takes the
  verdict (`KiwiVisionMaximizeTests`). The fill cannot end, so a
  door that ends a hand Maximize states its answer for the fill:
  `resize` and a press of the filled shape refuse through the one
  `refuseVisionFilled` and a mouse resize snaps back through it
  in `handleDragEnd`, while an order write, a mode write,
  `reset_layout_sizing` and a drag that moves proceed and the fill
  follows the focus. A new mouse or gesture path to the
  `writeCapped*` writers owes the same refusal. The fill stands on
  `workspaces.activeSpace` alone, its shape resolved for that
  Space's screen, so a path that changes the active Space and reads
  the shape before its own retile calls
  `refillVision(retiling: false)` first. A check that compares
  where windows land before and after a focus — hover focus's
  #1869 stand-down — judges the copy
  `StateCoordinator.droppingFocusFollowers(on:)` returns, so a
  maximize that follows focus (`maximizeFollowsFocus(on:)`, the
  predicate `focusRetiles` reads too) never stands it down, while
  a hand Maximize that ends on focus still does (#3177,
  `HoverFocusVisionFillTests`, which also holds the copy to the
  predicate); a new maximize kind that follows focus joins both. A float fill
  (#3036) widens both float stand-downs together —
  `maximizedTiled` and `visionFilledWindow` — and
  `retileEndingMaximize`'s spring promise with them. **What it fills is read through
  `StateCoordinator.maximizedShape(of:)`, and the window and its
  shape are ONE value, `Space.maximized: Maximize?` (#3062, #3063)**,
  so an ender's `maximized = nil` clears both and a re-point or a
  re-key moves `.window` alone; never a field of the Maximize kept
  beside it on `Space`. **A following Maximize (#3063) re-points
  in `retireEndedMaximize` alone**, onto the tiled rival the
  verdict names, and only while its window is still tiled; its
  `follows` is stamped at the make and never read from settings
  after, and `focusRetiles` answers true while one stands
  (`MaximizeFollowTests`). A full follow on Monocle is drawn whole
  in `layoutInput` alone (`StateCoordinator.monocleFollowFills`),
  not through `layoutBounds(on:for:)`, whose other readers either end
  the Maximize first (the resize writers) or stand down under it (the
  shelf, the App Bar); a new reader that neither does takes it. A
  whole share is a full Maximize (`MaximizeShape.init`), so "fills
  its screen" is `axis == nil` alone. A press reads the share and
  anchor table through the one `KiwiCore.maximizeShape(from:for:)`,
  for the shape of the screen the fill draws on
  (`maximizeScreenShape(of:)`, `TilingEngine.screen(for:in:)`'s rule),
  so a per-Space layer joins that body rather than a call site. Lay the fill over the ISSUED frames
  alone (`TilingEngine.fillingMaximized` inside
  `visibleFrames(placed: true)`), never the slots, so every slot
  reader keeps the row. **A float's Maximize (#3036) holds a
  return record, `maximizedFloatReturn`, and its frame comes back
  only through the one `payMaximizedFloatReturns`** — the tail of
  `retile()`, or a float verb ending it first through
  `endMaximizeBeforeFloatVerb` — save a pocket put-back, which
  files the frame for its take-out instead; both read it through
  the one `returnFrame(_:of:)` (#3385) — so an ender clears the flag and
  writes no frame of its own; a new verb moving a float's frame
  takes that door ahead of its base read and steps from the frame
  it returns, and an entry asking whether a return is owed asks
  `owedMaximizedFloatReturns()` — both review's, since nothing
  scans for them (`MaximizeFloatTests` drives the verbs that
  exist). The record's presence is part of the verdict: a float's
  Maximize stands only while it holds one and a tile's only while
  it holds none, so a new writer of the record changes what is
  maximized, and which plane one stands on is read through
  `maximizedFloat(of:)`, never re-derived beside it. A Height or
  Width press on a tiled member of a Monocle Space is refused at
  the press (#3090), and a further door writing an axis Maximize
  asks the same `monocleRefuses` (`MaximizeShareSpaceTests` ▸
  `monocleRefusesTiles`, `monocleKeepsFloats`).
  **A write that rearranges a Space ends its
  maximize AT the write** — every order write through the one
  `Space.endMaximize`, the mode write, `resize`,
  `reset_layout_sizing` — so a refused
  verb ends nothing (`MaximizeWindowEndTests` ▸ `refusedSwapKeeps`);
  a new rearranging write calls it the same way, which is review's.
  A Desktop departure keeps ONE copy: `Space.maximized` goes on
  naming the departed window, `retireEndedMaximize` spares it
  through `awaitsMaximizedReturn`, and a close or a minimize ends it
  in its own fold, so every ender reaches a departed maximize too
  (`MaximizeWindowEndTests` ▸ `desktopReturnKeeps`,
  `enderReachesDeparted`). **A traveler's flag sits on the Space it
  renders on, naming no member there (#3035)**: a new writer or
  ender of the flag reaches that Space rather than the window's
  home, the home-keyed close and minimize folds leaving it to the
  retire at the head of `retile()` (`MaximizeStickyWindowTests`).
  **Monocle's "Maximize windows" (#2976) never writes
  `Space.maximized`**: every member's full frame is settled in the
  layout input — gaps through the one `TilingSettings.layoutGaps(for:)`
  inside `context`, bounds from the bars' Hidden reading
  ([bars-visibility.md](bars-visibility.md)) — so no fill pass and no ender reach it, and a
  focus step stays a raise (#2099); whether chrome steps aside is
  [borders.md](borders.md)'s (`MonocleMaximizeLayoutTests`).
