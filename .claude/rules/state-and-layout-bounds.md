---
paths:
  - "Sources/KiwiDeskCore/Tiling/TilingEngine.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings.swift"
  - "Sources/KiwiDeskCore/Tiling/GeometryUtils.swift"
  - "Sources/KiwiDeskCore/Tiling/DrawnMenuBars.swift"
  - "Sources/KiwiDeskCore/Tiling/FloatPlacement.swift"
  - "Sources/KiwiDeskCore/Tiling/FloatSize.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+LayoutBounds.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+PlacedFrames.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SpaceDesk.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+MonocleShown.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Retile.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Retile.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Maximized.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Areas.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Shelf.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+MinWindowSize.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Resolution.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+SpaceResolved.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Coding.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+PocketRest.swift"
  - "Sources/KiwiDeskCore/Layouts/MinSize.swift"
  - "Sources/KiwiDeskCore/Layouts/MinWindowSizes.swift"
  - "Sources/KiwiDeskCore/Layouts/*Override.swift"
  - "Sources/KiwiDeskCore/Layouts/Gap*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutContext*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutParams.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutSystem.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutAppBar*.swift"
  - "Sources/KiwiDeskCore/Models/MaximizeLength.swift"
  - "Sources/KiwiDeskCore/Models/MaximizeSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookCard*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenEdges.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MinSizeFit.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MaximizeRegion.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LayoutPicker.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenAreas.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MinWindowSize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+GapCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MaximizeShape.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MaximizeOverride.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeLimits.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloorHeal.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+SpaceOverrideReset.swift"
  - "Sources/KiwiDeskCore/Layouts/StackParams.swift"
  - "Sources/KiwiDeskCore/Layouts/TrackParams.swift"
  - "Sources/KiwiDeskCore/Layouts/GridParams.swift"
  - "Sources/KiwiDeskCore/Layouts/MonocleParams.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBar.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RatioWriters.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeScrollSlot.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+TrackCapacity.swift"
---

# Usable bounds, spans, gaps and minimum size

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A screen's usable area is read through
  `GeometryUtils.visibleFrame(of:)`** (or its flipped
  `axVisibleFrame`), never a bare `NSScreen.visibleFrame` (#1386).
  That member is AppKit's cache, refreshed only alongside
  `didChangeScreenParameters`, which macOS skips on some menu-bar
  auto-hide toggles — a bare read then keeps the hidden bar's top
  and puts what it places under the menu bar. The derivation
  clears the bar the WindowServer draws (`DrawnMenuBars`).
  `VisibleFrameReadCensusTests` reds an unrouted member read in
  `KiwiDeskCore`; its `allowed` map is the exemption list.
  The answer is kept only between `keepUsableAreas()` and its close,
  which `KiwiCore.retile` opens for its own synchronous turn
  (`UsableAreaReadTests`, `UsableAreaKeepSeamTests` ▸
  `onlyTheRetileOpens`): never open it across an `await` or a stored closure.
  A new stored input of the derivation calls `forgetUsableAreas()` as
  it is set, as `DrawnMenuBars.bottoms` does.
- A layout **span** reads one hook further in than `visibleBounds`
  ([state-and-layout.md](state-and-layout.md)):
  `TilingEngine.layoutBounds(on:for:)` (#537), which reserves the
  KiwiShelf strip where a bar draws in that Space's layout or the
  pocket rests (#293, #1517, #1731, #2784; the reservation per
  edge is bars-edges.md's) so a resize divides its
  delta by the region the layout filled, not the whole display. Routing
  through `visibleBounds` and then dividing by the display
  passes `VisibleBoundsRoutingTests` and is still the bug —
  `LayoutBoundsRoutingTests` is the second net, and its
  `allowed` map is likewise the exemption list. The exception is
  a rect used as a *containment box* for a window the layout does
  not place: no span, no midpoint, and the painted-strip clamp
  (#242) owns its relationship to a bar. Which files qualify
  lives in that map, not here.
- **`layoutInput` and every frame read leave the engine as they
  found it (#4001).** What a pass draws is filed by the pass
  alone: `placedFrames(state:recording:)` with `recording: true`
  is the retile's own call; Monocle's shown member is filed only
  through `recordMonocleShown`, from that branch and from
  `KiwiCore.retile`'s gate-held branch, so a held pass files the
  focus before a float can take the anchor; and a new filing site
  is a pass, never a read (`MonocleParkShownMemberHoldTests`). The
  exception is `settleAsRetiled`, which runs under `onProbe` alone,
  and `onProbe` puts the member back (#4528, `OverviewPreviewTests`).
- **A what-if placement hands its settings through, never swaps
  `tiler.settings` (#3719).** `layoutInput`, `layoutBounds(on:for:)`
  and `shelfInput` take an optional `settings:` that
  `placedFrames(of:on:state:settings:)` threads, so the look
  picker's card places the desk wearing a look; a settings read
  added anywhere under that pass takes the value handed in, never
  `self.settings`, or every card silently shows the live look.
  Swapping the live value fires its `didSet` hooks, which re-split
  the screens and set the wallpaper (`LookCardDeskTests`; a new
  live read under the pass is review's, since nothing scans for
  one). The card's shelf pass is the same kind (#3777): the bar
  host, the area's shelf settings and the marks' colours take the
  card's `settings` (`barHost(for:settings:)`,
  `shelfSettings(on:wearing:)`, `stateMarkColors(in:)`;
  `LookCardShelfTests` ▸ `threadsTheLayoutStyle` holds the bar
  host, the other two are review's).
- **A per-space override never carries `appBar`.** The shelf's
  reservation is answered per layout MODE and per screen
  (`shelfEdges(in:on:)`, #1948), and
  the App Bar a Space draws is its mode's; a per-space `appBar`
  would draw a bar where the reservation left the windows, or
  reserve a strip nothing draws on. `MonocleOverrideTests` and
  `ScrollingOverrideTests` list `appBar` in `notOverridable`, so
  their parity check reds an override that gains it until the
  entry leaves that list too; taking it out is the one edit that
  unlocks the move, and it owes a per-space reservation first.
- **Every read of the minimum window size goes through the one
  resolver, `TilingSettings.minWindowSize(for:in:)` (#2237)**, and
  a read for one window through `KiwiCore.minWindowSize(of:)`,
  which hands every window `EffectiveFloat.applies` to Floating's
  floor, so one window has one floor. Never read the stored
  `minWindowSizes` beside a call site: the value is per layout, so
  a raw read answers for no layout and disagrees with the one the
  layout draws. `MinWindowSizeReadCensusTests` reds an unrouted
  read, and its `allowed` map is the exemption list; a Space's
  own value outranking the layout's is `MinWindowSizeOverrideTests`'
  (#2422). Hand the
  resolver the Space the floor is asked for, and nil only where
  none exists (the quit grid, a preview of a layout's own value):
  the Space argument is where #2422's per-Space level
  (`minWindowSizeOverride`) outranks the layout's, so a consumer
  handing nil for a Space it has drops that Space's own value. A
  new `LayoutMode` gets a floor in
  `MinWindowSizes` or an `exempt` entry with its reason
  (`MinWindowSizesParityTests`); the argument is
  `docs/design-decisions.md` ▸ *Minimum window size: per layout,
  one per window*.
- **A Maximize length resolves against a screen, and back, only in
  `TilingEngine.maximizedBounds` (#3460)**, against the fill's own
  region — `visibleBounds`, since a Maximize hides the bars and
  takes no gaps, so `layoutBounds` is the wrong region. A reader
  outside the press — a Settings readout, an overflow line, a unit
  flip — takes `KiwiCore.maximizeRegion(on:)`, whose
  `MaximizeRegion` reads the screen through that hook and answers
  through that function, never arithmetic over a screen frame of
  its own (`MaximizeLengthResolutionSeamTests`,
  `MaximizeLengthFillTests`). A clamp of a typed or parsed value to
  its own range is not a resolution.
- Whatever lays out or draws gaps reads `TilingSettings.gaps(for:)`,
  never the stored `gapsGlobal`, `gapsOverride` or `gapSetting(for:)`,
  whose numbers are stale while a gap follows the border (#4608,
  `GapFollowGroupTests` ▸ `coreReadsTheResult`,
  `surfacesReadTheResult`).
- A new key in the `gap` group owes a look ruling (#1739), as a
  bar field does — the obligation is
  [bars-fields.md](bars-fields.md)'s, and
  `LookKeysCensusTests` reds an unruled key.
