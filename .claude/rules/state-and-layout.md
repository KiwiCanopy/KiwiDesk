---
paths:
  - "Sources/KiwiDeskCore/State/**"
  - "Sources/KiwiDeskCore/Tiling/**"
  - "Sources/KiwiDeskCore/Layouts/**"
  - "Sources/KiwiDeskCore/Commands/**"
  - "Sources/KiwiDeskCore/App/**"
  - "Sources/KiwiDeskCore/Tabs/**"
  # `Space` and the values it holds live in Models, so the
  # flat-array rule and the per-`Space` field rule below govern
  # an editor there. parity-tests.md and config-vocabulary.md
  # glob it too — they own the mirror and the naming halves,
  # this one owns the shape.
  - "Sources/KiwiDeskCore/Models/**"
  # The snapshot's writes and its boot read live here, so
  # state-and-layout-snapshots.md governs it; the rest of Power
  # is not state.
  - "Sources/KiwiDeskCore/Power/CrashRecovery.swift"
---

# State, tiling & layout

Canonical for this subsystem (AGENTS.md §1 and §5 index it), as a
family: this file holds the rules that bind every edit here, and
each sibling below holds one topic and loads only for the files its
`paths:` name.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [spaces](state-and-layout-spaces.md) | a per-Space session store, a record keyed by Desktop, the tiling toggle, the Space order, a Space made, renumbered or dropped, what a profile remembers of a Space |
| [undo](state-and-layout-undo.md) | any act that changes a Space's arrangement, and the undo stacks |
| [areas](state-and-layout-areas.md) | a screen split, the placement a Space lays out in, screen numbers |
| [space-switch](state-and-layout-space-switch.md) | a door that shows or activates a Space, a Lineup or Desktop switch, the last-switch record, and `space_change`, `lineup_change` and `layout_change` |
| [bounds](state-and-layout-bounds.md) | a read of a screen's usable area, a layout span, the minimum window size, a Maximize length, a `gap` key, a per-space override, a what-if placement (a look card) |
| [runs](state-and-layout-runs.md) | a reader of an overflow run or its cover, a park frame or corner, a parked window's context, a BSP ratio door |
| [scrolling](state-and-layout-scrolling.md) | the viewport offset, any write of a Space's window order, a slot or share, a store holding an absolute length |
| [arrival](state-and-layout-arrival.md) | the create fold, the focus a new window gets, the screen it lands on, an app rule, focus recency |
| [window-moves](state-and-layout-window-moves.md) | a move to a Space, screen or Desktop, with or without a follow |
| [kiwihub](state-and-layout-kiwihub.md) | KiwiHub, the window switcher, Move here, app recency |
| [launch-follow](state-and-layout-launch-follow.md) | opening an app and following its window, background opens, the app-window ring, whether an arrival was just created |
| [away](state-and-layout-away.md) | a window that departs: a Desktop switch, a close, an app's exit, the away ledger, the focus, slot and track break a returning window takes back |
| [pocket](state-and-layout-pocket.md) | the pocket, or a pass over every tracked window |
| [focus-distrust](state-and-layout-focus-distrust.md) | a focus report that is doubted, a focus return, an echo ledger, a path that places a window |
| [sticky-fullscreen](state-and-layout-sticky-fullscreen.md) | sticky scope and reach, native full screen, a nil Desktop number, a reader of a Space's tiled members |
| [raise-order](state-and-layout-raise-order.md) | a raise after a switch or a mutation, a z-order restore, the close-return raise, several raises that must land in order |
| [focus-handover](state-and-layout-focus-handover.md) | a commanded focus, the float-tier raise, a sequence's closing re-assert, a raise that could switch Desktops, an emptied Space, the key handed to the desktop, an app brought forward |
| [size-bounds](state-and-layout-size-bounds.md) | an app's learned size bound, its probe, a sizing reader outside the layouts that plate, a window resized or dropped outside the layout's own asks |
| [frame-writes](state-and-layout-frame-writes.md) | a frame written to another app, the writer's ledgers, a floating resize's origin, forced parks |
| [plates](state-and-layout-plates.md) | a cell plate, BSP's borrow, `calculatedFrames` against `placedFrames`, a new layout that plates, a learned ceiling's slack |
| [resize](state-and-layout-resize.md) | a resize verb or drag, a ratio or weight store, a heal, a refusal pill, a per-Space size override, the track count |
| [hand-sizes](state-and-layout-hand-sizes.md) | a size set by hand, a path on which a window leaves a Space for good or comes back to it, a new session size field |
| [maximize](state-and-layout-maximize.md) | a reader or writer of the maximized state |
| [floating](state-and-layout-floating.md) | tiled against floating, a kept float, a float's place, the visibility net, a Space entering floating |
| [passes](state-and-layout-passes.md) | a state change's feedback, a float verb's move or default size, whether a window is presenting or in front, window motion and its cause, an unsolicited resize, a Config Issue from live state |
| [snapshots](state-and-layout-snapshots.md) | a stored property of `Space`, `ManagedWindow` or the snapshot, a quit, a relaunch, a restore, a store keyed by `WindowID` or `SpaceID` |
| [navigation](state-and-layout-navigation.md) | a directional verb, a swap or step across layouts, the pointer warp, a focus or Space step past the end, a new layout |
| [tabs](state-and-layout-tabs.md) | tracking or reconcile where a window may be a native tab |

## Shared rules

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
  ([input-and-animation-animation.md](input-and-animation-animation.md))
  does not load for them.
- An **explicit settings apply must `retile(pass: .apply)`**. The
  engine's "already there" tolerance (±2 pt per edge) absorbs
  AX-echo lag and app-side clamping; un-forced, it swallows a
  small config edit entirely (a 1 pt gap edit visibly did
  nothing). Every retile triggered by an explicit `set_*` from
  Lua/CLI applies — `applyProfileScopedState`, `set_gap_*`,
  `set_min_window_size`, `set_mode`, the whole `layoutCommand`
  dispatch — save that a write `KiwiCore.repaints` answers for (a bar
  or a look, #4327) may skip the pass, running the one
  `repaintWithoutPass` (the cell plates, the bars, the rings and marks,
  then every strip reader) instead, only while it leaves every layout's
  `TilingSettings.shelfReservation(in:on:pocketAtRest:)` on every
  connected screen — the whole input
  `layoutBounds(from:mode:on:pocketAtRest:)` reads — unchanged (#1524, #1948,
  `BarReserveCoreTests` ▸ `unchangedReservationSkipsTheRetile`).
  A door outside `layoutCommand` that writes a colour or look several
  surfaces wear and runs no pass, as `palette.apply` does, calls that
  one repaint, which is review's (#4359, `CellPlateRedressTests`).
  A setter that moves no window runs no pass, since one probes past
  learned size bounds (#4003): dispatch it through
  `quietSettingCommand` where its value is read later, and have
  `repaints` answer for it where it is drawn at once
  (`CommandTrailerTests` ▸ `repaintsWithoutAPass`). A setter in one
  of `repaints`' namespaces that does move a window, as
  `border.fit_gaps` does, joins its false arm, and one that moves
  windows only through gaps that follow the border (#4608) is
  answered by `layoutCommand`'s compare of `gapsInForce`, never by a
  list of border setters (`GapBorderCommandTests`): a look namespace has
  no reservation compare behind it (`CommandTrailerTests` ▸
  `repaintedLooks` names each verb that skips). Nothing scans for a
  setter left on the pass: a new one joins `CommandTrailerTests`'
  arguments by hand.
  Event-driven retiles stay on the `.event` default so
  echo lag can't wobble windows. Profile applies classify
  themselves: see [profiles.md](profiles.md). **A Space or
  Desktop activation takes `retile(pass: .spaceSwitch)` or
  `.reissue`, never `.apply`** (#1488): an apply is also the probe past
  corroborated bounds (#1055), under which every window is asked
  at its cell and nothing plates (#3808), so a switch that forced
  would flash every plated window open on every return. `.reissue`
  re-issues every LAYOUT frame and probes nothing; `.spaceSwitch`, a
  switch the user made and its settle, re-issues only the windows of a
  Space that came into view or changed its area, through
  `SpaceArrivals`, and leaves a Space that stayed in place to the
  tolerance, which still puts back a window an app moved, save a
  global sticky, which follows the focus between two that stayed
  (`SpaceSwitchStayingTests`, `SpaceSwitchStayingTests` ▸
  `settleResendsTheVisitor`). A new caller that activates a Space and
  is not an explicit apply takes `.spaceSwitch` only where no window
  can have arrived behind the state's back, as one does on a Desktop
  switch, a wake, a screen change or a restore; those take `.reissue`,
  a follow after one through `followSwitch`'s `pass`
  (`SpaceSwitchStayingTests` ▸ `unplugFollowSparesNothing`). Every site that
  spells a case is pinned with its reason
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
