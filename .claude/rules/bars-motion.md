---
paths:
  - "Sources/KiwiDeskCore/Bar/BarMotion*.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfGrow.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfUnfold.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Reveal.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Room.swift"
  - "Sources/KiwiDeskCore/Bar/*BoxGlass.swift"
---

# Bar motion and the reveal

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## The bars start motion in one home, and that home gates it

A bar animation is gated on Reduce Motion — save a member ruled in
`BarMotionSeamTests`' `ungated` map (below) — and `BarMotion` — its
file and the extensions split from it at the §2.1 ceiling, which
`BarMotionSeamTests.homes` lists and censuses alike — is where
every one of them lives (#1078). `Sources/KiwiDesk`'s gate
is spelled per call, in the argument, because a SwiftUI
animation carries one to name; an AppKit frame write does not
(`view.animator().frame = f` takes no animation argument at
all), so the bars take the other shape tests-guards.md sanctions — one
home, routed through the seam, applied exactly once.

Obligations:

- **A new bar surface animates through `BarMotion`**, never
  beside it. `BarMotionSeamTests` holds that, and it scans ALL
  of `Sources/KiwiDeskCore` rather than the bar paths: a bar
  surface lands wherever it lands — #1229's overview panel is
  the next one — and a guard scoped to the directories bar code
  occupies TODAY cannot see the one that arrives outside them.
  Its `allowed` map is the one copy of who is exempt, and a
  ruling that fires on nothing reds, so an entry cannot outlive
  its site.
- **A member added to `BarMotion` owes a census entry** naming
  the gate its body reaches, and one that starts motion may not
  be censused as starting none. That clause is the fail-shut
  half: the routing clause exempts the home file by design, so
  without it a fourth ungated wrapper is invisible to every test
  in both suites — which is where a hand-listed case list left
  it (guard-prover). Deleting the gate inside a shared helper
  ungates every caller at once while the routing clause stays
  green, which is the failure [gui.md](gui.md) ▸ the Reduce
  Motion gate rejected an abstraction over.
- **A decision takes the flag as an argument**, so it is
  assertable: `BarMotionTests` pins the collapsed group
  duration, the frame write that lands instead of travelling and
  both shapes of the drop ring, and none of them reads the live
  setting. `BarMotion.isReduced` is the one expression a test
  cannot reach, deliberately — it is the whole of what is left.
  **Every entry point takes the same shape** — a `@MainActor`
  wrapper that reads, a pure decision that is handed the answer
  — because a second shape beside it owes the seam suite a
  second clause, and the clause a caller-fed gate needs cannot
  be the one a wrapper-read gate needs.
- **A member whose motion Reduce Motion deliberately keeps is
  ruled in `BarMotionSeamTests`' `ungated` map**, naming its
  ruling, and reads neither `isReduced` nor `reduceMotion` — the
  shelf's reveal, a handle's progress fill and its expand (the
  plate glide). The expand's frames and fades travel because
  `setFrame` / `setAlpha` read the gate narrowed by the one
  `BarMotion.expanding` scope its groups open, never a second
  write path beside them (`ShelfExpandReducedMotionTests`). A
  new entry is a product ruling argued in
  `docs/design-decisions.md` first, never a way to skip writing
  a gate.
- **The gate drops the MOTION, never the affordance**, and **a
  DELAY is not motion** — a quiet window before something
  appears survives the gate at its full length, because
  shortening it changes what the affordance MEANS rather than
  how it travels. What a stand-down costs the user is a product
  ruling and not this file's: `docs/design-decisions.md` ▸ the
  bars honour Reduce Motion argues the two that `BarMotion`'s
  decisions implement, and a third is argued there, not here.

## The reveal plays slide, grow, unfold or fade

- **A revealed shelf takes the reveal's motion only onto an edge
  that draws nothing at rest, decided by the one
  `ShelfEdge.drawsNothingAtRest`, never by the stored value** —
  Hidden as well as Auto, while a bar shown beside an Always
  sibling joins it (`ShelfRevealStyleTests` ▸ `emptyEdgeDecides`,
  `ShelfRevealStyleTests` ▸ `hiddenSlidesThroughTheDrivers`).
- **The motion is the shelf's one `reveal_style` — slide, grow,
  unfold or fade — and the panel takes no per-frame write for any (#2497)**:
  its room opens once as the motion starts and settles at the
  landing; moving the window frame instead lagged on the device.
  All play in the one `BarMotion.playReveal`, its decision the pure
  `BarMotion.revealMotion` over a `RevealPath`. A slide travels
  the content by an ADDITIVE position animation from
  `BarMotion.revealOffset` — the strip's depth plus the outer
  margin, so it starts wholly clipped at the usable area's edge —
  and one taken back continues from `BarMotion.revealShift`, read
  before that pass moves the room. A grow clips the content's own
  layer from the mark to the plate (`ShelfGrow`), and an unfold
  clips it along the edge and then across, on two springs whose
  key paths never overlap so the stages compose (`ShelfUnfold`),
  both placed in the panel's coordinates, so the room — the plate
  and the hovered mark, or the middle of the screen side where the
  edge draws no mark — holds still until it lands (`growing`).
  **Boxed takes every style (owner ruling, 2026-10-21)**, a grow
  playing as the unfold there (owner ruling, 2026-10-23, #2556,
  `ShelfRevealSpreadTests` ▸ `boxedGrowSpreads`) — which style
  plays is the one `KiwiShelf.playedRevealStyle` the motion and
  Settings' note both read, never re-derived beside it
  (`BarsGrowFallbackTests`) — and an unfold is a spread — each box moved through its GLASS HOST, never the
  glass (#2095), found by the one `BarMotion.spreadUnits`, what
  holds no box fading in place — positioned in VIEW coordinates,
  since the pass that orders the panel in has not connected the
  layer tree, and cleared from every view under the strip,
  hidden ones included, by `endSpread` at each landing
  (`ShelfRevealSpreadTests`). A new view that draws a box declares
  `ShelfSpreadBox` where it is declared, or it fades in place
  instead of spreading — review's, since nothing reds on the
  omission. A
  leave that is no reveal ends the reveal's motion with
  its token (`cutReveal`). The mark keeps time with the motion
  through `BarMotion.markFade` and its `RevealKind`, every timing
  fitted to the user's `animations.reveal_duration` through the one
  `BarMotion.revealScale` — a retract to its
  `AnimationSettings.retractShare` — and never a second length
  beside it (`ShelfRevealDurationTests`). **The reveal, a handle's progress fill (#3360) and
  the shelf's expand play under Reduce Motion** (owner ruling,
  2026-10-21;
  `docs/design-decisions.md` ▸ The bars honour Reduce Motion) —
  so their members are in `BarMotionSeamTests`' `ungated` map and
  read no flag. KiwiDesk's own Off (#3238) stops the reveal and the
  expand through their one length reading, `expandSeconds(at:)` and
  `revealSeconds(at:)`, never through a member's gate, so the map
  stays as it is (`AnimationPacePresetTests` ▸ `offStopsBarMotion`). `ShelfRevealMotionTests`, `ShelfRevealGrowTests`
  and `ShelfRevealUnfoldTests` hold the decisions,
  `ShelfRevealSlideEdgeTests` the slide's direction on every edge
  as drawn, `ShelfRevealStartTests` the start order, and
  `ShelfRevealSwapTests` the accepted swap's end state (#2500).
