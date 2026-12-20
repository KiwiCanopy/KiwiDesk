---
paths:
  - "Sources/KiwiDeskCore/State/**"
  - "Sources/KiwiDeskCore/Tiling/**"
  - "Sources/KiwiDeskCore/Layouts/**"
  - "Sources/KiwiDeskCore/Commands/**"
  - "Sources/KiwiDeskCore/App/**"
  - "Sources/KiwiDeskCore/Tabs/**"
  # `Space` and the values it holds live in Models, so the
  # flat-array rule and the per-space session state below govern
  # an editor there. parity-tests.md and config-vocabulary.md
  # glob it too — they own the mirror and the naming halves,
  # this one owns the shape.
  - "Sources/KiwiDeskCore/Models/**"
  # The snapshot's writes and its boot read live here, so the
  # snapshot bullets below govern it; the rest of Power is not
  # state.
  - "Sources/KiwiDeskCore/Power/CrashRecovery.swift"
---

# State, tiling & layout

- Windows live in a **flat `[WindowID]` array per space**. Do not
  introduce tree or container structures into state or layout code.
- It follows that **a new per-`Space` field is keyed by
  `WindowID` or it is SHARED across Desktops** — the Desktop
  partition is emergent from window residence, and a per-window
  record partitions by Desktop for free. Do not restate which
  fields are which — here or in a docstring — since that list is
  true the day it is written and silently false after (#614);
  read `Models/SpaceModel.swift`'s stored properties, the only
  statement of it that cannot disagree with itself.
- Layout algorithms are **pure functions** over that flat array —
  keep them actor-free and unit-testable; no AX or AppKit calls.
- Display **bounds** reach layout only through
  `TilingEngine.visibleBounds` (#531) — layout slots, track
  capacity, the resize spans in `Commands/` and the float region
  in `App/` all read it, never `GeometryUtils.axVisibleFrame`
  directly. A direct call re-imports the host's real screen,
  which is what made identical code build different arrangements
  on a dev Mac and a CI runner (#523).
  `VisibleBoundsRoutingTests` scans the whole `KiwiDeskCore`
  target and fails on an unlisted direct call; **its `allowed`
  map is the exemption list** — which files may call it, and
  why — so add the entry there rather than a note here.
- Space identifiers are **strings** and case-sensitive; numeric
  strings and integers are equivalent (`"1"` == `1`).
- A retile may **promise** that every window it touches is
  spring-sized (`BatchSizing.allSpringSized`, #593), which lets a
  shrinking pane slide its shared edge instead of snapping. The
  promise is false for any pass that opens, closes or re-slots a
  window — that reintroduces #45 — so it is opt-in and
  allow-listed by `BatchSizingRoutingTests`. The argument lives
  on `BatchSizing`; it is named here because every site that can
  break it is in `Commands/`, `Tiling/` or `App/`, while the
  subsystem rule that owns it
  ([input-and-animation.md](input-and-animation.md)) only loads
  under `Animation/`.
- An **explicit settings apply must `retile(pass: .apply)`**. The
  engine's "already there" tolerance (±2 pt per edge) absorbs
  AX-echo lag and app-side clamping; un-forced, it swallows a
  small config edit entirely (a 1 pt gap edit visibly did
  nothing). Every retile triggered by an explicit `set_*` from
  Lua/CLI applies — `applyProfileScopedState`, `set_gap_*`,
  `set_min_window_size`, `set_mode`, the whole `layoutCommand`
  dispatch — save that a `space_bar.*`, `app_bar.*` or `kiwishelf.*` write may
  skip the pass, running the one `repaintBarsAndFloatNet` tail
  (the bars, then every strip reader) instead, only while it leaves every layout's
  `TilingSettings.shelfReservation(in:on:pocketAtRest:)` on every
  connected screen — the whole input
  `layoutBounds(from:mode:on:pocketAtRest:)` reads — unchanged (#1524, #1948,
  `BarReserveCoreTests` ▸ `unchangedReservationSkipsTheRetile`).
  Event-driven retiles stay on the `.event` default so
  echo lag can't wobble windows. Profile applies classify
  themselves: see [profiles.md](profiles.md). **A Space or
  Desktop activation takes `retile(pass: .reissue)`, never
  `.apply`** (#1488): an apply is also the probe past
  corroborated bounds (#1055), under which every window is asked
  at its cell and nothing plates (#3808), so a switch that forced
  would flash every plated window open on every return. `.reissue`
  re-issues every LAYOUT frame and probes nothing; a new caller that
  activates a Space and is not an explicit apply takes it, and
  every site that spells either case is pinned with its reason
  in `RetilePassRoutingTests`' `allowed` map — the one copy of
  who chooses what (`SpaceSwitchReissueTests`,
  `RetileBoundSkipTests` ▸ `reissueIssuesTheBound`).

---

`Commands/**` and `App/**` are in scope because they resolve the
same geometry the layout does (the resize spans, the float region
and the bar strips). The bounds, flat-array and space-id rules
apply there as written; the **pure-function** rule does not —
both are `@MainActor` and legitimately call AppKit. That rule
stays scoped to `Layouts/`.
