---
paths:
  - "Sources/KiwiDeskCore/Layouts/Scroll*.swift"
  - "Sources/KiwiDeskCore/Models/ScrollRest.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Models/Space+Reorder.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+ScrollRest.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollPan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RowPan.swift"
  - "Sources/KiwiDeskCore/Tiling/RowPan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScrollingColumnCap.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Scroll*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeScrollSlot.swift"
  - "Sources/KiwiDeskCore/Models/Space+Trade.swift"
  - "Sources/KiwiDeskCore/Models/Space+Place.swift"
  - "Sources/KiwiDeskCore/Models/Space+Rekey.swift"
  - "Sources/KiwiDeskCore/Models/Space+StackZones.swift"
  - "Sources/KiwiDeskCore/Models/Space+Insert.swift"
  - "Sources/KiwiDeskCore/Models/Space+Columns.swift"
  - "Sources/KiwiDeskCore/Models/ColumnID.swift"
  - "Sources/KiwiDeskCore/Layouts/ColumnCovers.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ColumnResize.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Columns.swift"
---

# Scrolling offsets and slot sizes

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A scrolling viewport offset travels with the slot it was
  measured against (#966).** One slot size serves the whole
  row, so anything that changes it — a resize, a window opening
  or closing ahead of the focus, a #677 re-pack — moves every
  slot underneath that offset, and `follow` is the one anchor
  that reads it. So `Space.scrollRest` carries the offset AND
  the focused slot it was measured against as ONE value: the
  same focus holds that slot's place on screen, a different
  focus holds the offset and pans minimally (#66). **A REORDER
  releases the slot in the model (#1353)** — every `Space`
  primitive that rewrites the order calls
  `Space.releaseScrollSlot`, so the next pass holds the viewport
  and the pair visibly trades places — because the layout cannot
  tell a swap from a neighbour closing ahead of the focus, and
  only the model knows which happened. So **write the window
  order through a `Space` primitive, never beside a call site**:
  `ScrollSlotReleaseSeamTests` scans `KiwiDeskCore` outside
  `Models/`, and the mode-bound `Space` extensions inside it, for
  an order write, and its `allowed` map is the one copy of the
  mode-bound exemptions; a new mode-bound `Space` extension in
  `Models/` adds its entry there, since the scan reads only the
  ones it names, and nothing finds one left out, so that is
  review's; `ScrollSlotReleaseTests`
  holds each primitive and the arrival that keeps the slot;
  `ScrollingResizeAnchorEndToEndTests` holds the keyboard swap
  and the bar drop on screen, and skips on a headless host.
  "Place" is the slot's leading edge, except where it was
  resting flush against the TRAILING border, which is the edge
  it keeps instead — otherwise a shrink tears it off a border it
  was sitting on, and two situations nothing on screen
  distinguishes (flush-with-more-behind vs last-in-row, which
  the boundary clamp already holds) answer differently. Flush at
  both borders takes the leading edge. Which is why the recorded
  slot carries the VERDICT rather than the geometry behind it —
  the argument for that is three paragraphs down, and is stated
  once.
  Three obligations follow. **Never split the pair into two
  fields** beside each other, and never re-derive the verdict
  at a call site — `ScrollingLayout+Offset.heldBase` is its home — nothing scans for either, so each new author
  owes it deliberately. **A layout PASS never DESTROYS provenance
  it was handed**: a nil slot is the "no provenance to re-anchor
  from" verdict, so a pass that carries an offset through
  carries its measurement too, and one that drops it silently
  reverts to the pre-#966 behavior — the model's reorder release
  above is the one sanctioned drop, and it is not a pass. A new producer of a
  rest joins `ScrollingResizeAnchorEndToEndTests`, because a
  suite that injects the rest by hand cannot see a producer at
  all — which is most of them, and is why that end-to-end suite
  states a skipped host must read as a SKIP rather than a green.
  And a **new id-keyed home inside
  `Space` owes `Space.rekey`**: `scrollRest.slot.window` is a
  bare id in a struct, which `WindowRekeyParityTests`' count
  pin cannot see — only its `String(describing:)` scan can, and
  only because the fixture populates the field.
  And the verdict is reached at the PRODUCER, where the offset
  and the viewport it was measured in are both in hand: a
  consumer comparing a recorded extent against a later `along`
  is deciding flushness about a viewport the slot never sat in,
  which a bar toggle or a gap edit is enough to change.
  `ScrollingResizeAnchorTests` pins the discrimination itself —
  same focus, different focus, no slot, fixed anchor — and the
  row-end clamp that outranks it (a clamp that is `follow`'s
  ALONE since #1388: `center`, `start` and `end` rest the focus
  where they say whatever the row's extent, and under them the
  slot the anchor places is the one `ScrollingLayout.subject` —
  the tiled focus, or while a float holds focus the window the
  rest remembers — so a scrolling metrics consumer reads
  `subject` and never `context.focused`; a held rest is bounded
  only once that window has left the row —
  `ScrollingAbsoluteAnchorTests` ▸
  `floatFocusAnchorsTheRememberedWindow`), that last on a
  NON-last focus
  deliberately, since a last slot at a legal offset is
  flush-trailing by construction and would let the border arm
  answer in the clamp's place. `ScrollingBorderAnchorTests` is
  the border half: the arm that keeps an edge, the tolerance
  that decides flushness, and the producer's recording.
  `ScrollRestPlumbingTests` pins the carrier. The product
  ruling — including why a reorder is ruled OUT at the model
  rather than in the layout — is `docs/design-decisions.md`'s.
- **The offset under the fingers is not a rest (#4515).** It lives
  in `TilingEngine.rowPan` and reaches the layout as
  `LayoutContext.heldScrollOffset`, read through the one
  `ScrollingLayout.drawnOffset`; `persistScrollRest` stands down
  while it lives, and the lift writes no rest of its own: the landing
  pass rests the row from the one it had
  (`RowPanTests` ▸ `landsWhereAKeyWould`). A reader that wants where the anchor RESTS
  the row calls `offset(anchor:…)`, one that wants where it IS
  calls `drawnOffset`. `KiwiCore.retile` ends the pan where the row
  or the focus is no longer the one it measured
  (`endRowPanIfRowChanged`, `RowPanEndingTests` ▸ `interruptions`).
- **A scrolling share is a share of the PITCH, resolved in ONE
  place (#1382).** `ScrollSize.resolved` — and `editablePoints`,
  the press base — take the inner gap of the axis they resolve
  on as a REQUIRED argument, so `f·(along + gap) − gap` tiles n
  slots of 1/n exactly; a consumer hands the resolver that axis's
  inner gap and never `0`, which reinstates the bare-axis
  reading the compiler cannot see (`ScrollingPitchTests`, and
  `LayoutSchematicPitchTests` for the preview, which calls the
  resolver rather than copying it). A count↔fraction inverse
  or a "how many fit" door is Core's, homed beside `pitched`,
  never GUI arithmetic over a screen frame.
- **A resize store holding an absolute LENGTH owes a ceiling,
  and since #1057 the whole press DECISION lives in ONE pure
  type (#966/#1057).** `ScrollSlotDomain.decide` — reached only
  from the `writeCapped*` seam, which resolves the base input
  off the ENGINE's computed frame for the focused window
  (#1063, `ScrollingFreshLedgerPressTests`: a reconstruction
  beside the layout asked the ladder at a span no layout
  issued, so a fresh ledger ballooned the press; the consume
  of the layout-floored, viewport-capped store stays as the
  fallback for a focus the engine computes no frame for — a
  floating or native-fullscreen focus, mid-adoption) — owns
  every cap and refusal arm
  (`ScrollSlotDomainTests`); a new arm goes there, never inline
  in a writer. The obligations it holds: the press measures
  from the focused window's DRAWN span; a press the window's
  bound blocks outright refuses IN PLACE (pill, no write, no
  neighbor moved); never-reduce-a-configured-value is
  GROW-only — a shrink is the user's deliberate act and
  rewrites the store from the drawn span; the floor never
  raises the store and wins the narrow-display contradiction;
  the viewport truncation is a silent stop (no pill, no
  bounce). The #966 auto-store trim on the first press is
  RETIRED — the drawn-span base supersedes what it bought.
  The pre-#1057 clauses below stand where they still apply: A ratio or a share is bounded by
  construction; a length is not, so it can bank growth the
  layout never draws (`min(along, …)`) and then charge a press
  per invisible step on the way back. Three obligations for one.
  The ceiling clamps beside the floor at the interactive write
  site, never in the value type — `ScrollSize.minPoints` is a
  property of a slot and an ABSOLUTE-LENGTH maximum is a
  property of the screen (`maxFraction` is rightly in the type:
  a fraction is unitless). It is the area the layout DRAWS,
  taken from the same `LayoutContext.usable` carve
  `ScrollingLayout.metrics` caps against, never the layout
  region it is carved from — the difference is the outer gaps,
  the same defect in miniature.
  And it never reduces a CONFIGURED LENGTH: an explicit
  `scroll.set_slot_size` above the ceiling is a deliberate
  statement that survives undocking, so a grow refuses rather
  than rewrites. An `auto`/`%` store is deliberately NOT covered
  — it resolves against the region, so leaving it alone would
  re-bank the outer gaps on the first press; that trim is the rule
  working, not a defect to fix back.
  The focused window's learned app MAXIMUM joins the same
  write-site ceiling (#1055): believed only under the floor's
  own two-distinct-asks corroboration
  (`EffectiveSizeBound.maxWidth` / `maxHeight`, read through
  `effectiveMaxSize`), and it may only ever REFUSE a shared
  store, never trim it — one slot serves the whole row, so a
  trim to one window's limit visibly shrinks every neighbor on
  a grow press. A grow the app ceiling truncates cues
  `ownMaximum` on the focused window; one the viewport
  truncates stays wordless (`ScrollingAppCeilingTests` pins
  the refusal, the never-trim and the silence). A second
  absolute-length store, or a new `maxWidth` consumer, owes
  these obligations deliberately — nothing scans for a site
  that never wires the ceiling at all.

  **A press writes FORWARD, never across the store (#1083).**
  The layout draws a bound-pinned window at its learned limit
  and the press measures from that drawn span (#1057) — so
  where the drawn span sits on the far side of the store, that
  base wrote across it: a grow from a pinned 715pt window
  inside a 1160pt auto slot wrote 765 and trimmed the row, and
  the shrink mirror raised a 300pt store to 775. Take the base
  from whichever of the two lies forward of the press — `max`
  on a grow, `min` on a shrink — which keeps both #1057 cases
  and makes the crossing impossible by construction.
  `ScrollSlotDomainTests` holds both directions with the device
  numbers. Do NOT answer this with a guard on the write
  instead: that was tried and swallowed the press with no write
  AND no cue, and a press that does nothing must always say
  why.
  Scrolling is the only such store today, which is an
  observation rather than the rule.
  `ScrollingSlotCeilingTests` pins the drawn area rather than
  the region (on both axes — the vertical one is where the bar
  strip makes the difference visible), the configured-length
  rule, and the floor outranking the ceiling. That the ceiling
  is not in the value type is review's: no suite can see a
  maximum nobody wrote.
- **A shared column is what `ColumnID.columns` answers over the tiled
  members (#4619)**, never a run a caller cuts itself. An insert goes
  through `ColumnID.slot` (`clearOfColumns`, `rankedSlot`, `putBack`),
  and a reorder of tiled slots ends in `settleColumn` or
  `gatherColumns`, so no window stands inside a column it is not in.
  Labels are written by `Space` primitives alone, and an absent window's
  record carries its own, which `forgetDepartedColumns` clears
  (`SpaceColumnTests`, `SharedColumnMemoryTests`).
- **A reader of the row's spans or offset takes `ScrollRow`, one
  stand-in per column; a judge of which windows cover which takes
  `ColumnCovers` (#4619).** Either read over the plain window list
  counts a column's mates as slots of the row.
- **Whether a shrink would show is `ScrollingLayout.holdsFull`'s
  answer**, from the spans the render lays out, never the focused
  window's drawn width, which an app's own minimum widens too
  (`ScrollFillTests`).
