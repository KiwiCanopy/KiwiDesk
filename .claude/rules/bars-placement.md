---
paths:
  - "Sources/KiwiDeskCore/Layouts/ShelfGeometry*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfArrangement*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfStrip.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfFrames.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarRun.swift"
  - "Sources/KiwiDesk/Settings/Components/DeskPicture/ShelfStripPreview.swift"
---

# Placing the bars along an edge

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Measure the strips of several edges through the one
  `ShelfGeometry.strips`, the Space Bar's edge first** — at a
  corner the earlier strip runs to the corner, less its end
  inset, and the later one stops at its reservation, so the Space
  Bar, which draws in every layout, never moves for an App Bar
  (`ShelfSplitGeometryTests` ▸ `cornerYields`, and ▸
  `splitIsTwoPlans` through the live plan).
- **Cut a strip's end inset in `ShelfGeometry.strip` alone, along
  its length, from the one `KiwiShelf.stripEndInset`** (#3723) —
  the outer margin, under every fit and style — so the plate, the
  runs, the pocket slot, the handles and the click strip move
  together; never inset the plate or a preview beside it, and
  never let the inset reach `ShelfReservation`, which carves the
  edge's own depth alone (`StripEndInsetTests` ▸
  `reservationUnchanged`, `StripEndInsetPlanTests` ▸
  `planStripIsInset`).
- **Place every bar along the edge through the one
  `ShelfArrangement`** — the live drivers through
  `KiwiCore.shelfPlans`, and the Settings preview and the
  alignment note by asking it too
  (`ShelfArrangement.spaceBarMoves`), never by arithmetic of
  their own: a picture that places the bars by hand can claim a
  placement the engine does not make (gui-conventions.md, #702). The same
  holds for the corner of a split pair: the preview gives it to
  the first of `barEdges(space:app:)`, as `ShelfGeometry.strips`
  does (`BarsPreviewCornerTests`). The Space
  Bar's front-app segment stands down on the same App Bar content
  the plan is built from. `ShelfArrangementTests` holds the rule,
  `ShelfDriverTests` ▸ `bothBarsShareTheStrip` the disjoint
  segments and ▸ `frontAppYieldsToTheAppBar` the stand-down; no
  suite scans the Settings tree for a hand placement, so the GUI
  callers are review's.
