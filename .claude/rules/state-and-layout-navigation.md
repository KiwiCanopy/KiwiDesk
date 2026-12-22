---
paths:
  - "Sources/KiwiDeskCore/Tiling/Navigation*.swift"
  - "Sources/KiwiDeskCore/Tiling/ScreenHop.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Focus*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Navigate*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NavigationTie.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+RunNavigate.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TrackNavigate.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Swap*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenFocus.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenHandoff.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollSpaceStep.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DeadEndCue.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+MouseWarp.swift"
  - "Sources/KiwiDeskCore/Layouts/OverlapStack.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutEngine.swift"
  - "Sources/KiwiDeskCore/Models/LayoutMode+Capabilities.swift"
---

# Cross-layout navigation

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

## Cross-layout logic must account for each layout's navigation model

Anything spanning all layouts — focus/swap navigation, overflow
handling, geometric neighbor search — must consider whether a
layout is *geometric* (a neighbor search over calculated slots) or
*array-order* (steps the flat array), and whether it can produce
an *overflow pile* (an `OverlapStack` cascade). The two models
need different handling (#172: exclude pile-mates from the
geometric candidate set vs skip their array indices; the shared
detector is `Navigation.pileMates`).

The authoritative map is the "Layout navigation & overflow models"
table in `docs/design-decisions.md` — a **new layout must add its
row** there.

**A question about what a layout does is an exhaustive switch
with no `default:`** (#4017), so a new layout must answer it to
compile; a call site never lists two or more modes, by `==` or by
a set's `contains`. Its home is `LayoutMode+Capabilities`, save
where the answer steers the code beside it:
`CellPlates.applies(to:)`
([state-and-layout-plates.md](state-and-layout-plates.md)),
`MouseResize.tradesWithNeighbors` and `MouseResize.stepsZone`. No
guard scans for a mode list, so that is review's.

A new navigation model, or a new caller of one, also threads a
KiwiVision lens's skip; the obligation is
[borders-vision.md](borders-vision.md)'s ▸ "A step KiwiDesk's own navigation
takes".

**A geometric step settles a tie through `navigationTie`
(#2619)**, the one home of "the last step for a focus, never for
a swap, then the first in order, nothing in a Floating Space": a
new caller of `Navigation.neighbor` or `Navigation.beside` hands
it that tie, or states `.none` with its reason as the float tier
does — the argument has no default, so the compiler asks
(`NavigationTieTests`, `NavigationTieCommandTests`,
`NavigationTieEdgeTests`).

**A focus key past its last window answers the focus-wrap setting
through `navigate` (#2493), never a layout's own reading of it.**
`navigate` resolves the mode once and hands an array-order step
only `wraps`, true under This screen alone, so a new array-order
layout wraps its own order on that flag and otherwise returns nil
at its end, a run's hidden windows included; a geometric layout
neither wraps nor crosses screens itself, leaving both to
`focusPastEdge`. A run's step stays `wrap: false`: its wrap is
decided after the geometric target, in `wrapThisScreen` through
`runWrapLanding`, which reaches the run's far end only where that
target lies in the run, so a wrap leaving the run keeps it (#2618,
`FocusWrapRunTests` ▸ `alongTheRunOutOfIt`). A geometric wrap and a hop's landing seed
`Navigation.neighbor` from `ScreenHop.entrySeed`, never a search of
their own, and the screens are tried in `ScreenHop.hopOrder`
(`FocusWrapTests`, `FocusWrapScreensTests`, `ScreenHopOrderTests`).
**A Space step past its screen's last Space answers the same
setting through `stepSpace` alone (#2592)**, read `withinScreen`,
never a reading of its own: it wraps round that screen's order,
never onto another screen, and under Off stops with the bump; a
new Space-step door calls `stepSpace` rather than spelling the
wrap (`SpaceWrapTests` ▸ `wrapsOnTheScreen`, `ScrollSpaceStepTests`
▸ `wrapsAtTheEnds`).
**A keyboard-made Space switch or follow that can move focus onto
another screen — `switchSpace`, `followSwitch`, `handFollowFocus`,
the AX focus follow's landing — hands the pointer over through
`warpForSwitch` (#2548)**, never `focusWindow`'s own warp, hover
focus excepted; a new such door joins them (`ScreenHandoffTests`,
`ScreenHandoffSeamTests` registers the known callers).
