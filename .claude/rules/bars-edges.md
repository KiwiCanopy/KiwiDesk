---
paths:
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Shelf.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+PocketRest.swift"
  - "Sources/KiwiDeskCore/Layouts/ScreenEdged*.swift"
  - "Sources/KiwiDeskCore/Layouts/ScreenVisibility*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfEdge*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfVisibility*.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+PocketEdges*.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarGeometry*.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle+Coding.swift"
  - "Sources/KiwiDeskCore/Layouts/BarStyleKeys*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference+Retired.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+BarScopes*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+BarMasters*.swift"
---

# Edges and what a bar reserves

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Reserve each edge a bar draws on through the one
  `TilingSettings.layoutBounds(from:mode:on:pocketAtRest:)`,
  listed by the one `shelfEdges(in:on:)`, unless every bar
  drawing on that edge has `reserve` off (#1524)** —
  `barEdges(space:app:)`'s reserving
  subset, while the live plan (`KiwiCore.shelfPlans`) takes
  `barEdges` whole, so the strips drawn and the edges reserved
  come from one derivation — the Space
  Bar's edge in every layout
  while it is not `hidden`, the App Bar's only in the layouts
  whose own App Bar is not `hidden` and only where the Space Bar
  does not already hold it — never a layout, a bar or a mode
  carving a strip of its own, save the pocket's resting strip (▸
  The pocket is a shelf section), and never a second "does a bar
  draw here" predicate beside it. A switch between two layouts
  that draw on the same edges moves no window; a switch into or
  out of a layout whose
  App Bar draws on an edge nothing else holds is the ruled price
  (`docs/design-decisions.md` ▸ One shelf holds both bars).
  `ShelfGeometryTests` ▸ `reservesWhereABarDraws` holds the fused
  per-mode answer and `ShelfSplitGeometryTests` ▸ `edgesPerMode`
  the split one, `ShelfDriverTests` ▸
  `layoutSwitchReflowsNothing` the no-reflow half, and
  `LayoutBoundsRoutingTests` the route (#537). The answer is per
  MODE, so a per-space `appBar` would draw a bar where nothing is
  reserved — [state-and-layout-bounds.md](state-and-layout-bounds.md) owns
  that half, since the override types are its files.
- **Fold a bar's `reserve` into the edge it sits on inside the
  one `barEdges(space:app:)`, OR-combined at its dedup** — an
  edge two bars share is one strip, so it reserves while EITHER
  bar does, and a second "reserved edges" list beside it would
  repeat the fusion. Shown and reserved are apart (#1524): the
  live plan reads every edge `barEdges` lists, `shelfEdges(in:on:)`
  keeps the reserving ones, the float region carves only the
  painted strips on those edges (`KiwiCore.reservedStrips`),
  and a bar write that leaves
  `shelfReservation(in:on:pocketAtRest:)` alone repaints the bars
  and re-clamps the floats without a pass.
  `reserve` is a bar's own, global like
  its edge (`AppBarStyle.layoutFixedKeys`). **A per-screen edge
  (#1948) resolves before this fold, through the one
  `TilingSettings.onScreen(_:)`, never beside it** — a second
  read beside it lets one screen's drawn and reserved strips
  disagree. **A per-area visibility (#3517 ruling 30) resolves in
  the same step**: `space_bar.visibility_override` and each
  hosting layout's `<layout>.app_bar.visibility_override` (#3618),
  sparse and keyed by `ScreenAreaKey`, replace that bar's stored
  visibility there — the App Bar's per layout, never giving a
  layout one it lacks and never through an area-wide App Bar value
  — so an area whose bars are `hidden` draws and reserves nothing
  (`AreaBarVisibilityTests`). The
  reservation (`shelfEdges(in:on:)`), each
  display's live plan in `updateBars()` and every style a bar
  draws read the edges it resolved, so the views read
  `style.edge` and never a screen (`ScreenEdgeTests`,
  `ScreenEdgeCoreTests` ▸ `livePlanPerDisplay`), and a caller of
  `barEdges(space:app:)` hands it settings `onScreen` resolved or
  names why not (`BarEdgeWriteCensusTests` ▸
  `foldCallersAreCensused`), a Settings reader of a bar's own
  edge naming its reason too (▸ `guiReadersAreCensused`).
  **Write a bar's edge through the `ScreenEdged` doors** —
  `setEdge(_:)` for every screen, `setEdge(_:on:among:)` for one,
  judged over the one `KiwiCore.screenEdgeScope(counts:shares:order:)`
  handed the written profile's screen counts and splits, which adds
  every area of each screen (#3517, `AreaEdgeTests` ▸
  `scopeHoldsTheAreas`), and
  `setEdgeKeepingScreens(_:)` for a look, which leaves the
  entries exactly as they are, and `keepScreens(in:)` for a
  forgotten screen setup (#3324), which drops only the entries
  of screens outside the scope and moves no screen in it
  (and `clearEdge(on:)`, the ↺ of an area's own value (#4152), drops
  that one key's entry) — so a verb or Settings write of a
  screen's edge equal to its bar's stores nothing for that
  screen, an entry a look leaves equal stays a pin, every
  judgement of where a bar sits reads the edges screens draw
  (`edge(on:)`) (`ScreenEdgeTests` ▸ `judgementsReadDrawnEdges`),
  whether an area follows or holds its own reads the stored entry
  (`FollowStatusTests` ▸ `equalPins`), and no
  caller collapses by hand (`BarEdgeWriteCensusTests` ▸
  `rawWritesAreCensused`); `ScreenEdgeScope` is built only by
  `screenEdgeScope(counts:shares:order:)` (`BarEdgeWriteCensusTests`
  ▸ `scopeHasOneHome`). **A per-area map is read exactly and
  fanned out on write (#3517 rulings 7, 14, 16, 22, 30)** — every
  `edge_override`, `pocket_edge_override` and `visibility_override`:
  an entry applies to its own key alone, the screen's `C/N` being
  area 0's and never "the whole screen", and a key with no entry
  takes the bar's own value (each layout's, for the App Bar); give
  no read a fallback chain, no write a sibling pin, and no map a
  sentinel, absent being the one "follow the default" value. A
  verb's screen argument resolves through the one
  `KiwiCore.areaKeys(named:)`: a physical screen, by number or
  connected name, writes every area it lays out in, and a
  fingerprint, an area key or an area name writes that one key
  (`AreaEdgeTests`). **The maps are keyed by Screen N at its count,
  `C/N` and `C/N#id` (#3647 ▸ lane 3c, #3644)**: a reader keys them through the one
  `KiwiCore.screenSlot(of:)` / `areaKey(of:)`, wired to the
  engine's `screenSlot` seam, or, in Settings, `barKey(of:order:)`
  over the draft's order — never a fingerprint, which is the
  screen's physical identity — and a decoder refuses a key that is
  no number (`NumberedBarMapMigrationTests`). A merge moves the absorbed area's entries onto
  the survivor through `GuiConfig.apply(_ remap:)`
  (`ScreenAreaRemapParityTests`), and a split copies the parent
  area's entries to the minted key through `GuiConfig.apply(_
  copy:)` (`ScreenAreaSplitCopyParityTests`); a new area-keyed map
  joins both. A split a script lists through `set_display_areas`
  has no parent, so its new areas start at the defaults. **Write the pocket's edge through the same
  doors (#3376)**, on `KiwiShelf.pocketEdges`, and read a
  display's pocket edge through `KiwiCore.shelf(on:)` or
  `settings(on:)`, never `tiler.settings.kiwishelf.pocketEdge`,
  which answers for no screen (`PocketEdgeCensusTests`,
  `PocketScreenEdgeWiringTests`); a new per-display reader of the
  edge owes the wiring suite a clause, since the census reads one
  spelling. The empty map stays out of the JSON
  through a `KeyedEncodingContainer` overload whose scope is the
  TYPE `[String: AppBarEdge]`, module-wide: a store of that type
  that must encode an empty map takes a type of its own.
  **A new input to `layoutBounds` enters
  through `shelfReservation(in:on:pocketAtRest:)`, and the skip
  comparison covers every axis that input is keyed by** —
  `KiwiCore.shelfReservations` compares every mode on every
  connected screen and every area of a split one, or a bar write
  skips a pass the bounds owed
  (`ScreenEdgeCoreTests` ▸ `screenWriteOwesThePass`).
  `BarReserveTests` holds the fold, `BarReserveCoreTests` the
  float region and the skipped pass, `BarReserveVerbTests` the
  global-only refusal.
- **Fold each bar's own visibility into its edge inside the one
  `barEdges(space:app:)` (#761)** — the Space Bar's stored value,
  and the App Bar's for the layout being laid out, read through the
  one `appBarVisibility(in:)` — and never link the two values.
  An edge two bars share reserves for its more present RESERVING
  bar (`ShelfEdge.reservation`: `always` over `auto` over
  `hidden`, so a `hidden` bar's `reserve` reserves nothing), and an
  `auto` or `hidden` edge nothing (#3349), save
  where the pocket rests ([bars-pocket.md](bars-pocket.md)); what a
  bar shows at rest beside its sibling is the one `ShelfEdge.shown`,
  never a comparison at a call site. The fold reads stored values,
  never what a layout draws, so a layout switch moves windows only
  where the two layouts' App Bar values differ; a reveal is an
  overlay that redraws the bars through `updateBars()` and never
  retiles (`BarAutoHideFoldTests`, `ShelfAutoHideCoreTests` ▸
  `actionRevealsWithoutARetile`).
- **An edge is a bar's own and never a layout's.** The App Bar's
  is global only — `AppBarStyle.layoutFixedKeys` names it, a
  layout's override refuses it, and `AppBarParityTests` mirrors
  every other field, while `APIReference.retired` derives the
  layouts' refusal from the same register — since an edge per
  layout carries the bar across the screen on a layout switch
  (`BarEdgeCommandTests` ▸ `noLayoutEdge`, through `execute`).
  **Each layout-fixed key carries the global verb that writes
  it**, and the refusal and the retired per-layout verbs name
  that one value rather than spelling `app_bar.set_<key>` — a
  key with no verb of its own, such as the per-screen
  `edge_override` that `set_edge` writes (#1948), would name a
  dead verb (`ScreenEdgeVerbTests` ▸ `layoutRefusalNamesTheVerb`).
