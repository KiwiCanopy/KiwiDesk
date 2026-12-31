---
paths:
  - "Sources/KiwiDeskCore/Bar/LiquidGlassGate.swift"
  - "Sources/KiwiDeskCore/Bar/GlassHosting.swift"
  - "Sources/KiwiDeskCore/Bar/GlassPlate.swift"
  - "Sources/KiwiDeskCore/Bar/GlassTint.swift"
  - "Sources/KiwiDeskCore/Bar/GlassActiveAppearance.swift"
  - "Sources/KiwiDeskCore/Bar/FrostPlate.swift"
  - "Sources/KiwiDeskCore/Bar/SwitchPlateView.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Render.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekPanel.swift"
  - "Sources/KiwiDeskCore/Tiling/DragOverlay.swift"
  - "Sources/KiwiDeskCore/Tiling/DragMarkerView.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragMove.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  - "Sources/KiwiDeskCore/Borders/StickyMarkPlate+Glass.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfPlateView.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfChipView.swift"
  - "Sources/KiwiDeskCore/Animation/SpaceSlideOverlay.swift"
  - "Sources/KiwiDeskCore/Animation/SpaceSlideOverlay+Plates.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide.swift"
---

# Reduce transparency stands glass down

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Reduce transparency stands the shelf plate down in
  `ShelfManager.relayout`**, which hands the overlay the gated
  shelf from one `LiquidGlassGate.rendered` call and reads the
  stored one nowhere beside it (`ShelfPlateGlassGateTests` ▸
  `shelfPlateTakesTheGate`). The plate reaches no
  `GlassHosting.resolve(`, so the derived roster in the
  Reduce-transparency obligation below cannot see it — this suite
  holds its gate. **Every Core glass host names the suite that
  gates it** in `OverlayGlassGateTests` ▸ `everyGlassHostIsGated`,
  derived from `GlassPlate.make(` and `SwitchPlateView` callers —
  the one copy of who hosts glass, so a new host reds until it
  has a gate. The drag ghost and the sticky mark host
  glass the same way and take the same rule where each is
  rendered — the ghost through `DragMarkerView.render`, the
  mark through `updateStickyMarks`, which the flip re-runs — handing the gate the stored leaf once
  (`OverlayGlassGateTests` ▸ `overlaysTakeTheGate`,
  `OverlayGlassTests` ▸ `gateStandsDown`). Each stands down to its
  own off state: the mark's badge, see-through and never made
  opaque; the ghost's plate material, which wears the Fill at full
  alpha as the Space-switch plates do (`DragMarkerSurfaceTests` ▸
  `ghostStandsDownToTheMaterial`, `docs/design-decisions.md` ▸
  Reduce transparency).
- **Reduce transparency stands the glass down at the one
  render-time read, and never by moving the stored value**
  (#1374). `NSGlassEffectView` ignores the setting — measured
  2026-09-13, live and at creation — so each overlay's `render`
  resolves its stored style through `LiquidGlassGate.rendered`
  exactly once — glass off AND the Fill at full alpha, since the
  setting asks for opaque backgrounds — and every consumer
  downstream (`glassEnabled`, `hasBox`, `GlassHosting`, the
  plate painters) reads the copy; `GlassTint`'s AppKit painters
  refuse a colour beneath it as the net, while `GlassTint.paint`
  takes the SwiftUI caller's verdict and never reads the Mac's
  (`ColorsSceneTests` ▸ `machineSettingIsNotRead`). The observer
  that re-draws BOTH bars on the flip is wired in `start()` and
  retired in `stop()`, its token owned per core and never a static — a
  stopped core draws nothing, and the next core must not inherit
  the last one's observer. A new bar surface's render takes
  the same read — the roster is DERIVED Core-wide from every type
  reaching `GlassHosting.resolve(`, the one hosting decision —
  spelling its stored style nowhere but as the
  gate's argument, and a new reader of the OS flag in Core is a
  second gate free to disagree with the first
  (`ReduceTransparencySeamTests`: one home per tree, one read per
  render on a stored style read once, both bars in the handler,
  every glass fixture pinned; `ReduceTransparencyTests` holds the
  behaviour and the observer's delivery). Why the OFF shape rather
  than an opaque glass is `docs/design-decisions.md` ▸ Reduce
  transparency.
