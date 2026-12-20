---
paths:
  - "Sources/KiwiDeskCore/Bar/**"
  # The title-refresh gate's driver lives in App/, and it is the
  # exact site where the drawn/announced split has twice been
  # reasoned about wrongly — this file must load there too.
  - "Sources/KiwiDeskCore/App/KiwiCore+BarTitles.swift"
  # Both bars are built per display, and each reads the focus
  # for itself — #1214 shipped that reading wrong twice, in the
  # drivers and in the item builders they call.
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarItems.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarRun.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarGroups.swift"
  # The hover peek's content (#1946): built at show time from the
  # glyph menu's rows, a third title channel.
  - "Sources/KiwiDeskCore/App/KiwiCore+BarPeek.swift"
  # A glyph click and every bar list row's pick (#1528, #1946).
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift"
  # The one shelf (#1517): where a bar field lives, the one
  # reservation, the one placement rule, the retired verbs.
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf*.swift"
  # The looks (#1684): which bar fields a look may set.
  - "Sources/KiwiDeskCore/Appearance/*Look*.swift"
  # The app-icon reader outside Bar: one icon source (#1901).
  - "Sources/KiwiDeskCore/Animation/SpaceSlideOverlay.swift"
  # The Settings preview asks ShelfArrangement and the hard floor
  # like the live plan does; a hand placement there is this
  # file's defect, not gui.md's.
  - "Sources/KiwiDesk/Settings/HomeCardPlate+ShelfStrip.swift"
  # The Show and Reveal verdict and its readers (#3066).
  - "Sources/KiwiDeskCore/Commands/*SettingEffect*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingEffectCoverage.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/BarsGates.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/KiwiShelfCard+Placement.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf*.swift"
  - "Sources/KiwiDeskCore/Layouts/Shelf*.swift"
  - "Sources/KiwiDeskCore/Layouts/PocketMarkGeometry.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStyle*.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutAppBar*.swift"
  # The bars' pure models live in Layouts/ (#4007).
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStrip*.swift"
  - "Sources/KiwiDeskCore/Layouts/BarLooks*.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarGeometry*.swift"
  - "Sources/KiwiDeskCore/Layouts/ScreenEdged*.swift"
  - "Sources/KiwiDeskCore/Layouts/ScreenVisibility*.swift"
  - "Sources/KiwiDeskCore/Layouts/BarStyleKeys*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference+Retired.swift"
  # The edge folds (reserve, hide) and the bars' visibility door
  # (#1524, #761).
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Shelf.swift"
  # Where the pocket rests and the strip it keeps (#2784).
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+PocketRest.swift"
  # Glass hosts outside Bar/ (#1620, #1621): they take their tint
  # through GlassTint.apply and their stand-down through the gate,
  # whose obligations live here.
  - "Sources/KiwiDeskCore/Tiling/DragOverlay.swift"
  - "Sources/KiwiDeskCore/Tiling/DragMarkerView.swift"
  # The overflow mark (#2235) wears the shelf's look — its glass,
  # rim and bar font — and feeds the hover peek; its driver reads
  # the gate.
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  # The pocket stands on KiwiShelf and feeds the peek (#2678).
  - "Sources/KiwiDeskCore/Borders/Pocket*.swift"
  - "Sources/KiwiDeskCore/Bar/PocketHandleView.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Borders/StickyMarkPlate+Glass.swift"
  # The Space slide's plates (#1956, #2524): KiwiHub's glass on
  # KiwiHub's leaf, wearing the Fill under the toggle (#2569).
  - "Sources/KiwiDeskCore/Animation/SpaceSlideOverlay+Plates.swift"
  # ...and the sites that decide their glass through the gate.
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+DragMove.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide.swift"
---

# Bars (App Bar & Space Bar overlays)

Canonical for this subsystem (AGENTS.md §5 indexes it).

Contents — one line per `##` section; a new section adds its line:

- The bars sit on KiwiShelf, one shelf per edge (#1517, #1731)
- One shelf panel per area and edge draws the plate; the bars draw sections
- A look card hosts the live shelf, never a sketch (#3777)
- The pocket is a shelf section (#2678)
- Overflow fades, follows and pages through one home each
- A bar item's title is SHOWN on two channels: drawn and announced
- A Space Bar glyph is a click target the item owns (#1528)
- A bar's right-click menu is one row list (#1518)
- A Space wears one marker, drawn after its identifier (#1790)
- A per-display bar answers the SHOWN question, never the render one
- The bars start motion in one home, and that home gates it
- A stored Fill becomes a colour on glass in ONE place
- A Space Bar text glyph is framed through the one `BarTextGlyph.frame`
- An App Font glyph is drawn through an app name
- A bar image from a symbol name goes through `SymbolImage`
- A bar badge paints through `BarBadgeFace`
- An indicator's weight comes from the shelf, never a literal
- The shelf's border is painted in one place
- An item's content is sized to the content depth, never the thickness
- Bar text takes its face from `BarFont`, never a system call
- The App Bar's row reorders; its floats do not (#1826)

## The bars sit on KiwiShelf, one shelf per edge (#1517, #1731)

The look both bars share is KiwiShelf's
(`TilingSettings.kiwishelf`); the EDGE is each bar's own
(`space_bar.edge`, `app_bar.edge`). On one edge the two are one
fused shelf; on two edges each bar is its own shelf, and two bars
are never stacked on one edge (`ShelfSplitGeometryTests` ▸
`edgesPerMode`). A field both bars read, stored
twice, was a question the user answered twice. The argument is
`docs/design-decisions.md` ▸ One shelf holds both bars, and its
#1731 amendment. Obligations:

- **Store a bar field in exactly one of `KiwiShelf`,
  `SpaceBarStyle` and `AppBarStyle`.** A value both bars must
  agree on — the strip's depth and look, the alignment, the item
  gap, the font size — is the shelf's, and the edge is each
  bar's own (#1731); a value each bar may
  set for itself is that bar's style, even where both bars spell
  it alike (an indicator, a colour). A shelf field takes **no
  per-layout override**: `LayoutAppBar` mirrors `AppBarStyle`
  and nothing else. `KiwiShelfParityTests` ▸ `looksAreDisjoint`
  reds a name on the shelf and on either style, and
  `AppBarParityTests` ▸ `propertyParity` a `LayoutAppBar` field
  that is not `AppBarStyle`'s; whether a NEW field is shared or
  a bar's own is review's, since no guard can tell. **And a new
  field is ruled for the looks (#1684)**: styling — how the same
  items look or where they sit — joins `LookKeys.styling`,
  functionality or a field left alone joins `LookKeys.leftOut`
  with its reason, a colour joins `ColorPaletteKeys`, which a
  look carries whole (#1752); a styling path, a colour or a key
  of the exported look file is a gallery change too
  (profiles.md ▸ the look library); the owner's test
  and the argument are `docs/design-decisions.md` ▸ A look is
  KiwiShelf's styling. `LookKeysCensusTests` reds an unruled
  field of `KiwiShelf`, `SpaceBarStyle`, `AppBarStyle`,
  `BorderStyle` or the `gap` group (#1739); which home is right
  is review's. **A write `ShelfLook.apply` makes beyond a look's
  keys joins what `KiwiCore.unpainted` returns** (#1720), or the
  tour's Revert leaves it behind: `ShelfPaintRoundTripTests` ▸
  `revertRoundTripsEveryLook` reds one that reaches a glass leaf
  or a per-layout App Bar override; a write elsewhere owes that
  fixture the field. The per-layout indicators it clears are the
  one `TilingSettings.layoutIndicatorLeaves`, which wearing the
  shared look keeps (`LookBody.worn`, `isWorn`) and the undo
  restores (#2368, `SettingsLiveFollowerTests`).
- **Retire a bar verb by adding it to `APIReference.retired`**,
  naming its replacement or nil, and never by an alias (AGENTS.md
  §5). A field the shelf migration moves joins
  `ConfigMigration.shelfMovedKeys`, which the retired list
  derives its setter spellings from, so a verb and its stored key
  retire together. `KiwiShelfRetiredVerbTests` holds the list:
  ▸ `replacementsAreLive` that every replacement is dispatchable,
  ▸ `retiredAreUnregistered` that no retired name is still
  registered, ▸ `retiredCallIsAnIssue` that `init.lua` reports
  one as its own Config Issue. Answer a retired verb at the head
  of `dispatchCommand`, never in a prefix arm
  (`RetiredVerbDispatchTests` ▸ `executeNamesTheRetirement`).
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
  of screens outside the scope and moves no screen in it — so a verb or Settings write of a
  screen's edge equal to its bar's stores nothing for that
  screen, an entry a look leaves equal stays a pin, every
  judgement reads the edges screens draw (`edge(on:)`)
  (`ScreenEdgeTests` ▸ `judgementsReadDrawnEdges`), and no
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
- **A Show or Reveal value that plays as another, or has no
  effect, is answered by the one `TilingSettings.effect(of:)` (#3066
  ruling 4)**: Settings' note under the row maps its `SettingKey`
  through `SettingEffectCoverage` and keeps only the sentence, and
  the setter's change report carries the same verdict, which the CLI
  and `kiwidesk mcp` narrate through the one `SetterNote`. A new
  such reason joins `SettingEffect.Reason` with its `EffectLeaf` and
  its `SetterNote.cause`, or its gate key joins
  `SettingEffectCoverage.noSetterNote` with its reason
  (`SettingEffectCoverageTests`, `SetterNoteTests` ▸ `wiring`). A
  note drawn under a row with no census gate is outside that census
  and is review's.
- **Fold each bar's own visibility into its edge inside the one
  `barEdges(space:app:)` (#761)** — the Space Bar's stored value,
  and the App Bar's for the layout being laid out, read through the
  one `appBarVisibility(in:)` — and never link the two values.
  An edge two bars share reserves for its more present RESERVING
  bar (`ShelfEdge.reservation`: `always` over `auto` over
  `hidden`, so a `hidden` bar's `reserve` reserves nothing), and an
  `auto` or `hidden` edge nothing (#3349), save
  where the pocket rests (▸ The pocket is a shelf section); what a
  bar shows at rest beside its sibling is the one `ShelfEdge.shown`,
  never a comparison at a call site. The fold reads stored values,
  never what a layout draws, so a layout switch moves windows only
  where the two layouts' App Bar values differ; a reveal is an
  overlay that redraws the bars through `updateBars()` and never
  retiles (`BarAutoHideFoldTests`, `ShelfAutoHideCoreTests` ▸
  `actionRevealsWithoutARetile`). **A reveal names a bar**
  (`ShelfRevealer.Key`): a shortcut shows only its own, a `hidden`
  bar's target has no approach, and the bars an edge draws this
  pass are the one `ShelfRevealer.drawn`, which the live plan hands
  `shelfPlans` (`ShelfRevealPerBarTests`). A shortcut on a bar
  that reads `always` — stored so, or `auto` beside an `always`
  sibling, judged by the one `TilingSettings.autoReadsAlways`,
  which Settings' note asks too — refuses through the
  refusal-pill door's shelf twin,
  `flashRefusalPill(near:on:edge:text:symbol:)`; a `hidden` bar's
  timed pin ends hidden, since no hover can retract it. A
  shortcut's pin is the one phase that outlives its target: `sync`
  keeps it across a pass that files no such bar (a Space whose
  layout has none) until the next toggle, its timeout, or the bar
  filed on another edge of its screen, and `pinEnded` drops it
  unseen; a pin with no timeout on a screen that left stays until
  `stop()`, the accepted residue, since a toggle needs a target.
  A reader asking about a bar drawn this pass, or a
  sibling's, filters on `targets`, as `yields` does, never on the
  phases alone (#3481, `ShelfRevealPinCarryTests`). **A
  window drag's move opens only an `auto` Space Bar** — its push
  or approach dwell, never the drag's start — and holds or retracts
  any shown bar as a move does; the revealer's own monitors hear
  it through the one `ShelfRevealer.heard` mask, never a second
  monitor or tap, and a left drag counts only while the core's
  one `windowMoveInFlight` — the pocket plate's move verdict asked
  of the live gesture — says a window moves, never a re-derivation
  in the revealer
  (#2795, `ShelfRevealDragTests` ▸ `dragLeavesTheAppBar`,
  `ShelfRevealDragTests` ▸ `nonWindowDragIsUnheard`,
  `ShelfRevealDragTests` ▸ `moveEndsWithItsGesture`,
  `ShelfRevealWiringTests` ▸ `liveArmsHearTheDrag`,
  `ShelfRevealWiringTests` ▸ `windowMoveIsWired`).
  Whether a hiding bar is shown is asked of `ShelfManager.reveal`
  per bar in `updateBars()`, and a second shown-answer
  beside it is review's; a FORCED reveal is the revealer's one
  `heldOpen`, read only inside `reveal(of:)`, session-only,
  refusing a shortcut while set and released by its owner on
  leaving and by `stop()` — the tour's looks step its one
  holder, through `KiwiCore.holdBarsRevealed` (#2515,
  `ShelfRevealHoldTests`, `OnboardingBarsTests`); its pointer monitor and location are
  seams both `makeTestCore` twins pin (`MouseButtonSeamGuardTests`,
  `ShelfPanelPinTests` the handle panels), the handle lets
  the mouse through (`ShelfAutoHideCoreTests` ▸
  `handleIgnoresTheMouse`), and its timings are
  `ShelfRevealerTests`'. **What holds a reveal although the
  pointer left is the one `ShelfManager.surfaceHolds`** — the peek
  anchored on that shelf's panel, or a menu anchored on it — wired
  once in Bootstrap, and a new surface a shelf opens joins it there
  (`ShelfAutoHideLifetimeTests` ▸ `menuHoldsItsShelf`,
  `ShelfRevealWiringTests` ▸ `holdIsWired`). **`updateBars()` hands
  the revealer its hiding shelves before `syncShelves`**, on both
  paths, since a kept hiding shelf's panel is judged against this
  pass's targets (`ShelfRevealWiringTests` ▸ `revealerSyncsFirst`,
  `ShelfAutoHideLifetimeTests` ▸ `keptBetweenReveals`). **Place
  an Auto bar's handle and its approach through the one
  `KiwiCore.HidingShelves.target`** (#3349): the handle along the
  bar's drawn run, against the screen side of the shelf's area
  (`ShelfHandleSpec.frame`), never a fixed band or the whole edge;
  the approach about it (`ShelfReveal.approach`), cut where two
  bars' runs meet so a point opens one bar, and over a maximized
  window reaching in only to the handle's hover band (#3346); a
  `hidden` bar has no approach, and a hidden bar whose edge sibling
  shows by HOVER yields, its handle standing aside, while a sibling
  its key pinned leaves it live (#3512, `ShelfKeyRevealHandlesTests`;
  the Pocket's tab keeps its slot through its own band, ▸ A reveal
  never brings the pocket; `ShelfHandleStripTests`,
  `ShelfRevealPairTests`; the argument is
  `docs/design-decisions.md` ▸ A shelf can hide). **Place a revealed
  bar in its slot of the one arrangement of the bars resting on
  the edge** (`ShelfEdge.resting`, cut by
  `ShelfArrangement.keeping`), which the handles, the landing and
  the hold read as `ShelfPlan.resting`; ask which bars rest as a
  handle of the one `ShelfEdge.handled`, never a filter beside it,
  and never place a revealed bar a second way (#3359,
  `ShelfLandingTests`, `ShelfHandleWiringTests` ▸
  `holdIsWhereTheHandleRan`). Stand the front-app segment down
  while an App Bar on its screen is drawn or rests as a handle, on
  any edge, asked of every plan's `ShelfPlan.resting`, never per
  edge (`ShelfLandingFrontAppTests`). **The handle
  reserves nothing**: `ShelfReservation` takes no hiding edge, and a
  new input that would reserve for an Auto bar is a ruling
  (`BarAutoHideFoldTests`). Whether a bar yields is the revealer's
  one `ShelfRevealer.yields`, which the pointer and the handle both
  read; a second placement or yield beside them is review's.
  **Ask whether macOS owns an edge only through the revealer's
  `macEdges` seam over `MacEdges`**, read once per approach entry and
  never cached past its leave: the Dock through `MacEdges.dock`, the
  menu bar through the one `GeometryUtils.menuBarAutoHides`, never a
  Dock or `_HIHideMenuBar` read of its own; both `makeTestCore` twins
  pin the seam `.none` (`MouseButtonSeamGuardTests`), and a pointer on
  the outermost row of an edge macOS owns cedes the approach,
  cancelling every timer of the revealer's until the pointer leaves
  it (`ShelfRevealApproachTests` ▸ `macOSEdgeCedes`,
  `ShelfRevealApproachTests` ▸ `dockEdgeIsRead`). **A push counts
  only on a free edge: one the handle's area touches and no other
  screen continues past along the bar's run** — a production
  approach is built through the one `ShelfRevealer.Target.along`
  — the memberwise init is private, and a `hidden` bar's target
  takes `Target.hidden` —
  and the neighbour test is the one `HidingShelves.continues`,
  handed the run (`ShelfHandleEdgeTests` ▸ `innerEdgeIsNoPush`,
  `ShelfHandleEdgeTests` ▸ `filingAsksTheNeighbours`). **Write
  the approach state — `fills`, `ceded`, `owned` and the timers —
  only in `Bar/ShelfRevealer*.swift`**; a reader elsewhere reads, and
  a writer outside them is review's. Report a cleared fill through
  `onChange`, whether the phase changed or not (#3383,
  `ShelfRevealPocketKeyTests` ▸ `clearedFillReports`); `sync`'s
  forget reports nothing, since it runs in the pass and a key it
  forgets is no handle the pocket reads a fill for. **An approach shows itself
  only as the spec's one `fill`** (#3360): stamped by the revealer's
  `now` at the event that set it — the entry, or the rest on the
  `ShelfHandleSpec.hoverBand` that hurries it — and run by the view
  for its `length`, never against a clock read at draw time; a bar's
  runs through the one `BarMotion.playHandleFill`, which plays under
  Reduce Motion and steps to full under a zero reveal length —
  Off or the Reveal off (#3471). The handle peeks nothing and carries no
  label or count (#3349, amending #2567), and draws no glass
  (`ShelfRevealApproachTests`, `ShelfHandleFillTests`). **The
  pocket's handle is the revealer's one other member**
  (`ShelfRevealer.Key.pocket`, #3368), and a reader of the revealer's
  keys states whether it means the pocket: `yields`, `hasTarget` and
  `heldOpen` and the `holds` of a retract leave it out
  (`ShelfRevealPocketKeyTests`), while `moved`'s drag leave and
  `stillApproaching` take it in as they take an App Bar, and a new
  reader joins one side of them; a pin, and so `pinEnded`'s hold,
  is a bar's alone, since the show/hide action finds its key by its
  bar. The revealer hears a move from two doors: its
  `heard` monitors and the pocket panel's `onMove`, which Core
  hands on with `MouseTracker.leftButtonHeld` as the drag, since the
  monitors miss
  KiwiDesk's own panels while another app is active; a moved point
  delivered twice is harmless, the entry setting its fill once. How
  the pocket reads its fill is [borders.md](borders.md)'s ▸ the
  pocket's handle. **Ink a
  handle and the pocket's tab through `ShelfHandleSpec`'s one
  `restColor`, `fillColor` and `hairlineColor`** — over the one
  `ShelfHandleSpec.ink(hex:)` (#3357, #3514): the fill the ink
  itself, Automatic the label ink, at its own alpha; the rest the
  ink mixed `restMix` toward the tone the one `isLight` pivot gives
  the hairline, alpha kept — a
  core capsule inset `ShelfHandleSpec.hairline` in a neutral hairline
  capsule, the one `ShelfHandleSpec.depth(of:)` deep, which is
  `kiwishelf.handle_thickness` (#3451, `HandleThicknessWiringTests`),
  split by the one `ShelfHandleSpec.parts` and rounded by the one
  `ShelfHandleSpec.radius(of:)`, flush on the edge (#3361, #3366;
  `ShelfHandleFillTests` ▸ `twoTone`), its body attached under the
  view that draws, which only a pixel read proves
  (`ShelfHandleDrawTests` ▸ `handleDraws`) — never the bar's own ink
  or the Fill, both
  handed `kiwishelf.handle_color` by the one
  `ShelfHandleSpec.restHex(of:)`, never a colour of the tab's own
  (`ShelfHandleFillTests` ▸ `hairlineIsNeutral`,
  `PocketTabInkSeamTests`, `ShelfHandleColorTests`,
  `ShelfHandleColorWiringTests`).
- **A `ColorPaletteKeys.adaptive` path takes a
  `ColorPaletteKeys.bundledPaint` entry, and every bundled palette
  paints it from that source through `ColorPalette.bundledPainted`,
  or from the duty shade `ColorPaletteKeys.handleShades` names for
  that source (#3514), never a hand-spelled JSON value** (#3377,
  `ShelfHandleColorTests` ▸ `bundledPalettesPaintTheAccent`). A
  source it paints the handle from clears the core-vs-hairline
  lightness floor measured through `ColorVision`
  (`ShelfHandleColorTests` ▸ `bundledHandleClearsTheHairline`).
  A new entry owes stored files the crossing #3409 gave the
  handle, a step of its own with its own frozen palettes, or every
  upgraded set wearing a bundled palette reads as custom
  (`HandleStampMigrationTests`).
- **A retune of a value a bundled look carries owes stored files a
  `ConfigMigration` step, or an owner ruling refusing one recorded
  in `docs/design-decisions.md`** — a `Resources/Looks` `style` or
  `colors` entry, a colour of a bundled palette, or a `KiwiShelf` or
  starter default Glass derives through `LookCatalog.defaultLook`.
  `ShelfLook.match` compares the whole styling, then the colours, so
  without either every upgraded set wearing that look marks none or
  reads as edited (#3586 refused one, `HandleThicknessTests` ▸
  `storedThicknessStays`). No scan sees a retune; it is review's.
  The step goes through `ConfigMigration.rewritingWornLooks` and
  `wears` — `wearsPalette` for a palette's colour — with its own
  formats, never a copy of their walk, and matches the look as last
  shipped, through an earlier step's frozen values where those stand
  (#4080, #4090, `LookColorsMigrationTests`).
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
- **Place every bar along the edge through the one
  `ShelfArrangement`** — the live drivers through
  `KiwiCore.shelfPlans`, and the Settings preview and the
  alignment note by asking it too
  (`ShelfArrangement.spaceBarMoves`), never by arithmetic of
  their own: a picture that places the bars by hand can claim a
  placement the engine does not make (gui.md, #702). The same
  holds for the corner of a split pair: the preview gives it to
  the first of `barEdges(space:app:)`, as `ShelfGeometry.strips`
  does (`BarsPreviewCornerTests`). The Space
  Bar's front-app segment stands down on the same App Bar content
  the plan is built from. `ShelfArrangementTests` holds the rule,
  `ShelfDriverTests` ▸ `bothBarsShareTheStrip` the disjoint
  segments and ▸ `frontAppYieldsToTheAppBar` the stand-down; no
  suite scans the Settings tree for a hand placement, so the GUI
  callers are review's.
- **The front-app segment's length is its fixed name slot,
  never its name** (#2086): `frontExtent` and the name's frame
  read the one `SpaceBarOverlay.titleSlot`, the title cap in the
  bar font, so a focus change moves no frame — the chip ending at
  the slot's end (`frontNameEnd`), never the name's, and a short
  name drawing right after the icon through `BarTitleSlot.span`,
  the two centred in the fixed length by `BarTitleSlot.centring`,
  and the move on a title change is a snap, never a glide —
  review's, since no suite times it (#2587, #2643). A show that
  keeps every frame — `keepsGeometry`, which compares the front extent
  beside the item lengths — redraws content alone
  (`redrawContent`) and never the frame pass; a new stored field
  of a show is classified as compared there or content-only, and
  a content redraw lands a full render's frames
  (`ContentRedrawCensusTests`, `FrontAppFixedLengthTests`). Its
  name's cut reads the CURRENT scroll offset, which a manual
  scroll moves without a render.
- **An App Bar slot's title length is the same fixed slot, never
  a title** (#2545): `autoSlotWidth` and the item's label read
  the one `AppBarOverlay.titleSlot` — `title_cap` through the
  shared `BarTitleSlot`, which the front-app slot takes too — so
  a rename moves no frame, the title placed by the same
  `BarTitleSlot.span` and the icon, drawn title and count badge
  centred between the insets, the half-moon hanging before the
  icon outside the centring (#2643). **The item's drawn span
  (`HorizontalPlacement.span`, which `drawnSpan` and the section's
  `contentFrame` read) takes the title at its full slot, never the
  drawn title**: a content redraw never rewrites `contentFrame`,
  so a span that followed the title left the divider and plate
  stale after a rename (`AppBarTitleSlotTests` ▸
  `redrawMatchesAFullRender`). A
  show whose titles alone changed — `AppBarOverlay.keepsGeometry`
  — redraws content alone; a new stored field of a show or an
  item is classified as compared there or content-only, and a
  content redraw lands a full render's frames
  (`AppBarTitleSlotTests`, `AppBarGlyphLayoutTests` ▸
  `titlesDrawInTheFixedSlot`). A Settings preview that draws an
  App Bar title frames it at the same `BarTitleSlot` length,
  centred with its icon as the live bar draws it, read at the
  frame's own font size (`TitleSlotPreviewTests`); a preview
  strip with no room for titles draws its mock items' icon alone
  and measures that glyph as drawn (#2781,
  `MockAppItemLengthTests`). **A vertical App Bar slot's length
  is the one `AppBarHalfMoon.verticalSlot`**, the content square
  with the half-moon's reserve at both ends, which the item's
  centred icon needs to sit even; never the content depth plus a
  reserve spelled beside it (#3387, `AppBarHalfMoonTests` ▸
  `sideBarPillIsSymmetric`).
- **Refresh both bars through the one `KiwiCore.updateBars()`,
  never a single-bar sync.** It builds each area's plan once
  from both bars' content and syncs both managers from it, so a
  change to either bar's need moves the other in the same pass;
  a path refreshing one bar leaves the other in a segment the
  plan no longer gives it. `BarsRefreshSeamTests` holds both
  managers' `sync(` to `KiwiCore+Shelf.swift`, and
  `ShelfDriverTests` drives the pair through it.
- **A show whose input repeats draws nothing, so everything a
  draw reads belongs IN the compared input — the shown value or
  the one `BarDrawEnvironment` — and a path that LEAVES views
  where a draw of the same input would not put them invalidates
  its overlay (#1901).**
  A Space switch refreshes the bars from its retile, its focus
  report and its activation, and on the device each repeat cost a
  full render (~46 ms) until the two bar overlays and the shelf
  compared what they were handed with what they last drew. A
  draw-time read outside the input — Reduce transparency, the
  installed fonts, the system accent, the UI language, the
  primary screen's height the panel is flipped against — leaves
  the old drawing standing. The App Bar drop is the one path of
  the second kind: its hand-set frames survive a refresh that
  repeats its input, so it invalidates and redraws itself when
  no refresh drew. A manual scroll, a glide or a fade moves
  views too and owes nothing — a redraw of the same input puts
  them where they already are. Finding a NEW draw-time read is review's: the
  suites hold the ones the environment carries and the drop
  (`BarRenderSkipTests`). Keep the input comparable, which is why
  the bars' app icons come from the one `BarIconCache`: a fresh
  `NSImage` per read never compares equal and costs a
  LaunchServices round trip besides. Any other Core surface that
  draws an app's icon reads it there too, since an app activation
  makes every retained `NSRunningApplication` read again (#1936,
  `AppIconSourceSeamTests`).
- **Reuse a Space item's glyph and badge views slot by slot,
  and mint a state badge only where it is drawn (#1942).** A
  switch that changes no app list then mints nothing; a walk and
  a slot handed another Space re-mint, since a reused glyph would
  finish motion it never started. `SpaceBarItemReuseTests` ▸
  `switchKeepsViews` pins one item's subview identity and
  `SpaceBarItemReuseRenderTests` ▸ `switchMintsNothing` the same
  through `SpaceBarManager.sync`.
- **Stand a bar down through the one
  `KiwiCore.shelfStandsDown(on:)`**, read once per display in
  `updateBars()` for both bars — a native-fullscreen Space
  (#670) or a window filling that screen in FRONT (#1787) —
  never a user-space read beside it, which hides on the first
  and draws over a slide show. The cold-start App Bar
  (`appBarFallback`) is the one exception: it runs before any
  display is published, with no display to ask about.
  The verdict is the covered screen alone, `overlaysStandDown`,
  which nothing else asks (`ShelfStandDownSeamTests` ▸
  `overlaysHalfHasOneReader`); KiwiVision's plate files the bar
  pass's set (#3061). **A maximize is no stand-down (#3346): read
  its bars Hidden, and its Pocket as below, through the one
  `KiwiCore.shelfSettings(on:)` door**, which asks
  `KiwiCore.screenMaximizes(on:)` beside #3151's tiling-off tick,
  never a maximize read inside `shelfStandsDown`
  (`MaximizedReaderCensusTests` ▸ `shelfAsksTheMaximize`,
  `MaximizedBarsTests`). **Ask "is this screen maximized" through
  that one `screenMaximizes(on:)`** — a Maximize over the shelf
  (`showsMaximized`) or a maximizing Monocle — the shelf, its
  bands and the overflow marks alike, never a spelling of its own.
  A Height or Width Maximize reads them so
  only where its issued frame covers a shown bar's strip, reserving
  or not, through the one `KiwiCore.reachesShelf` inside
  `showsMaximized`; never a second "does the fill reach a bar" read
  beside it (#3062, `FullscreenStandDownTests` ▸
  `directionalReachIsWired`). The verdict stays per screen, not per
  edge. The overflow marks still stand down under a maximize, on the
  bar pass's own set (`OverflowMarkPanelSeamTests`). **Read
  `kiwishelf.maximized_visibility` only through
  `TilingSettings.maximizedRevealLive`, and which bars a pointer
  brings in over a maximized window only through
  `maximizedHoverBars(in:)` over it**, per screen through
  `KiwiCore.maximizedHoverBars(on:)`, handed to the revealer's
  filing alone — never to `layoutBounds`, so a maximize never comes
  out of the bar reading as `.auto`, which a layout would read. A
  stored Hidden bar gets no handle, and the tiling-off tick
  wins over it (`MaximizedBarsTests`). **A bar revealed over a
  maximized window comes in alone** (#3432, retiring #3346 ▸ 8):
  no reveal brings the Pocket, and a reader of whether it stands
  takes `pocketStands(on:)` or the pass's slots, never
  `pocketRests(on:)` alone (`FullscreenStandDownTests` ▸
  `maximizeRevealLeavesThePocket`; `MaximizedBarsTests` ▸
  `revealsAnything`, which counts no Pocket). **Read the Pocket
  over a maximized window through the one
  `TilingSettings.maximizedPocketVisibility`** (#3523) — Auto, its
  handle at the screen edge, while its own Show is not Hidden and
  the reveal is live, else Hidden — which
  `hidingEveryBarForMaximize` applies and `pocketRests(in:)`,
  `pocketRest(in:on:)` and `someHandleRests` read for a stored
  answer, never a restatement of its condition beside it
  (`MaximizedBarsTests` ▸ `pocketFollowsTheBars`,
  `MonocleMaximizeBarTests`).
  **A maximizing Monocle (#2976) is no stand-down**: a bar's
  VISIBILITY answered for a mode is read through the one
  `TilingSettings.barVisibilities(in:)`, which reads both bars Hidden
  there, never a stored visibility value beside a mode — whether a
  layout carries an App Bar at all stays `appBarVisibility(in:) !=
  nil` — so a shortcut, the slide and the cues keep working and the
  Hidden reading beats an Always sibling. A per-screen pocket answer
  is read through the one `KiwiCore.pocketRests(on:)`, never the
  global `pocketRests` beside a screen
  (`MonocleMaximizeBarTests`, `MonocleMaximizeWiringTests`); a new
  reader routing beside either is review's, since nothing scans for
  it.
  **A Space with tiling off never stands the shelf down; where
  its `tiling.off_hides_bars` tick resolves on, every bar and the
  Pocket read Hidden** (#3151), so a shortcut still shows one. The
  tick resolves the profile's own value, else the app-wide base,
  through `TilingToggleSettings.offHidesBars(base:)` (#3089), read
  only by `KiwiCore.tilingOffHidesShelf(on:)` inside the one
  `KiwiCore.shelfSettings(on:)` door. A reader of a screen's bar or
  Pocket visibility in Core takes that door, never `tiler.settings`
  or the edge-only `settings(on:)` (`TilingOffBarsHiddenSeamTests`,
  whose `allowed` map is the one copy of who reads beside it). Off
  the stand-down, the Space slide and the Space, layout and Desktop
  cues play on such a Space, as beside any Hidden bar
  (`TilingOffBarsHiddenTests`).
  `ShelfStandDownSeamTests` holds the bar-building files to that,
  its `allowed` map the one copy of who is exempt;
  `FullscreenStandDownTests` ▸
  `presentationInFrontStandsShelfDown` holds both bars through
  it. **Read its user-Space half from the verdict a Desktop
  reading filed** (`DesktopMemory.shownUserSpaces`), never two
  WindowServer round trips per pass, and let a screen no reading
  named read live, through `DesktopMemory.liveSpaceIsUser` alone,
  which both `makeTestCore` twins pin to true (#2937,
  `ShownUserSpaceSeamTests` ▸ `liveReadIsPinned`). Every event that can change which Space a
  screen shows files that verdict from its reading or drops it —
  the switch handler at its head, boot, a display change and the
  monitor change's reading — while a query taking a reading owes
  nothing (#2667, `ShownUserSpaceTests`,
  `ShownUserSpaceSeamTests`). **A cue the
  shelf would sit beside — the Space, layout
  and Desktop cues — stands down through the same verdict**,
  never a part of it such as `showsPresentation`, which a
  new stand-down case would leave behind (#2348,
  `ShelfStandDownSeamTests` ▸ `cuesAskTheStandDown`). A bar's
  show/hide refusal is no such cue: it answers the stand-down
  with its own pill, ahead of every other reason (#2775,
  `ShelfRefusalPlaceTests` ▸ `standDownRefusesFirst`).
- **Keep a bar's `naturalLength` equal to what its render
  draws** — the need the plan hands `ShelfArrangement` restates
  the render's padding, so a change to either side moves both:
  handed a segment exactly that long, the run fits with no fade
  and its plate reaches the segment's GUTTER-side end, the Space
  run's outer `pad` the one slack allowed where `item_gap` is
  below it. `ShelfNeedParityTests` holds both bars to it, both
  placements, a gap each side of the pad.
- **Add at every item-length site the end inset its layout adds,
  through the one home** (#1763): a rounded end's clearance is
  `KiwiShelf.endClearance`, handed the item's own cross offset,
  and which ends draw rounded is the one
  `KiwiShelf.roundsItemEnds`, fed the run place the render flags
  its views with (`runPlace`), never a second reading — so a
  Space item's `autoLength`, the front-app chip's extent and its
  title's cap, the App Bar's slot and the Settings preview's need
  each add what their layout draws. `RoundedItemEndPadTests` ▸
  `boxedItemMeasuresWhatItDraws` and `RoundedItemEndPadTests` ▸
  `plateItemsPadOnlyTheRunEnds` hold the Space item,
  `RoundedItemEndPadChipTests` the chip and the App Bar, and
  `ShelfStripPreviewTests` ▸ `needCarriesPipClearance` the
  preview, `SpaceItemLengthTests` its labelled Space items
  (#2890); a new item type owes one of them a clause. The
  vertical App Bar takes no inset, by the owner's ruling on #1763.
- **Collapse a Space item once, in
  `SpaceBarOverlay.Item.collapsed(to:)`, applied by the item
  builder after the `hide_empty` verdict** (#1683) — never in a
  render or a preview, since the plan measures the builder's
  items and a collapse decided anywhere else draws a run the plan
  did not reserve. A collapsed item's count is a disc on the
  identifier's cell and adds no length, so the length and the
  layout both measure the identifier alone.
  `SpaceBarCollapsedRenderTests` ▸ `discRidesTheIdentifier`
  holds the disc inside the planned length; that no other site
  collapses is review's. The run's glide on a
  switch goes through `BarMotion` like every bar motion, its box
  glass travelling with its item (`SpaceBarGlideWiringTests`).
- **Key the App Bar's item views, their box glass and the members
  still gliding by WINDOW, never by position** (#1831): a group's
  fold or release is then a glide of the same views, and each
  glass stays paired with the window it hosts, so no view moves
  between glasses (#1315). On a boxed glass run only content
  crosses: a folded member leaves its glass at once, and a
  released one travels bare (`glidingIn`) until the latest
  glide's landing re-renders it into its glass — the host change
  that arm names. `AppBarGroupGlideTests` holds the mapping,
  ▸ `glassRunMovesContent` the pairing and ▸
  `landingLeavesNoGlass` that no render mints a second glass. A
  render that folds or releases runs its item frames AND its
  glass hosting on the one plate glide the shelf re-places the
  section on, both passes taking the one groups-or-not choice
  (`AppBarGroupGlideDispatchTests`).
- **A bar joining or leaving a fused shelf never budges its
  neighbour: on a new slot the neighbour's run, items, box glass
  and float break SNAP, and the shelf's glide of the section is
  the one motion** — a piece gliding inside a section the shelf
  re-places starts displaced and counter-glides. Save a fold or a
  release, which rides the shelf's glide (#1831).
  `AppBarLandingTests` ▸ `newSlotSnapsTheItems` and
  `AppBarLandingTests` ▸ `newSlotSnapsTheBoxes` hold the App Bar;
  a new piece in the run owes the same snap, which is review's.
- **Stand what a glide or fade will read from and COMMIT it
  through the one `BarMotion.standCommitted`, before the group
  that reads it** (#1838) — a section's glide start in
  `standGlideStarts`, a shelf's transparent first show.
  The animator starts a frame glide from the layer's last
  COMMITTED presentation, never from a frame written in the same
  pass: a start stood at 569 glided from 0 until the
  `CATransaction.flush()` behind it (device, 2026-09-30), the
  content jumping aside first. Compute where a start is through
  `ShelfOverlay.glideStart`, never beside a call site: content that keeps its
  offset inside
  the section glides from the old frame, size included; content
  re-anchored in its slot starts at the new size placed where it
  was drawn, since the old bounds would clip it; and a slot that
  did not change moves the section not at all — its row
  re-centring inside the whole strip is its own render's, and a
  start that held it slid the section in from the side (device,
  2026-10-01). `ShelfSectionGlideTests` holds the three; that the
  start is flushed is review's, since no headless render reads
  the animator's from-value. **Stand nothing where nothing joins
  and no start differs from where its section stands** (#1942):
  the flush lays out every bar view synchronously, so the one
  `standWrites` list decides both whether to stand and what to
  write (`ShelfStandSkipTests` ▸ `unchangedSlotSkips`). The
  glide's length is the user's
  `animations.expand_duration`, `BarMotion.shelfGlide` set in
  `updateBars()` (`ShelfGlideSettingsTests`).
- **A section joining a fused shelf grows out of the section it
  joins and a leaving one shrinks back into it, its content held
  where its slot lays it (#3386)**: its frame origin less its
  bounds origin stays its slot's on every frame, so a write of a
  section's frame on the strip moves both through the one
  `BarMotion.setFrameHoldingContent`, its origin read from the one
  `ShelfOverlay.restingOrigin`, and every path that adds a section
  root to a strip writes that origin, since a leaver removed before
  it lands keeps a stale one (`ShelfJoinerInPlaceTests`); **a shelf
  shown at
  rest on an edge of its own fades in and out, plate included**
  (owner ruling, #1838) — a revealed one takes the reveal's motion
  (below). The fade-out keeps the panel until it lands,
  a show meanwhile fades it back, the shelf reports leaving
  exactly once, and `ShelfManager` retires it only then
  (`ShelfFadeTests`). The Space Bar's front-app segment, joining
  or leaving a SHOWN bar, grows and shrinks the same way inside
  its section, its content collapsing toward its leading edge: it
  grows out of the run's end on the plate glide and shrinks back
  into it (`SpaceBarOverlay+FrontGrow`), its glass cutting, its
  windows dropped as a target at once, and snapping where no glide
  plays; each leave is stamped and only its own landing — through
  the overlay's `afterFrontGlide`, never a timer beside it —
  hides it, and a drawn segment is always opaque; a focus change
  inside the glide snaps the segment, accepted; the first show
  after a hide lands it (#1903,
  `FrontAppGrowTests`; the motion itself is review's and the
  device's, since no headless render reads the animator).
  Never hold a strip reserved for a shelf that is fading
  out:
  the windows take it the instant the switch lands and the fading
  shelf draws over their edge.
- **A Space switch DISSOLVES the App Bar's row, both rows fading
  from the first frame, the old over `BarMotion.dissolveOutShare`
  of the glide** (holding the new row back left the boxes empty
  between; owner, device 2026-10-01) — keyed on the Space
  `AppBarManager` hands
  `show`, never a close within a Space, never the first show
  after a hide, which LANDS its run and items rather than sliding
  them in (`AppBarLandingTests`). A section wanted again before its
  leave lands leaves `leavingViews` and stays on the strip
  (`ShelfFadeTests` ▸ `reWantedSectionStays`).
  On a boxed glass run each box dissolves as ONE unit with its
  tint, the fade on the `GlassBoxHost` the pair is minted in and never
  on the glass — a glass's own alpha shows the tint behind it
  bare (device, 2026-10-01 and 2026-10-08) — and no box resizes,
  since its content re-lays every frame (#1842,
  `AppBarDissolveTests`). A box glass never leaves the
  `GlassBoxHost` it was minted in: a drag moves and fronts the
  host, and a box leaves only through `GlassBox.drop`, since the
  host is found through
  the glass and a glass moved out leaks it and fades bare
  (`AppBarBoxHostTests`). A bar
  manager hides its display's overlay and never drops it — a bar
  coming back is the same section re-shown — retiring only a
  display that left (`BarManagerKeepTests`); its `hide()` tears
  nothing down and a hide of a hidden section writes nothing,
  since the shelf draws a leaving section until its leave lands
  (`ShelfFadeManagerTests` ▸ `hiddenSectionKeepsItsViews`,
  `hiddenSpaceBarSectionKeepsItsViews`,
  `refreshKeepsTheLeavingSection`); and a shelf fade-out already
  running is never restarted by a later refresh (`ShelfFadeTests`
  ▸ `repeatedHideKeepsTheLanding`) — both were how a lone shelf's
  appear took the fused join arm and flew in. A leave stamps its
  views, and a landing removes only the views whose latest leave it
  owns (`ShelfFadeTests` ▸ `leaveInsideALeave`) that still sit on
  its own strip (`ShelfSplitDriverTests` ▸
  `splitKeepsTheMovedSection`). Schedule a landing through the
  overlay's `afterGlide`, never a timer beside it, so a test drains
  it by hand rather than on a clock (`ShelfFadeTests` ▸
  `reWantedSectionStays` reds on a landing scheduled past it).
  Retire a departed display's bar overlays AFTER `syncShelves`, and
  never one `ShelfManager.leavingDisplays` names: the shelf sync is
  where a departing display's shelf is told to leave, and an
  overlay dropped mid-fade re-joins as a new section when the
  display re-enumerates inside the glide (`ShelfFadeManagerTests` ▸
  `managerRetiresOnceLeft` the reading, `ShelfRetireWiringTests`
  the one door and its place after the sync). The Space
  Bar's chip
  glide stands down when its slot changed, the shelf gliding the
  section then (`SpaceBarInactiveContentTests`).
- **A row of floats alone keeps the floating mark ahead of its
  first float and draws no rule** (owner ruling, #1838):
  `AppBarFloatOverlayTests` ▸ `floatsAloneKeepTheMark` holds the
  mark, the rule, the run's lengths and the drawn span. **Under
  Boxed the break draws no rule, keeping its room, and the mark
  takes full item ink and a Fill-coloured halo** (owner ruling,
  2026-10-21; `AppBarFloatOverlayTests` ▸
  `boxedBreakHaloesTheMark`). **Under Boxed the section divider
  draws no line at rest, asked of `KiwiShelf.drawsPlate`**; its
  grip keeps its view and its hover ink, and the Settings
  preview draws none (owner, 2026-11-01, #2893;
  `ShelfBoxedDividerTests`, `ShelfStripPreviewTests` ▸
  `boxedDrawsNoDivider`).

## One shelf panel per area and edge draws the plate; the bars draw sections

Two panels each painting a plate put two fills and a seam on one
strip, and a plate a bar drew for itself could not know where the
other section ended. So the surface is the shelf's and the bars
render content into it (#1517). A screen split into areas (#3517)
shows one Space per area, so a bar per screen would show several
shown Spaces at once and an App Bar could follow only one of them:
the unit a shelf is built for is the AREA, an unsplit screen being
its one area (#3517 ruling 30). What a shelf reads of the screen
stays physical. Obligations:

- **Build each area's shelves from its placement, and every
  screen read from the physical screen.** `updateBars()` walks
  `WorkspaceManager.placements(of:)` for each display, never a
  display alone: the bars a placement draws are the Space
  `activeSpace(on:)` answers for that `PlacementID`, its
  settings `shelfSettings(on:)` resolved for its `ScreenAreaKey`
  (edge and visibility per area), its plans measured on its area's
  frame — the screen's visible frame intersected with the area's
  rect, so the menu bar, notch and Dock land on the area touching
  them (ruling 8), and a stacked split's lower area puts a top
  bar mid-screen, on its own top edge. The `NSScreen`, the
  visible frame, the full-screen and presentation stand-down and
  parking stay per physical screen (rulings 6, 10). A push opens a
  hiding bar only on a free edge: an area's inner edge is a
  crossing, judged by `HidingShelves.continues` handed every other
  area beside the physical screens. The Pocket rests in each
  screen's lead area alone, and the reservation and the float
  region reserve its strip there alone, through the one
  `TilingEngine.shelfInput(for:on:)` every carve of a Space's
  bounds takes. A float's bar strips are its area's, read off each
  strip's `placement` (`AreaShelfDriverTests` holds the per-area
  strips, the mid-screen top bar and the lead-area Pocket; the
  inner-edge crossing, the insets landing on the touching area and
  the per-screen stand-down and parking are review's until a split
  ships).
- **The panel, the ONE plate and the section divider are
  `ShelfOverlay`'s, one per area and edge — one while the bars
  share an edge, two while they are split (#1731), keyed by
  `ShelfManager.Key` (a `PlacementID` and an edge) and retired
  when an edge empties; each bar manager keys its overlays by the
  same `PlacementID`; a bar
  overlay renders its section into its `root` and paints no
  plate.** `ShelfSplitDriverTests` holds the two shelves and the
  re-fuse. A shelf carries the sections its plan placed on it
  (`ShelfStrip.carriesSpace` / `carriesApp`), never a second
  reading of the bars' edges (`ShelfSplitDriverTests` ▸
  `splitDrawsTwoShelves`). An edge move need not glide: the
  panel is keyed by its edge, so a moved shelf arrives. Whether a plate
  draws at all is the one `KiwiShelf.drawsPlate`: Boxed paints a
  box per item — glass per item where Liquid Glass is on — and no
  plate beneath, solid or glass. The glass plate sits BEHIND the
  section strip and hosts no view but its tint, so the
  no-reparent obligation below holds for it by construction.
  `ShelfOverlayTests` holds the joined plate, ▸ `plateModes` Full
  and Boxed, and ▸ `dividerInTheDrawnGap` the divider; no suite
  scans a bar overlay for a plate of its own, so a section growing
  one is review's.
- **The shelf panel takes the drawn plate or runs, never the
  strip (#2497).** A panel takes every press inside its frame —
  a `hitTest` answering nil passes nothing on, and
  `ignoresMouseEvents` is whole-window — so the clear strip beside
  a hugging plate ate the clicks meant for the windows under it.
  At rest the panel covers the one `ShelfOverlay.restingRoom`: the
  plate, under Boxed the span of the sections' plate asks
  (`plateAsks`, the plate's own input), which hold their boxes,
  counts and fades, at the strip's whole depth; the content keeps
  strip coordinates inside it, so no section's arithmetic sees the
  room. A plate glide whose resting room moved holds both ends
  until it lands (`holdRoomForGlide`) and one that moved none
  holds nothing; a reveal or retract opens the room of the motion
  it resolves to (`openRevealRoom` over
  `BarMotion.resolvedReveal`) until its own landing — a slide's
  run out over the margin, a grow's plate and hovered mark, an
  unfold's those grown by its springs' swing along the edge
  (`ShelfUnfold.room`), a fade's none — and a leave that cuts a reveal short clears it, or
  the room never settles.
  `ShelfPanelRoomTests` holds the rest — a fitting run, an
  overflowing one, Boxed, a side edge, an unchanged refresh —
  `ShelfPanelRoomMotionTests` the glide, the slide and the cut
  reveal, and `ShelfAutoHideCoreTests` ▸
  `revealedPanelTakesThePlate` a pinned reveal through the
  drivers. A piece drawn outside its run's plate ask is clipped
  at rest, and noticing one is review's.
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
- **Centre the live shelf's section divider between what the two
  sections DRAW, never on the slot gutter (#1779)**: each bar insets its
  run and its items' content by its own amounts, so the gutter
  middle reads off-centre. A bar reports its drawn span as
  `contentFrame` — the item boxes on a boxed shelf, else the
  content inside each end item, an App item's title taken at its
  full slot so a rename moves no divider (#2643) — read from the
  same end-inset
  readings its layout and measurement take
  (`SpaceBarItemView.contentInset`, `AppBarItemView.horizontalPlacement`
  and `verticalIconSquare`),
  never a copy beside them; `ShelfManager` hands it on beside the
  plate. `ShelfDividerCentringTests` ▸ `dividerHalvesTheDrawnGap`
  measures the real bars' glyphs and boxes either side, an App
  item's title at its full slot, in both orders. The Settings shelf preview keeps `dividerMiddle`: its
  runs are schematics padded alike at both ends, so its gutter IS
  its drawn middle.
- **Wire a section's `onRendered` in `ShelfManager.sync` alone,
  and place each section at the slot it drew into
  (`shownStrip`)**, never at a plan slot read beside it: a
  section re-renders on its own — a page, a wheel, a drag — and
  a slot derived elsewhere leaves the plate trailing what the
  section drew. `ShelfFollowTests` ▸ `relayoutHeld` holds the one
  ordering hazard (no relayout against the old plan while
  `updateBars` syncs); the single wiring site is review's.
- **Re-read every bar view's hover from the resting pointer at
  the tail of `ShelfManager.relayout`** (#1665), through the one
  `BarHoverHit.ownsPointer`, never trust an enter/exit pair alone:
  a render or a placement moves a view out from under a resting
  pointer and AppKit sends no exit, so the hover fill stayed on a
  chip after a click re-laid the bar. The relayout's tail is the
  one point where both sections and the panel are placed, so a
  new hover-bearing bar view joins that sweep, and its event path
  and the re-read share one gate (`SpaceBarStuckHoverTests`,
  `ShelfWiringSeamTests` ▸ `itemsGateHover`); the pointer read is
  a seam `makeTestCore` pins (`MouseButtonSeamGuardTests`). A hit
  test of a bar panel's content root takes a point in the root's
  SUPERVIEW coordinates — a window point, as the panels' press
  routing hands it — never one converted into the flipped root,
  which mirrors y where only a side bar's stacked items can see it
  (#3414, `BarHoverHitSideBarTests`).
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
  rendered — the ghost through `DragMarkerView.render`, which the
  drag and its Settings picture both take, and `updateStickyMarks`,
  which the flip re-runs — handing the gate the stored leaf once
  (`OverlayGlassGateTests` ▸ `overlaysTakeTheGate`,
  `OverlayGlassTests` ▸ `gateStandsDown`). Each stands down to its
  own off state: the mark's badge, see-through and never made
  opaque; the ghost's plate material, which wears the Fill at full
  alpha as the Space-switch plates do (`DragMarkerSurfaceTests` ▸
  `ghostStandsDownToTheMaterial`, `docs/design-decisions.md` ▸
  Reduce transparency).
- **Every rule a bar draws takes its geometry and ink from
  `BarDivider`** — the in-item rule, the layer and front-app
  breaks and the section divider: the boundary between two bars
  outranks a detail inside one item, sits below idle ink, and no
  rule runs the full depth. The values live there and nowhere
  else; `ShelfDividerWeightTests` holds the ordering, a contrast
  floor on every bundled palette and ▸
  `drawnDividerTakesTheLadder` the drawn divider.
- **An idle Space identifier's ink is `KiwiShelf.idleItemColor`**,
  read by the live bar and the Settings preview alike, never an
  alpha applied to the item colour beside it.
  `IdleItemContrastTests` holds the value and its legibility; the
  routing is review's.
- **An empty Space's identifier, on a Space its screen does not
  show, is `KiwiShelf.emptyItemColor` under either content,
  derived from the palette and never picked** (#1683): the idle floor and the
  occupied-to-empty step
  both hold, or the cue drops rather than the floor.
  `EmptyItemInkTests` measures every bundled palette's answer.

## A look card hosts the live shelf, never a sketch (#3777)

A look picker card shows the shelf only through
`KiwiCore.lookCardShelf`, measured by `shelfPlans` on the screen
`lookCardDesk` reads its region from, so its strips lie outside
the region the windows fill (`LookCardShelfTests` ▸
`stripsLeaveTheRegion`). Obligations:

- **A hosted shelf (`ShelfOverlay.hosted`) makes no panel, its
  pieces' included**: it mounts no pocket, and a change to `show`
  keeps every panel read behind the optional the hosted branch
  leaves nil (`LookCardShelfTests` ▸ `makesNoPanel`,
  `LookCardShelfTests` ▸ `hostedMountsNoPocket`).
- **A section is placed through its one `section`**, the live
  shelf's `relayout` and the card's alike, never a `Section` built
  beside it; a second construction is review's, since nothing
  scans for one.
- **A card's bar names an app, never a window**: its App Bar items
  carry no title (#3719, `LookCardShelfTests` ▸ `namesTheApp`),
  and neither does the Space Bar's front-app segment
  (`LookCardShelfTests` ▸ `frontAppNamesTheApp`); an Auto bar draws as if revealed (owner 2026-12-02,
  `LookCardShelfTests` ▸ `autoShowsRevealed`).

## The pocket is a shelf section (#2678)

Unless its Show is Hidden (`kiwishelf.pocket_visibility`, #2978)
the pocket on a bar's edge is the shelf's
third section, drawn in a second panel the shelf owns
(`ShelfPocketPiece`), so the gap between the bars' run and the
pocket keeps passing clicks (#2497) while the pocket rides every
motion the shelf plays. **Under Hidden it never takes a slot: the
plan states the pocket by `pocketRests` alone**, never
`pocketStands`, so a drag, a play or the list moves no bar (#2793,
`PocketShelfWiringTests` ▸ `severalKeepsTheSlot`,
`dragStandsThePocket`; where it stands then is
[borders.md](borders.md)'s ▸ The pocket rides the bar pass). Only a
write to the Show may move a bar, since it is a Settings act
(#2978 ruling 4).
Obligations:

- **A motion `ShelfOverlay` plays reaches both contents from one
  call** — a reveal, a retract, a fade, the plate glide's alpha —
  through `motionContents` and its helpers, never a call on
  `content` alone beside them; the pocket's room opens for the
  motion it resolves to (`openPocketRoom`) and settles with the
  shelf's (`ShelfPocketPanelTests`).
- **Its panel is the shelf's for every hold and reading**:
  `ShelfManager.surfaceHolds` and the peek's shelf read both panels,
  and a shelf leaving closes a peek on either
  (`PocketShelfWiringTests` ▸ `barPassMountsThePocket` holds the
  shelf reading; the hold and the close are review's).
- **A reveal never brings the pocket** (#3432): on an edge that
  draws nothing at rest, the revealed plan's arrangement drops the
  pocket's slot (`ShelfPlan.arrangement`, by the one
  `ShelfEdge.drawsNothingAtRest`) while the resting arrangement keeps
  it, so the handle rests in its slot band (`pocketBands`) and a
  reveal or retract leaves its place and its approach alone; a
  revealed bar's held section is its own run
  (`PocketHandleBesideRevealTests` ▸ `revealLeavesTheHandle`). File
  the pass's pocket slots before `filePocketApproaches`, since
  `pocketPlace(on:)` reads them (`PocketHandleBesideRevealTests` ▸
  `filesThePassSlot`). On an edge that draws nothing at rest, where
  it rests as its handle or its whole mark, its slot is no shorter
  than the handle's band
  (`ShelfArrangement.pocketNeed(depth:asHandle:)`), so the tab
  stands in the slot and off every bar's run, and a bar's
  approach is cut on its end facing the slot, as at a sibling
  (`PocketHandleBesideRevealTests` ▸ `approachesApart`); the Settings
  preview keeps that slot and draws no section there
  (`HomeCardPocketSectionTests`).
  An edge where no bar rests, drawn or as a handle
  (`ShelfEdge.restsAny(hover:)`), asks no pocket slot, and keeps its
  handle at Position, where a Hidden bar's shortcut reveal may run
  over it (ruled, owner 2026-11-17, #3432); moving the handle off
  that reveal is a ruling here first.
- **Every `ShelfArrangement.arrange` caller states its pocket** —
  the bars-alone placement is reached only through it — so the
  Settings preview places the bars where the engine does
  (`ShelfStripPreviewTests` ▸ `pocketTakesItsSlot`).
- **The pocket draws no box or plate of its own under any style**
  (#2776): it lights through its mark, its edge and lift played by
  the one `BarMotion.playPocketLight` and a standing pocket's nod by
  the one `BarMotion.playPocketNod`, whose curve is
  `BriefPocketPlan.nodSwell`'s, the brief pocket's own
  (`BarMotionSeamTests` ▸ `motionHasOneHome`; the looks,
  `PocketBareMarkTests` ▸ `lightsByTheEdge`);
  its geometry — the mark's share, the edge's spill, the lift — is
  the one `PocketMarkGeometry`, which the shelf's placement and the
  risen size read too. A box for it is a ruling in
  `docs/design-decisions.md` first.
- **How the pocket rests is asked of the one
  `TilingSettings.pocketRest`** (#2784) — a section where its edge
  draws a bar at rest, else the whole mark under the pocket's own
  Always and the handle under its Auto, never the bars' Show (#2978)
  — by the reservation (`pocketReservation`), the whole
  mark's drawing and the float region (`reservedStrips`); a live
  section stands only where the bar pass draws a bar
  (`pocketPlate.slots`). The pocket's strip enters `layoutBounds`
  only through `shelfReservation(in:on:pocketAtRest:)`, an edge
  reserving the deepest strip it is asked for
  (`ShelfReservation.depth(of:)`).
  The pocket's handle rests `PocketHandleView.restDepth(of:)`
  deep, held or empty alike: give it no held depth (#3480). Its
  tab, its risen frame's gap and its rise travel take a bar handle's
  `ShelfHandleSpec.depth(of:)` on its screen's shelf, through
  `PocketHandleView.tabDepth(of:)`, never a depth of their own
  (`HandleThicknessWiringTests`), and the handle's band and room
  stand flush on the edge, taking no outer margin through
  `KiwiCore.pocketOuter`, which gives one to the whole mark alone
  (#3696, `PocketHandleFlushTests` ▸ `tabMatchesTheBarHandle`); neither handle reserves anything, only the whole mark
  does (#3349, #3361, `PocketReservationTests` ▸
  `autoEdgeReservesNothing`, `PocketReservationCoreTests` ▸
  `wholeFollowsTheRest`).
- **A Show write that moves `shelfReservations` owes a pass, and
  one that moves none a repaint**: the pocket reaches the bounds
  through the one `TilingSettings.pocketRests`, read from the
  settings the bounds are asked of, never `pocketStands`, so a
  drag, a play or the list never retiles — which
  `shelfReservations` reads too, and its `kiwishelf.*` verb
  takes the bar writes' reservation comparison in `layoutCommand`
  (`PocketReservationCoreTests` ▸ `capacityMovesTheBounds`,
  `sectionMovesNothing`).
- **A play lights the standing pocket; a count change lights it only
  where no play runs** (#2776): `playBriefPocket` schedules
  `PocketPlateOverlay.light` on `DeferredTasks.Key.pocketLight`, and
  `show` skips its count flash while `playing` names the display, so
  one event lights once (`PocketBareMarkTests` ▸ `lightShowsFull`).
- **Every pocket panel — the section and the handle — stands at
  `BarPanel.pocketLevel`, a level above the shelf's, and is never
  lowered to it**: a click fronts the shelf's panel within its
  level, which under Full spans the pocket's slot (#2776; the drag
  markers sit at window level since #2797,
  `PocketBareMarkTests` ▸ `sectionStandsAboveTheShelf`,
  `PocketHandleTests` ▸ `dragRises` for the handle during a drag;
  at rest, review's). Within a shared level the
  overlay orders it above itself (`ShelfPocketPiece.orderIn(above:)`,
  `ShelfPocketPanelTests` ▸ `ordersAboveTheShelf`).

## Overflow fades, follows and pages through one home each

Arrows cost a box at each end of every overflowing section and
read as items; the argument for fades is
`docs/design-decisions.md` ▸ One shelf holds both bars.
Obligations:

- **A section's overflow arithmetic — fade length, offset, hidden
  counts, the page target — is `ShelfOverflow`'s; the fade is
  `ShelfFadeMask`, a mask on the item container so it holds on
  glass; the count is `ShelfCountView`. A section draws no arrow
  and does no overflow arithmetic of its own.**
  `ShelfOverflowTests` and `ShelfOverflowPagingTests` hold the
  arithmetic (a side counts any entry its edge cuts; a page lands
  on an entry boundary and reaches the end), `ShelfCountTests` the
  count and mask, and `ShelfDropTargetTests` that a scrolled Space
  Bar's drop targets stay on their items under a fade, which is
  the drag autoscroll's zone.
- **Whether a render follows its active entry is the one
  `ShelfFollow`, an instance per section.** A manual scroll — a
  page, the wheel or trackpad, a drag autoscroll — holds the
  offset until the active entry changes or the section hides.
  `ShelfFollowRuleTests` holds the rule, `ShelfFollowTests` both
  sections through it, and `ShelfScrollWiringTests` the wheel.
- **Scroll input maps to travel through `ShelfScrollInput`**,
  whose deltas arrive already corrected for natural scrolling
  and are never flipped again (`ShelfScrollInputTests`).
- **A manual scroll moves the section's run view and never
  renders.** A section hosts its run — items, per-item glass,
  tints, the layer rule, an unpinned front segment — in one
  `itemRun` whose frame carries the offset
  (`ShelfOverflow.runFrame`), so its items keep their frames; a
  wheel, trackpad, page or drag-autoscroll step goes through the
  section's one scroll door (`moveRun`), which moves that view
  and re-reads what a render derives from the offset. A render
  per event re-framed every glass and stalled a fast scroll
  under boxed Liquid Glass. Whatever a render derives from the
  offset is re-read there to exactly a render's answer at that
  offset, so a new offset-dependent piece joins the door — a
  piece a render cuts at the viewport included, as the
  scrolling front segment's name is (#1763).
  `ShelfScrollRunTests` holds both bars to a render's answer and
  to no render.
- **An overflowing run keeps the end pads a fitting one has,
  read from its bar's one `endPads`** — the reading
  `naturalLength`, the overflowing viewport and
  `ShelfArrangement.hardFloor` all take (#1830) — and placed by
  the run's own alignment, so crossing into overflow moves no end.
  `ShelfOverflowPadTests` holds both bars across the threshold at
  every alignment; a bar whose need and viewport read two pads is
  what it reds.
- **Every `ShelfArrangement.arrange` caller hands it the Space
  section's floor from `ShelfArrangement.hardFloor`** — the live
  plan and the Settings preview alike. The argument is required,
  so it cannot be forgotten, only passed wrong:
  `ShelfFloorWiringTests` ▸ `planHonoursTheFloor` holds the live
  plan and `ShelfStripPreviewTests` ▸ `spaceKeepsItsFloor` the
  preview.
- **The divider drag writes the Space Bar minimum through
  `execute("kiwishelf.set_minimum")` on release** — the door Lua
  and the CLI take — while a step re-lays the bars alone. The
  length it may reach is `ShelfArrangement.Divider`'s, the
  arrangement's own, the percentage takes the setter's one clamp
  (`KiwiShelfCommandSetting`), and the grip exists only while the
  shelf is full. `ShelfDividerDragTests`
  ▸ `onlyFullDrags` holds the full-only half, ▸ `dragClamps` the
  range, ▸ `managerWiresTheGrip` that
  a drag and a double-click both reach the manager's one report,
  and ▸ `managerWritesTheSetting` that the report reaches the live
  setting; that the release takes `execute` rather than a direct
  write is review's, since both land the same value.

## A bar item's title is SHOWN on two channels: drawn and announced

A `count == 1` item resolves its window title into `item.text`
whatever the edge, and the item view builds its accessibility
label from that text unconditionally — so a vertical bar, which
draws icons alone (#1528), ANNOUNCES the title it does not draw,
and **a title that is announced stale is as wrong as one drawn
stale**. Any consumer reasoning "content draws no text ⇒ the
title is not consumed" re-opens this defect; the class has now
been review-caught three times (Space Bar 2026-08-20, App Bar
#937, and the Settings title-cap grey-out in #937's review
round).

Obligations:

- A gate standing a title consumer down asks "does the title
  reach EITHER channel", never "does it draw text" alone. The
  refresh gates (`AppBarManager.showsTitle(of:)`,
  `SpaceBarManager.showsTitle(of:)`) are the worked cases —
  `BarTitleRefreshTests` pins the arm on a vertical bar, and
  `AppBarAccessibilityTests` /
  `BarTitleRefreshOutputTests` pin the announce channel and the
  rebuilt text there, so a downstream re-derivation of the
  retired gate reds one of those three, not zero.
- The one place the two channels legitimately diverge is a
  collapsed group (`count > 1`): it draws AND announces its app
  name, never a member's title (`KiwiCore.barItemText`,
  `AppBarItemView.updateAccessibilityLabel`), so a member
  rename is not a title consumption on either channel —
  `BarTitleRefreshTests` pins that at two group sizes.
- Per-title-change cost is bounded by the refresh pipeline's own
  debounce (`KiwiCore+BarTitles`), never by consumers
  pre-filtering on what an item draws — the old content gate was
  that pre-filter, and it is what dropped the announced channel.
- **Both bars feed ONE hover peek, read when it shows and never
  stored on a view** (#1946). An item hands the shelf's one
  `BarPeek` its WINDOWS (`BarPeekSource`), never a string, and
  Core builds the content as the peek shows, through the one
  `KiwiCore.barPeekContent` over the state-only `barWindowRows`
  the glyph menu's rows are built from — never the menu rows
  themselves, whose enablement reads the compositor on every
  show and swap (#1925; `BarPeekSeamTests` ▸
  `contentReadsStateOnly`). It is a third title channel, and it owes
  the refresh gate above no arm only because nothing caches it;
  a view that keeps a title brings back the stale one with no
  gate watching (`SpaceBarGlyphWiringTests` ▸ `peekIsReadAtShow`,
  `AppBarHoverTitleTests` ▸ `peekIsReadAtShow`). An App Bar group
  always asks, as a multi-window glyph does; a single App Bar item
  asks only where it hides text — Core's cut verdict
  (`barItemTitle`, the one branch the item text also takes) or a
  label it did not draw in full (#1514). An overflow mark (#2235)
  feeds the same peek through `BarPeekSource.run`. Every LIST
  group wears its app's icon, a one-app list's too (#2571,
  `BarPeekContentTests` ▸ `oneAppKeepsItsIcon`,
  `OverflowMarkWiringTests` ▸ `coreAsksForIcons`). **What a
  group's header draws is asked of the one
  `BarPeekSource.header`**, never a source check beside it: a
  one-window label drops what its item shows, an App Bar label
  drawing no header and a Space Bar glyph's the name alone
  (#2649, `BarPeekLabelHeaderTests` ▸ `sourcesStateTheirHeader`,
  `coreWiresTheHeader`). **Whether a list sets an app's own pocket
  windows apart is asked of the one `BarPeekSource.keysPocketWindows`**,
  which the peek and its VoiceOver menu both read, splitting through
  the one `pocketRowOwners` (#2923, borders.md ▸ The pocket rides
  the bar pass; `PocketListKeyedTests`). No bar view registers
  the system tooltip the peek replaced
  (`BarPeekSeamTests` ▸ `noBarTooltip`).
- **Report every hover reading to the peek from the item's one
  hover gate (`applyHover`) — the pointer's exit and the
  relayout's re-read included — and close it on a click outside,
  a pick, a strip scroll, any menu opening, a relayout that moved
  its item, and its shelf leaving**: `ShelfManager.relayout`
  re-checks the peeked item after the hover re-read, and a
  section that comes on screen under a resting pointer opens and
  swaps in no peek until the pointer moves, while a reading still
  closes one — which sections arrived is `ShelfOverlay.show`'s
  answer alone (`ShelfOverlay.arrivals`), stamped by the one
  `BarPeek.arrive` (#3388, `BarPeekArrivalTests`; a panel the
  `ordersPanels` pin keeps ordered out reads as arriving every
  pass, so a wired suite asserting a re-read opens a peek sets
  it), and
  `ShelfManager.sync`'s hide arm is the one home for "its shelf
  left" — a fullscreen or presentation stand-down, every bar on it
  hidden, a display gone — since the panel joins every Space
  and would stay up over the fullscreen app (`BarPeekSeamTests` ▸
  `relayoutChecksAfterTheReRead`, `BarPeekWiringTests` ▸
  `shelfLeavingCloses`). **A press in a bar closes the peek at
  ONE point**, the shelf panel's `ShelfPanel.sendEvent`, which
  hands every press — an item, the plate, the divider's grip, a
  count — to `BarPeek.pressed(on:type:)` before the view takes
  it, sparing only a LEFT press the one `BarPeek.releaseDecides`
  leaves to the release — a list anchor that says so through
  `BarPeekListAnchor.sparesLeftPress`, a Space Bar glyph or an App
  Bar group, never a type check beside it (`BarPeekHoldTests` ▸
  `otherPressOnAGlyphCloses`, `AppBarGroupClickTests` ▸
  `pressOnAGroupIsSpared`) — and an overflow mark's panel is
  that point's twin (#2235): `OverflowMarkPanel.sendEvent` hands
  its presses to the same `pressed`, sparing the mark's own LEFT
  press, whose click opens its list (`OverflowMarkPanelSeamTests`,
  `OverflowMarkWiringTests` ▸
  `leftPressOnAMarkSpares`), and the pocket plate's panel is a
  second twin (#2678), `PocketPlatePanel.sendEvent` sparing the
  plate's own LEFT press; a view's
  own press handler never re-spells the dismissal, so one that
  takes its own press cannot leave a peek standing
  (`BarPeekSeamTests` ▸ `onePressDismissal`,
  `BarPeekClickTests` ▸ `pressOnTheShelfCloses`). A press the
  press fan-out hears is a click outside KiwiDesk, since neither
  of its arms hears a bar or the peek; the `anchors` map in
  `BarPeekAnchorSeamTests`, derived from the `peek?.pointer(`
  callers (▸ `anchorsAreListed`) and the anchors each one hands
  (▸ `anchorValuesAreListed`), is the one copy of who anchors it.
  **Whether a source is a LIST is the one
  `BarPeekSource.isList`** — an overflow disc, however few
  windows it hides, a collapsed Space's chip (#1945), or more
  than one window — read by the click, VoiceOver's press and the
  hold alike, never a count beside it
  (`BarPeekHoldTests` ▸ `overflowOfOneHolds`, `BarPeekSeamTests`
  ▸ `glyphClickRouting`). **A hover's list — a collapsed chip's,
  the one list a hover opens (#2571) — holds only while the
  pointer is inside `BarPeekHull`** — the item, the peek and the
  bridge between their facing edges, which spans no neighbour's
  rect — where no neighbour swaps in; leaving it closes and
  cools. A one-window peek is a LABEL: it closes as the pointer
  leaves its item, so its row is never reached by the pointer
  (`BarPeekActionTests` ▸ `oneWindowPeekNeverHolds`,
  `BarPeekHullTests`). The hold polls the gap fast and the body
  slowly: the peek body's own tracking slows the poll to
  `Timing.insideRecheck` as the pointer enters it and re-reads
  the hull as it leaves, the slow re-read healing an exit the
  body never got (`BarPeekHoldTests` ▸ `holdPollsTheGapFast`,
  `lostExitHeals`).
  Its timing lives in `BarPeek.Timing` and
  nowhere beside it; its fade is `BarMotion`'s; its glass is
  decided once in `BarPeekPanel.show` through the gate
  (`BarPeekSeamTests` ▸ `peekTakesTheGate`) and tinted like the
  bar, fading from the shelf's edge but never past the reading
  floor, `KiwiShelf.readingGlassFill` at
  `readingFloor(increaseContrast:)` (#2569, overturning #1946's uniform
  tint; `PeekInkContrastTests` measures both ends, a hovered
  row's included); its shelf is the one
  `ShelfManager` drew the anchor's panel with; its text asks
  `BarFont` at the peek's own fixed size, never the strip-depth
  ladders (`BarFontSiteTests` ▸ `hoverPeek`); a list taller than
  its room keeps what fits and closes on the one "more" line
  (`BarPeekBody+More`, `BarPeekFitTests` ▸
  `tallPeekKeepsWhatFits`, `moreCountsHiddenRows`).
- **Whether a click holds a list open is asked of the one
  `BarPeekSource.clickGrowth`** (#2563, #2571 ▸ Ruling): `.fromPill`
  for the overflow mark, `.outOfItem` for every other list but a
  collapsed chip's, nil for a peek the hover opens — read by the
  peek, the items and the click routing through it or
  `opensOnClick`, and carried by the panel's `Morph.growth`, whose
  one `Morph.continues` answers whether a show redraws the list or
  replaces it — never a second peek, a check of the source's case or
  a reading of which morph reference is set (`BarPeekMorphTests` ▸
  `clickGrowthTable`, `BarPeekGrownPanelTests` ▸
  `kindsReplaceEachOther`, `secondPillTakesOver`,
  `secondItemOpensAfresh`). A shelf item whose source opens on click
  conforms to `BarPeekListAnchor`, or the peek refuses to grow its
  list. Its hover opens
  nothing; a click opens and holds the list, and while it shows no
  other item's hover swaps or closes it (`OverflowMarkClickTests` ▸
  `hoverOpensNothing`, `otherHoverLeavesIt`; `BarPeekActionTests` ▸
  `listHoverOpensNothing`). Its item's click closes it, save the
  second press of the double-click that opened it, through the one
  `BarPeek.clicked` (`BarPeekActionTests` ▸ `clickShowsAtOnce`,
  `doubleClickKeepsTheList`). Its item draws the open state through
  `BarPeek.holdsOpen`, told through `BarPeekListAnchor` only once
  the peek's transition has settled, since telling it re-reads the
  pointer: it stays lit and a `+n` keeps its number
  (`SpaceBarOpenListTests`, `AppBarGroupClickTests` ▸
  `groupClickOpensTheList`). A bar list's panel takes the keyboard
  and fades as it retracts (`BarPeekGrownPanelTests`). The overflow
  mark reports no hover to the peek and only lights itself. Its list
  closes on the peek's own closes plus its
  header — never the second press of the double-click that opened it
  (`BarPeekMorphTests` ▸ `headerClosesPastTheDoubleClick`) — any
  key, its mark moving on screen (read off the mark's placed frame,
  never the frame a channel hands it), a Desktop switch and
  KiwiVision turning on or off, the last two through the one
  `BarPeek.dismissHeld` (`OverflowMarkClickTests`).
  The morph is the panel's opening motion (`BarPeekPanel+Morph`):
  the panel takes the list's resting frame, which holds the pill,
  and `BarMotion.playMorph` clips the panel's `stage` inside it, so
  the panel is never resized per frame and the glass moves by its
  host; the mark only hides its own panel and never draws a list. A
  mark the sync drops is hidden BEFORE its list closes, so the list
  fades rather than shrinking into nothing (`OverflowMarkClickTests`
  ▸ `goneMarkFades`). A bar item's list grows on the same motion
  from `BarPeekMorph.seed` — the item's size at the gap's near
  edge, never on the item the panel would cover — and hides nothing
  (`BarPeekPanel+Grown`, `BarPeekSeedTests`). The
  panel is key-capable for a click-held source alone, keyed a turn later
  through the peek's `schedule`, so Escape and the arrows reach its
  rows without activating KiwiDesk (`OverflowMarkClickTests` ▸
  `keysOnTheList`). **A key-capable panel in Core takes no chord
  and hands none on**: Core cannot reach `MainMenu.performPanelChord`
  (gui.md ▸ a non-activating key panel), so `performKeyEquivalent`
  swallows every chord while it is key, a ⌘Q aimed at the app
  beneath never quitting KiwiDesk (`OverflowMarkClickTests` ▸
  `chordIsSwallowed`); `PanelChordTests` ▸ `coreKeyPanelsSwallow`
  holds every key-capable Core window to that override. A list a key
  opened alone walks with that chord's ⌘ still held, since its own
  keys land before the chord lets go (#2974, `PocketListKeyboardTests` ▸
  `commandHeldWalks`). It walks with KiwiHub's ↑ ↓ alternatives too,
  read at each press through the one `BarPeekPanel.listKey`, which
  matches through `KiwiHubKeys.key(forPress:)`, KiwiHub's own
  lookup (#3398, `PocketListHubKeyTests`); a key the list answers
  joins `KiwiHubKeyRefusal.panelKeeps`, so no alternative shadows
  it (`PocketListKeyParityTests` ▸ `listKeysAreKept`). Its
  landings run on the peek's `schedule`, which both `makeTestCore`
  twins pin.
- **Every peek row is its window's button, picked through the
  one `pickBarRow` a window menu row takes, which does what
  clicking that window's bar item does** (#1946 amendment 2) —
  on the release inside the row, a drag off it cancelling
  (#2044), and judged when performed, never greyed, since the
  peek reads no compositor on hover. A Space Bar row takes its
  glyph's `focusFromSpaceBar`, a window the raise gate refuses
  taking the chip's plain switch there and nowhere beside it; an
  App Bar row carries no Space and takes its item's
  `selectFromAppBar`, so a traveler is focused where the bar
  draws it rather than on its home Space (`BarPeekSeamTests` ▸
  `oneBarRowPick`, `BarPeekClickTests` ▸
  `refusedRowTakesThePlainSwitch`, `BarPeekAppBarRowTests` ▸
  `travelerRowActsAsItsItem`). A pocketed window's row — the
  pocket plate's list (#2678) — takes `focus_window`, which takes
  it out, ahead of both arms (`PocketPlateTests` ▸ `rowTakesOut`). A left click on a click-held list
  opens it at once — a fading one included, no dwell and no
  cool-down — pops no menu and moves no focus, a row being the
  pick (#2571, retiring #2063's click cycle); `BarPeek.show`
  re-reads a list already showing in place. VoiceOver's press and
  "N more" open the native menu at the anchor
  (`BarPeekActionTests` ▸ `secondShowReReads`,
  `clickReopensADismissedPeek`, `BarPeekClickTests`,
  `BarGlyphClickTests` ▸ `glyphClickFocusesNothing`,
  `BarPeekSeamTests` ▸ `oneBarRowPick`). A collapsed chip is the
  one list anchor that is no glyph (#1945): its press closes the
  peek at the panel's one point and its click and VoiceOver's
  press stay the chip's switch, so its list reads at the hold
  and the check alone (`SpaceBarCollapsedPeekTests` ▸
  `pressOnTheChipCloses`). The panel takes
  the mouse but is non-activating and key only for a grown list
  (below), and hidden from
  accessibility (`BarPeekTests` ▸
  `panelTakesClicksWithoutActivating`) — save an empty Pocket's
  state, which no menu twins, so it speaks: its text one element,
  each row a button landing through the peek's one `land` door on
  a `SettingsLanding` (#2941, `PocketEmptyPeekTests`) — and a
  key-opened list, which no menu twins either, each row a button
  (#2974, `PocketListSpeechTests` ▸ `rowsSpeak`). The argument is
  `docs/design-decisions.md` ▸ A bar item's hover peek.
- **A list peek marks the focused window's row with a check**
  (#2063), read through `barFocus(on:)` (below), in
  `BarPeekBody.Metrics.checkColumn` PAST the titles' wrap width
  on every row, checked or not, so no title re-wraps — beside a
  wrapped title's first line in the row's ink, the checked row's
  hover target covering it (`BarPeekCheckTests`); a label's peek
  reserves no column. A shown peek re-reads its content at the
  relayout's tail (`BarPeek.syncToAnchor`), so the check follows
  a focus moved while it stays open (`BarPeekClickTests` ▸
  `clickOpensTheList`).

## A Space Bar glyph is a click target the item owns (#1528)

Every app glyph and the `+n` badge carry a `SpaceBarGlyphTarget`;
what a click does is Core's (`KiwiCore+SpaceBarClick.swift`).
Obligations:

- **A clickable piece of an item joins the item's `hitTest`
  target list**, or subview order decides who takes the click —
  a render re-adds the glyph views above kept targets
  (`SpaceBarGlyphTargetTests` ▸ `hitTestPrefersTheTarget`).
- **A window menu — VoiceOver's press on any list anchor, the
  peek's "N more" — is built by `SpaceBarWindowMenu` in the one
  `presentBarWindowMenu` and shown through
  `SpaceBarGlyphActions.present`**, which both `makeTestCore`
  twins pin, since a modal menu hangs a run. Its rows' enablement
  is the focus door's own refusal, greyed and never hidden
  (`SpaceBarGlyphWiringTests` ▸ `refusedRowIsGreyed`); that no
  second builder exists is `BarPeekSeamTests` ▸
  `oneBarRowPick`'s.
- **Which groups a Space item draws is `SpaceBarStrip.window`,
  and its length reads the same arithmetic** — the builder takes
  the window, `autoLength` counts the drawn glyphs plus one cell
  per disc (`SpaceBarOverlay.Item.discs`), so the length the
  shelf plans is the one the item draws and a focus change never
  moves it (#1528, `SpaceBarStripTests`,
  `SpaceBarCentredStripTests` ▸ `lengthIsFixed`). The centring
  anchor is WHICH app the strip shows, a question of its own:
  the active Space's system focus, falling back to its
  remembered one where the system focus is no drawn group (a
  transient overlay, a switch not yet reported), and another
  Space's remembered one — never the `+n` tint's reading, which
  stays gated on the active Space below.
- **A strip under the pointer is held by `SpaceBarManager`
  alone** and released through its one `onStripReleased`, wired
  to an `updateBars()` DEFERRED on `DeferredTasks.Key
  .stripRecentre` — a hold can end inside a render or the
  relayout's hover re-read, where a synchronous refresh would
  nest `holdingRelayout` and let the outer render redraw the
  stale hold (`ShelfWiringSeamTests` ▸
  `stripReleaseRefreshesTheBars`). The hold ends wherever its
  chip stops drawing that Space, not only on the pointer's exit:
  item views are reused by index, so a slot handed another Space
  reports the old Space's exit from `configure`, and a view the
  run drops, or an overlay that hides, reports it before it
  goes; another Space's entry
  replaces the hold AND releases it, since its exit may arrive
  second; and `sync` drops a hold on a Space no shown bar
  draws. A new way for a chip to stop drawing a Space owes the
  same end, or the strip stays frozen with the pointer gone
  (`SpaceBarStripHoldTests`).
- **A render is compared with the last through one
  `SpaceBarStrip.Drawn` — the window AND the row's group
  count — never through indices alone.** A window opened or
  closed shifts every index, so the same range names other
  apps: the builder keeps a hold only while `Drawn.holds(count:
  span:)` says the row's group count is unchanged and could draw
  it, and
  `Walk.between` walks nothing across a changed row, a collapse
  on either side, or a jump whose windows share no group — which
  would slide glyphs over the neighbouring chips
  (`SpaceBarStripTests` ▸ `changedRowNoWalk`, `jumpNoWalk`,
  `heldWindowShapes`; `SpaceBarCentredStripTests` ▸
  `staleHoldCentres`).
- **A strip walk plays through `BarMotion.playWalk`, as additive
  offsets over the frames and alphas the layout just wrote, and
  its leaving glyphs leave only when it lands.** A chip is laid
  out more than once per render, and every pass rewrites the
  final frames and resting alphas: an animator write to the same
  properties was cancelled by the next pass, and a pass that
  found no walk pending dropped the fading glyphs, so the device
  showed no fade at all (`SpaceBarStripViewTests` ▸
  `laterPassKeepsTheWalk`).

## A bar's right-click menu is one row list (#1518)

A menu drawn one way for the pointer and another for VoiceOver
offers two sets of rows, and a Settings row that opens a page
rather than the row it names makes the user search again. So:

- **Build a bar menu's rows in `KiwiCore.barMenuRows(_:)`, keyed
  by a `BarHit`, and nowhere beside it.** The one
  `BarContextMenus` instance (`ShelfManager`'s) turns them into
  the `NSMenu` and into VoiceOver's named actions both, through
  `BarMenu`, which turns auto-enabling off at every level and
  states each row's enablement — greyed, never hidden (#802)
  (`BarMenuTests`, `BarMenuRowsTests`). Every menu ends with the
  shelf section.
- **A view that answers a right-click overrides `menu(for:)` and
  `accessibilityCustomActions()` with its own `BarHit`, and one
  with nothing of its own answers nil**, so the click reaches the
  section root under it (`BarMenuViewTests`). It finds the menu
  source through `barContextMenus`, the nearest `BarMenuView`
  above it, never a reference handed down: a section root and the
  shelf's surfaces are the one holder each, which their overlay
  sets and their manager hands the overlay
  (`ShelfWiringSeamTests` ▸ `managersHandTheMenus`). A new
  right-clickable view owes `BarMenuViewTests` a clause, and a
  bar element VoiceOver can reach speaks at least the shelf
  section — the front-app chip's plain label and image carry it
  as a list set at render, since they have no override to answer
  per query. And a view that takes a press — to focus, page
  or drag — opens a Control-click's menu before anything else
  (`openControlClickMenu`), since AppKit makes that click a
  context menu only where `mouseDown` is left alone
  (`ShelfWiringSeamTests` ▸ `controlClickComesFirst`,
  `BarMenuViewTests` ▸ `controlClickFindsTheMenu`).
- **`barMenuRows` reads state and adoption snapshots alone** —
  it runs on every menu open AND every VoiceOver query for a
  chip's actions, so a file read there is #1245's cost per focus
  and an AX read of another app is accessibility.md's blocking
  call on the main actor. A row whose enablement needs such a
  read takes it from a snapshot, or refuses at perform time with
  a cue.
- **A Settings row names its place as a `SettingsLanding` value,
  and the GUI maps it** (`SettingsAnchor(landing:)`), landing on
  the card or row as the search does — never a destination or a
  sentence authored in Core (#96, `BarMenuLandingTests`).
- **A row that acts on a window acts through a public verb that
  names it** — a `Commands/Reference` record taking a `.window`
  argument, called through `execute` — never a menu-only path
  into Core (owner ruling 2026-09-29 on #1518). A window row a
  verb cannot yet express earns the argument first, the way
  #1789 did for move and float; its refusal is the verb's own
  `.fail`, cued as structure the GUI narrates. A refusal only an
  AX walk of another app can tell is the one exception: the walk
  runs off the main actor, so the verb replies `.ok` ("asked")
  and the refusal is a Core-drawn refusal pill through the one
  `flashRefusalPill` door, plus a log line (#1518's New Window
  and Close Window, `BarWindowActionRowsTests`; the door's
  callers and its one primitive call are `RefusalCueSeamTests`
  ▸ `pillDoorCallersAreNamed`). Nothing scans for
  a menu-only path, so this is review's; `BarWindowMenuRowsTests`
  drives the rows through their verbs.
- **A row that writes a stored setting goes through its setter,
  then the one `writeThroughLiveProfile` door**, whose draft
  policy is [profiles.md](profiles.md)'s (`BarMenuRowsTests` ▸
  `discSetsTheSpan`). A session value — a Layout pick, the
  divider's reset — takes the setter alone, as its other doors
  do.
- **The Layout rows' look is `LayoutModeRows.entries`**, and a
  second surface that draws those rows builds from it too,
  handing it its own words, so no sentence crosses the #96 seam.
- **A row shows a chord only where pressing it does exactly what
  clicking the row does (#2869).** The chord rides
  `BarMenuRow.chord` into the native key-equivalent column alone —
  never the title, the subtitle or a tooltip — drawn through the
  one `KeyCombo.applyMenuEquivalent`, which refuses any chord its
  `drawsInMenu` refuses — a sided chord (#2601) or a ✦ chord,
  which AppKit's column has no flag for (#3470,
  `StatusMenuHyperChordTests` ▸ `hyperDrawsNothing`). It is read through `barMenuChord(_:for:in:)`, handed the
  whole set the menu stands for: a `BarMenuVerb` the GUI maps to
  its catalog Lua body, matched exactly on the resolved active
  layer, and only in a single-window menu whose window is both
  `barFocus` and `focusedWindowID`, the window the key acts on —
  never in a group menu, parent or child. The rows that carry it
  are `BarMenuVerb`'s cases; never Pocket Window while `pocket`
  steps, and never New Window, Move to Current Space, App Rules…,
  Close Window, Quit, a Space chip's rows or the KiwiShelf
  section. A new row joins `BarMenuVerb` only once its key, on
  the focused window, is the row's own act. A greyed row keeps its
  chord, as a native menu does: its key refuses as the row would;
  so does the key while a KiwiDesk window is in front, the #292
  preflight's refusal, where the row's named window still acts.
  A firing by the drawn chord's own keyDown is dropped, so
  Carbon's hotkey is the one action, and every other keyboard
  firing — Return on a picked row — stands, through the one
  `KeyCombo.isCarbonTwin` ([input-and-animation.md](input-and-animation.md);
  `BarMenuChordTests`, `BarMenuWiringTests` ▸ `verbsReadTheirRows`).

## A Space wears one marker, drawn after its identifier (#1790)

A held Space (#1507) and a temporary one (#1790) each wear a
marker after the identifier, in its ink, and a Space is never
both, so the two share one `markerView`. **A further Space state
joins `SpaceBarItemView.Marker`**, which picks the symbol and the
`spaceName` sentence in one place, rather than growing a second
view; **its slot is measured through the one `markerLength`**,
which `autoLength` and the layout both add, so the length the
shelf plans is the one the item draws (`SpaceBarCollapsedRenderTests`);
and **no marker is gated on `style.stickyBadge`**, which hides
window state alone (`TemporarySpaceBarTests` ▸
`stickySwitchKeepsMarkers`).

A Space with tiling off (#3008) wears `pause` in the same slot,
**winning it over held or temporary**: `Marker.tilingOff(beside:)`
carries the state it covers, so the `spaceName` sentence still
names both. Where the menu-bar Space mark lists a Space, it wears
the same marker, read from `StatusSpaceMark.tilingOffSymbol`, the
one copy of the symbol.

**Which screens the menu-bar mark lists is
`kiwishelf.menu_bar_icon`'s, read once from the global
`tiler.settings.kiwishelf` in `statusSpaceMark()`, never per
screen** (#3532): there is one item. Under `auto` a screen is listed
only where its Space Bar is not drawn at rest, asked through
`shelfSettings(on:)` as the bar is; `logo` lists none; `identifier`
and `layout` list every screen. **Its Layout glyph goes through the
one `KiwiCore.spaceBarLabel(identifier:mode:label:)`**, never a
mapping of its own, and the spoken layout follows the same `label`
(`StatusSpaceMarkChoiceTests`).

## A per-display bar answers the SHOWN question, never the render one

A bar is built per display, so a per-display value sits in easy
reach of every derivation inside it. #1214 reached for one: the
Space Bar handed each screen's own shown Space into #445's render
verdict as if it were the focused one, and every screen's bar was
told a global-sticky window rendered there while the layout drew it
on one.
The `+n` badge's focus tint beside it was the same substitution a
second time.

The presence half is no longer policed here at all: the
derived-verdict obligation in
[state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)
owns it (#1225), and
this file would only be a second copy to rot. What is left is the
reading a bar still makes for itself:

- **A bar derivation reads `state.windows`, never the away
  ledger** (#1228). The bar draws the Desktop in front of the
  user: a window KiwiDesk parked is its to draw, a window macOS
  is showing on another Desktop is not. The obligation and its
  two residues are
  [state-and-layout-away.md](state-and-layout-away.md)'s — this line
  exists because that file does not load when you edit
  `Bar/**`. KiwiHub's Desktops side (#1229) is no bar: it reads
  the ledger by ruling, for the Desktops no screen shows alone,
  and its lines for a shown Desktop read the members alone
  (`KiwiCore+DesktopOverview.swift`).
- A bar derivation answering *which window holds the SYSTEM
  focus* — the glyph tint, the `+n` badge's, a list peek's check,
  a window menu's state — reads the one
  `KiwiCore.barFocus(on:)`: `workspaces.lastFocused`, gated on
  the active Space — never on the display's own shown one and
  never on a Space's remembered `focused` slot
  (`BarFocusSeamTests`, #2063). Those diverge on an injected
  global-sticky traveler, which holds `lastFocused` and can never be the
  membership-guarded `space.focused` (#431), and that is the one
  case the `+n` tint exists for.
- `currentSpace(on:)` answers *which Space is this screen
  showing*: the item that draws as active, the Space a bar is
  BUILT for, chrome coverage. It is a bare alias of
  `activeSpace(on:)`, so a new read states which of the two
  questions it means in a word beside the call — they are one
  token apart and read identically at a glance. A bar answers it
  for its AREA (#3517): its builder takes the `PlacementID` and
  asks `activeSpace(on:)` and `spaces(on:)` of that, never of the
  display, which on a split screen names one area for all.
- `SpaceBarStickyScreenTests` pins the two-screen half from the
  driver: the global-sticky arm on both sides of a switch, the
  screen-sticky arm that refuses the over-broad "prune every sticky off an unfocused
  screen" fix, and the `+n` tint — which on 2026-09-02 was the
  only test in the tree that redded when that gate was reverted.
  The single-screen suites
  stay blind to all three by construction, which is why they are
  their own file rather than added expectations.

## The bars start motion in one home, and that home gates it

A bar animation is gated on Reduce Motion — save a member ruled in
`BarMotionSeamTests`' `ungated` map (below) — and `BarMotion` — its
file and the extensions split from it at the §2.1 ceiling, which
`BarMotionSeamTests.homes` lists and censuses alike — is where
every one of them lives (#1078). `Sources/KiwiDesk`'s gate
is spelled per call, in the argument, because a SwiftUI
animation carries one to name; an AppKit frame write does not
(`view.animator().frame = f` takes no animation argument at
all), so the bars take the other shape tests.md sanctions — one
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

## A stored Fill becomes a colour on glass in ONE place

The same shape, one subsystem over, and for the same reason it
was needed there. `GlassTint.apply` clamped the coloured backdrop
to `GlassTint.maxAlpha` while `GlassPlate.update` set
`NSGlassEffectView.tintColor` from the raw Fill beside it — and a
clamp with an unbounded sibling is not a clamp. Every bundled
palette ships a bar fill at `…B3`, so the ungoverned channel ran
at 0.70 on a default install and the plate rendered as a
near-solid slab for as long as the finish shipped (#1297).

Obligations:

- **A glass surface takes its colour from `GlassTint.apply`**,
  which is handed a `GlassFill` — the Fill's **hex** with its fade
  and floor — and never an `NSColor` (`GlassTintCensusTests` ▸
  `applyTakesAFillNotAColour`). The narrower parameter is the
  rule, not an accident: while it took a colour, a call site
  could substitute one for the capped one and every guard stayed
  green — the same bypass one level up from the one that was
  being closed. A KiwiShelf surface mints its `GlassFill` from the
  shelf (`glassFill`, `readingGlassFill` / `panelGlassFill` for
  a reading surface, `glassFill(hover:)` for a bar item's hover),
  never field by field. A SwiftUI surface takes the same Fill as a
  `GlassPaint`, minted only by `GlassTint.paint`
  (`GlassPaintTests`). A surface that genuinely needs a non-Fill
  colour on glass earns a second named mint, on the shelf beside
  `glassFill` (as the hover's, #2645) or inside `GlassTint`, never
  a colour parameter on a door.
- **A bar item, and an overflow count's chip, paints its hover on
  glass through `BarHoverFill.paint`**, never a flat layer colour: it hands
  `GlassTint.applyHover` the hover from
  `KiwiShelf.glassFill(hover:)`, so it fades with the Fill and its
  own colour takes the cap (#2645, `BarHoverFillTests`,
  `GlassTintCensusTests`); where no glass draws, it paints nothing
  and the item keeps its flat hover. Each layer is capped, never
  the composite: under Boxed the hover draws over the box's faded
  tint, by ruling. The item seats the backdrop below its box
  border through `BarHoverFill.seat`, and whether the item shows a
  hover is its one `showsHover`, which the flat colour reads too.
  A new hover-bearing bar item is review's, and owes
  `BarHoverFillTests` a clause.
- **The Fill draws on the glass, beneath its content: the
  backdrop is the glass's `contentView` and what the glass hosts
  rides inside it** (#2569). Behind the glass, the key window's
  denser material covered the colour (#2569 ▸ Ruling). Only
  `GlassPlate` and `GlassTint` place the backdrop or reach
  through it, save a bar item's hover backdrop, which is no
  glass's content and which its item places (#2645) — `setContent`, `holds`, `release` and `fitContent`
  look through it, and `GlassTint.apply` takes the glass, never a
  frame, so the gradient is the glass's bounds. A clear Fill
  clears the gradient and never hides the backdrop, which carries
  the content (`GlassFillOnTopTests`); no glass paints its Fill
  behind it since the handles stopped drawing glass (#3361), and a
  surface that would is a ruling first.
- **A steady-state bar render reparents nothing into a glass
  subtree.** A view moves only on a host CHANGE, and the arm that
  changes the host is the one that names it — the Space Bar's
  `prepareGlassHosting` creates the hug run and picks the
  segment's host in the same arm, with no fallback — while a
  z-order need is met by the positioned insert at that change,
  never by a per-render re-add: the segment is laid out after the
  last item, so it and the items never overlap (#1315,
  `SpaceBarFrontViewChurnTests`, whose add count is the one
  clause that sees a wrong hug host, since `hugRun` re-hosts any
  stray). A same-parent re-add fires no AppKit hook and is a
  reorder, so a guard against one counts inserts at the PARENT or
  pins subview identity, never a view-side callback (#1314 too).
  The tint wraps once and is never re-wrapped on a render
  (`GlassFillOnTopTests` ▸ `settledTintStays`).
- **Seat a glass-hosted box's stroke stack in its
  `GlassBoxHost` above the glass, never inside the glass's
  content**, which the glass's key-window rim draws over (#2595).
  The stack is each item's `strokes` — the border, the outline
  clip (the drop ring rides in it) and `aboveOutline`, which holds
  whatever draws over the outline — so its order is the same
  hosted or not. It follows the item's own move, through the one
  `GlassBox.seatStrokes` its `viewDidMoveToSuperview` and `init`
  call, so a host-changing arm names only the item's move. The
  item frames its riders in its own coordinates and the host
  sizes none of them (`GlassBoxRider`); the item answers its own
  presses, since its riders take none. A new stroke on a box, or
  a view that must draw over the outline, joins that stack in
  both items; a view an item adds after `init` goes into
  `aboveOutline` or below a named sibling, never a bare
  `addSubview` on the item, whose place would then depend on
  whether the item was ever hosted (`BoxStrokeAboveGlassTests`).
- **A view a glass hosted leaves it only through
  `GlassPlate.release`, and a bar tears its per-item glass down
  BEFORE the frame pass that places the items it hosted** (#1730).
  Hosting turns `translatesAutoresizingMaskIntoConstraints` off;
  a hand-back that does not restore it is laid out at its
  intrinsic size in the corner, and so is an item still inside a
  glass when a frame pass that frames only the container's
  subviews runs — `GlassPlate.setContent` releases what it
  displaces for the same reason (`GlassHandBackTests`;
  `GlassHandBackSeamTests` reds a glass `contentView =` write
  outside `GlassPlate`, in either Sources tree).
- **Build the fade in `GlassTint.apply`, from an edge every call
  site hands it — never a default** (#1622). A surface on no
  screen edge — the drag ghost, the sticky mark — hands `.top`
  by ruling, a fade downward (#1620, #1621). The
  backdrop is a `GlassBackdrop`, whose BACKING layer is the
  gradient so it rides the plate glide; a sublayer would jump to
  the final size. A call site that dropped the shelf's edge
  for a constant draws every shelf as a top shelf — which only a
  fixture on another edge can see (`GlassTintFadeTests`,
  `GlassTintCensusTests` ▸ `applyTakesAFillNotAColour`), and the
  backdrop paints nothing of its own (`GlassTintCensusTests` ▸
  `backdropPaintsNothing`). Every surface fades, the hover peek
  included (#2569); how far is the Fill value's `fade`, the
  shelf's `fill_fade` for every KiwiShelf glass, and a READING
  surface's Fill carries the floor its ink needs as `minShare`,
  minted by `readingGlassFill` and never a share typed at a call
  site. An EMPTY Fill is no colour there —
  clear glass, nothing pinned — which the sticky mark's Automatic
  hands it (`OverlayGlassTests` ▸ `uncolouredMarkIsClearGlass`). Ask
  whether a Fill has a colour through the one
  `KiwiShelf.hasColour` — empty, unparseable and zero alpha are
  one state (#2569) — and paint a solid Fill through
  `NSColor(kiwiFill:)`, which draws no plate there, never through
  `kiwiHex`, whose fallback is the system accent
  (`NoColourFillTests`).
- **A glass and its backdrop never animate their own frames; a
  pair that travels fills one host that carries the motion**
  (#2095). The glass renders a frame behind its gradient, so a
  pair gliding by its own frames trails a crescent ahead of the
  box. A glass pair that travels is minted, laid out and taken
  out through the one `GlassBox` — laid out through its one
  `place`, which writes the pair to the host's CURRENT bounds
  before the host moves — and a drag moves the host
  too (`SpaceBarGlideWiringTests` ▸ `boxGlassTravels`,
  `boxGlassFillsItsHost`, `AppBarBoxHostTests` ▸
  `glideMovesTheHost`, `ShelfPlateGlassHostTests`). **Write the
  pair to each size the host takes in `GlassBoxHost.setFrameSize`,
  never trusting autoresizing to carry it** — a hosted glass stayed
  at a fused plate's width when the shelf shrank (#2388, device
  2026-10-18) — **and leave a hosted glass that already fills its
  host within `GlassPlate.fills` alone before a glide**: Auto Layout
  rounds it to the backing, and rewriting that rounding is what
  stranded it (`ShelfPlateGlassHostTests` ▸
  `hostResizeFillsThePair`, `roundedGlassIsNotRewritten`). The
  host's writer joins the pair's writers below: it takes no motion
  input and starts no motion of its own, only the follow it
  copies from the host (`GlassPairMotionSeamTests` ▸
  `hostLayoutOnlyCopiesTheFollow`). The pair's own frame writers,
  `GlassPlate.update` and `GlassTint.apply`, take no motion input
  and start no
  motion (`GlassPairMotionSeamTests`), so a call site cannot make
  either travel.
- **Write every frame of a glass pair — in `GlassBox`,
  `GlassPlate` and `GlassTint` — through the one no-motion
  writer, `BarMotion.writeStill`, and let a gliding host's glass
  follow the host's own animation through
  `BarMotion.followHostResize`** (#2878 ruling amendment, owner
  2026-11-14). A plain glass write inside the host's animation
  group is stepped by AppKit on the main thread a frame behind
  the host's render-server animation, whatever the glass's
  `autoresizingMask` (device 2026-11-14: the glass trailed by up
  to 60 pt and cost about 67 ms of main thread a glide). The
  follow lays the glass out at once and copies the host's bounds
  animation onto every pair layer at the host's size, all or
  nothing behind `BarMotion.followTargets`' shape check, since
  most of those layers are the glass's private tree: every pair
  view and the glass's content among them, one with no view
  backing it, and each anchored at its origin and standing at the
  host's bounds origin. Where the check fails it adds nothing and
  the landing settle below repairs the frame
  (`GlassBoxFollowTests`; `GlassPairMotionSeamTests` ▸
  `frameWritesAreStill`). Force the glass's layout only while
  its host carries a bounds animation — a plain place, a glide
  that only moves the box and a host carrying another animation
  leave it to AppKit's own pass (`GlassBoxLayoutGateTests`); the
  shape check reads the laid-out layers, so it gates the follow,
  never the layout (#2878 amendment 3). Judge the follow's cost per Space switch,
  A-B-A on the device against the build before the change:
  neither the median main-thread busy nor the count of turns of
  100 ms or more rises, the trail stays 0 pt and no settle snap
  fires; re-run it when the glass's tree, the follow or the
  settle changes (#2878's cost-measure amendment, owner
  2026-11-14, which keeps that day's numbers). A frame write
  `GlassBox`, `GlassPlate` or `GlassTint` needs on a layer no
  view owns widens `writeStill` to take the layer; it never goes
  in raw.
- **Write a glass's content to the glass after every resize of
  the glass, through the one `GlassPlate.fitContent`** — called
  by `GlassPlate.update` and by `GlassBoxHost.setFrameSize`,
  which writes its glass directly — never trusting the glass's
  own layout to carry it (#2426; `GlassBoxContentFitTests`). A
  glass resized another way calls it too. It starts no motion
  (`GlassPairMotionSeamTests` ▸ `contentFitStartsNoMotion`).
- **Settle every box `GlassBox.place` glides, in `place` itself,
  through its host's one landing** (`GlassBoxHost.settleAfterGlide`,
  then `GlassBox.settle`): during an animated host move Auto
  Layout can leave a growing glass at its old size, and the next
  `place` then keeps it there, so a Space chip drew one switch
  behind for good (#2425, device 2026-10-18: a window moved out of
  the shown Space and back). The landing waits out the longest bar
  glide on the host's `afterLanding` timer, never a transaction
  completion, which never fires when begun inside a layout pass
  (`BarMotion.playWalk`); only the host's latest glide settles, so
  a superseded landing writes nothing mid-glide
  (`GlassBoxContentFitTests` ▸ `glideLandingSettles`,
  `supersededLandingWritesNothing`; `GlassPairMotionSeamTests` ▸
  `settleStartsNoMotion`). Keep the settle as the follow's
  fallback (#2878) — for a glass off the measured shape, and for
  a host moved without a bounds animation (the design round of
  2026-11-14 named a handle's hover, since retired with its glass
  (#3361), and the `AppBarOverlay+GroupGlide` landing as possible
  ones, unmeasured)
  — and retire it only after a device sitting through those paths
  shows it never changes a frame (owner, 2026-11-14); retiring it
  re-runs the follow's per-switch cost measure above.
- **Draw a glass surface at its view's full opacity; a thinned
  one is a ruling argued in `docs/design-decisions.md` first**,
  since the `maxAlpha` premise — a floor on how much refraction
  survives — does not hold for it. The drag ghost's plate is held
  to full opacity (`DragMarkerSurfaceTests` ▸ `ghostWearsTheFill`).
- **`GlassPlate` takes no colour at all.** It is geometry. The
  channel it used to drive carries none of a Fill's hue — see
  `docs/design-decisions.md` ▸ Liquid Glass for the measurement —
  so a surface reaching for it is asking for a dimmer while it
  looks like it is asking for a tint.
- **A member added to `GlassTint` owes a census entry** naming
  what its body reaches, and one that paints without routing
  through the clamp may not be censused as routing.
  `GlassTintCapTests` holds the clamp itself, and
  `GlassTintSeamTests` is the fail-shut half — every other clause
  in it exempts the home file by design, so without the census a
  second unclamped painter inside `GlassTint` is invisible to
  both suites, which is exactly the hole the equivalent
  `BarMotion` clause exists to close.
- **The number is retuned against a ground with STRUCTURE in
  it**, and the argument lives in `GlassTint.maxAlpha`'s
  docstring rather than here (tests.md ▸ #1021). A flat wallpaper
  shows no refraction at any alpha, so it cannot answer the
  question it looks like it is answering; and what actually binds
  the cap is the bar's own ink, which is fixed palette hex with
  no vibrancy path, so the plate is its legibility floor at the
  fade's anchor edge. At the far end a READING surface's ink is
  held by `KiwiShelf.readingFloor(increaseContrast:)` — the
  user's `reading_contrast`, default `readingInkFloor`, raised to
  `increasedReadingInkFloor` under Increase Contrast — never by
  the #1308 pin. A new reading surface takes its floor from that
  function, never from a constant, and the defaults are retuned
  on real glass over white and black, as their docstrings say
  (#2569, `PeekInkContrastTests`); the bars follow Fill fade
  without a floor. A retune of either measures the ink at both
  ends, Fill fade at 100.
- **The glass's light/dark variant is PINNED from the Fill in
  `GlassTint.apply`, never left to the OS per view.** macOS
  decides a Liquid Glass view's variant from the backdrop that
  view samples and holds the verdict, so two bars sharing a Fill
  diverged with identical KiwiDesk state, and every eyeball
  reading blamed whichever bar was in the dark state (#1308; the
  numbers are in `docs/design-decisions.md` ▸ Liquid Glass). A
  dark Fill pins `.darkAqua`; a light Fill pins nothing, so the
  glass carries `NSApp.appearance`, which the Settings Appearance
  pick writes (#678) — two writers reach one view, and the
  precedence is the Fill's where it is dark and the pick's for
  the rest, ruled in that entry. Only dark can be pinned on
  AppKit glass, and that fact is scoped to the ambient it was
  measured in by `GlassTint.pinnedAppearance`'s docstring, never
  restated here. SwiftUI glass can pin light, so a SwiftUI
  surface takes both verdicts of the one `GlassTint.pin` through
  `GlassPaint.pin` (#2569; `GlassPaintTests`) and never derives a
  scheme of its own; over its material it takes `FrostFill.pin`,
  the same verdict, through the one `GlassPaint.Pin.scheme`.
  The threshold is `wantsLightInk`'s — one copy with the mark
  glyphs — and `GlassTintPinTests` holds the consumer,
  including that a light Fill LIFTS a pin the previous Fill left.
  Nothing else in Core writes `.appearance =` on a view
  (`GlassTintSeamTests` ▸ one-home clause, allow map empty by
  design); a surface that needs to owes `docs/design-decisions.md`
  an argument first. **A surface with no Fill whose own ink is
  fixed black pins through the one Fill-less door,
  `GlassTint.pinDark`** — KiwiVision's plate (#2103), its dark pin
  outranking the Appearance pick as a dark Fill's does — and a new
  caller joins `GlassTintPinDarkCallerTests`' register, since the
  one-home scan exempts the home file and cannot see who calls it.
  **A surface with no Fill that follows the Appearance pick pins
  through `GlassTint.followPick`**, handed its window's effective
  appearance — the Space-switch plates while they wear no Fill or
  a light one (#2539, `SpaceSlidePlateAppearanceTests`; with a
  Fill, `GlassTint.apply` takes the `host` and decides both) — and
  a new caller
  joins
  `GlassTintPinDarkCallerTests`' `followPick` register, for the
  reason `pinDark`'s has one.
  **A Core plate's material wears the Fill only through
  `FrostPlate.make`**, which paints it flat beneath the content
  and pins the material to the Fill's scheme through
  `GlassTint.pinFrost` — light as well as dark, since a material
  takes both (#2569 ▸ amendment, `FrostPlateTests`). Its Fill is
  `KiwiShelf.frostFill(opaque:)`'s, asked of the one
  `LiquidGlassGate.panelGround` with the caller's one read of the
  leaf, and a new caller of `pinFrost` joins
  `GlassTintPinDarkCallerTests`' `pinFrost` register. A wash
  painted without the pin, or a ground asked beside the gate, is
  review's: the register sees `pinFrost`'s callers alone.
- **A `Sources/KiwiDesk` surface that tints glass takes a
  `GlassPaint` from `GlassTint.paint` and derives no colour from a
  Fill itself.** `GlassPaint` has no initializer outside Core, so
  the compiler holds the mint; a GUI surface reading `fillColor`
  and building its own gradient beside it is not covered, since
  `GlassTintSeamTests` scans Core alone — that half is review's
  until someone widens the roots. KiwiHub's selection fills read a
  `GlassPaint` for its axis alone and draw no Fill colour
  ([gui.md](gui.md) ▸ `KiwiHubPaint.fill`). Which SwiftUI surfaces wear the
  Fill, and through what, is [gui.md](gui.md)'s — ▸ This tree
  draws glass through one modifier.
- **Reduce transparency stands the glass down at the one
  render-time read, and never by moving the stored value**
  (#1374). `NSGlassEffectView` ignores the setting — measured
  2026-09-13, live and at creation — so each overlay's `render`
  resolves its stored style through `LiquidGlassGate.rendered`
  exactly once — glass off AND the Fill at full alpha, since the
  setting asks for opaque backgrounds — and every consumer
  downstream (`glassEnabled`, `hasBox`, `GlassHosting`, the
  plate painters) reads the copy; `GlassTint` refuses a
  colour beneath it as the net, and the observer that re-draws
  BOTH bars on the flip is wired in `start()` and retired in
  `stop()`, its token owned per core and never a static — a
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

## A Space Bar text glyph is framed through the one `BarTextGlyph.frame`

A label's `cellSize` carries ~8 pt of cell padding around the
advance, so at a thin bar it exceeds the square glyph cell for
every App Font ligature — and `NSTextFieldCell` then draws the
string LEFT-aligned whatever `alignment` says, so a frame the
size of the cell clipped the trailing quarter of the ink at the
thickness floor (#1529). The vertical-centring block that came
with that frame had already been hand-copied once, from the
item's `place` into the front-app segment, which is how both
sites clipped alike.

- **Place a text glyph in a Space Bar cell through
  `BarTextGlyph.frame` and nowhere beside it**: the frame takes
  the label's own width, centred on the cell so the alignment
  holds, shifted so the INK is centred rather than the advance
  (the neighbours are image cells, whose pixels centre; a
  ligature's slack sits on its trailing side), and a glyph whose
  ink would reach past the cell by more than the SLACK its site
  states is scaled to fit — an app cell states none, since its
  neighbour abuts; the identifier states the item's pad, so a
  three-digit id or a monogram keeps the ladder's size and
  reaches into the pad rather than shrinking beside a one-digit
  neighbour. The helper returns unaligned geometry and the site
  rounds ONCE to its backing. A new site owes
  `SpaceBarGlyphCellTests` a clause of its own — the suite pins
  the item's and the front-app segment's fields by rendering
  them, and reads no site list, so a third site that framed by
  hand would stay green there.
- **Anchor a bar text glyph by its INK, through
  `BarTextGlyph.Metrics`' placements, never by its advance or its
  frame** (#1543): centring the advance drew an App Bar glyph a
  sixth of the slot to the left, and snugging the frame's
  trailing edge to the name left the slack between glyph and
  name. The App Bar's icon slot (`AppBarItemView+GlyphSlot`)
  keeps its own font-scaling and `snugToName` rulings and takes
  `originX(centringInkOn:)` / `originX(inkTrailingAt:)` /
  `originX(inkLeadingAt:)`; a badge hangs on `glyphInkFrame`,
  whose x-span is the ink's — the label's frame carries the
  cell's padding on that axis. `AppBarGlyphInkTests` renders both anchors
  and holds their OUTPUT — a hand-copied CoreText read that
  anchored the ink correctly would stay green there, so the
  routing is review's.

## An App Font glyph is drawn through an app name

- **Draw an App Font ligature only through the name lookup,
  `AppFontGlyphMap.ligature(for:)`, and test a hard-coded ligature
  against that map.** The weekly re-vendor PR is cleared to land
  unlooked when every app NAME draws the glyph it drew before
  ([packaging-and-release.md](packaging-and-release.md) ▸ CI,
  `AppFontDiffScriptTests`), so a surface drawing a ligature by its
  own spelling would see a restyle land unchecked.
  `LookPlateDeskTests` holds the Settings plate's spelled glyphs to
  the map; a new spelling owes the same, which is review's.

## A bar image from a symbol name goes through `SymbolImage`

A bar or bar-menu image built from a symbol name the site did not
spell goes through `SymbolImage.named`; [borders.md](borders.md)
▸ A symbol name reaches AppKit through `SymbolImage` owns the rule.

## A bar badge paints through `BarBadgeFace`

Every badge a bar item carries — the group count, the Space
Bar's `+n` and its sticky, floating and pocket badges — wears one
look: an opaque disc with a rim whose colour follows the shelf's
Fill (the Appearance pick where it has none), the dim ladder
reaching its mark alone. A disc faded whole
read as a grey smudge on a faded plate, and a rim picked by the
disc vanished into the glass (#2722, owner, device 2026-10-28;
`docs/design-decisions.md` ▸ A bar badge keeps its disc opaque).

- **Paint a badge's disc through `BarBadgeFace.disc` or `paint`,
  and dim its number or symbol, never the badge view's
  `alphaValue`.** A new badge joins the face rather than drawing
  a disc of its own (`AppBarBadgeDimTests`,
  `SpaceBarCountBadgeHoverTests`, `BarBadgeFaceTests`). The rim is the face's second
  layer border in `Bar/`, held by `ShelfBorderSeamTests`.

## An indicator's weight comes from the shelf, never a literal

`kiwishelf.highlight_width` (#1680) is the weight of both bars'
active indicator, so every stroke drawn in `highlight_color` to
mark the current Space or focused window reads it.

- **A drawing takes `KiwiShelf.resolvedHighlightWidth` for an
  outline and `edgeMarkThickness` for an edge mark**, never the
  stored `highlightWidth` (a writer that skips the clamp would
  reach the screen) and never a point literal. The Space Bar's
  drop ring morphs into the outline, so it strokes alike.
  `HighlightWidthTests` builds both bars' item views and the
  drop ring and holds their strokes to the width.
- **A preview of the bar draws the draft's width**, scaled from
  those two readings: the Settings Bars preview carries them on
  its `BarSpec` (`HighlightWidthPreviewTests` holds the spec).
  That the strip then strokes with the spec's widths rather
  than a literal is review's — no clause renders it. A new
  indicator surface owes one of those suites a clause, since
  neither reads a list of sites.

## The shelf's border is painted in one place

`kiwishelf.border` (#1679) rims the plate under Plain, and each
box — both bars' items and the Space Bar's front-app chip — under
Boxed.

- **Every rim goes through `ShelfBorder.paint`**, handed the
  SURFACE it rims (`.plate` or `.box`) and never a verdict: which
  surface the shelf rims is `ShelfBorder.rims`, from
  `KiwiShelf.drawsPlate`. It reads `KiwiShelf.drawnBorderWidth`
  (0 while the switch is off, the clamped width otherwise) and
  `borderColor`, never the stored width. The rim is its own
  fill-less, click-through view framed to the surface, so it
  strokes on the edge, never inset: above the plate or the
  chip's glass, and on a hosted box above its glass
  (`BoxStrokeAboveGlassTests`). A
  box's rim stands down under an active indicator
  that strokes the box's own edge — the outline, never the edge
  mark — through the one `ShelfBorder.yields`, each site handing
  the painter the indicator it draws over the rim, never a
  verdict, and the Settings preview asking the same
  `strokesBoxEdge` (#1924, `ShelfBorderDrawingTests` ▸
  `outlineStandsTheRimDown`) — so the outline IS that edge and
  hugs any box, solid or glass, insetting only on the plate
  (`ShelfBorderDrawingTests` ▸ `outlineHugsTheBox`), where
  `BarAccent.hugsBox` is the one answer. Whether an indicator
  draws an outline at all is a different question — the plate's
  outline draws without stroking a box edge — answered by the
  one `ActiveIndicator.drawsOutline`, and no site compares an
  indicator to `.outline` beside it; `strokesBoxEdge` derives
  from it only while a rimmed box is exactly where the outline
  hugs (#2029, `ShelfBorderSeamTests` ▸ `oneHomeSpellsTheOutline`
  and `ShelfBorderSeamTests` ▸ `rimmedBoxIsWhereTheOutlineHugs`).
  `ShelfBorderSeamTests` holds the one home: only the painter
  reads the drawn width in Core, and in `Bar/` the only
  layer-border colours written beside it are the active
  indicator's and a badge's rim (`BarBadgeFace`).
  `ShelfBorderPlateTests` builds the
  plate (solid, glass, under Reduce transparency) and
  `ShelfBorderDrawingTests` both bars' boxes and the chip; they
  hold the stroke, its place in the order, and its absence while
  off, and a new rimmed surface owes one of them a clause.
- **A preview of the shelf draws the draft's border**: the
  Settings Bars preview through `PreviewPlateEdge` on every
  plate and box, from its `BarSpec` (`ShelfBorderPreviewTests` ▸
  `edgeStrokesTheBorder` and `ShelfBorderPreviewTests` ▸
  `stripsTakeTheEdge`), and the palette scene only while the
  draft's switch is on — `drawsBorder` has no default, and every
  scene hands it the draft's switch (`ShelfBorderPreviewTests` ▸
  `sceneRimFollowsTheSwitch` and `ShelfBorderPreviewTests` ▸
  `scenesReadTheSwitch`).
- **Every bundled palette carries `kiwishelf.border_color`**,
  measured as drawn — composited over the plate over the
  palette's HOME wallpaper, the extreme its plate contrasts least
  with — against that wallpaper, at the idle floor
  (`ShelfBorderContrastTests`). The switch and the width are not
  palette keys (#375).

## An item's content is sized to the content depth, never the thickness

`kiwishelf.glyph_size` (#1713, retiring #1682's item padding)
sets how large an item draws inside the thickness while the
thickness stays the reservation, so a content size read off the
strip's depth draws the full size beside smaller neighbours.

- **Size an item's content through the look's strip-depth
  readings** — `contentDepth(forDepth:)` for a cell, an icon or a
  badge, and the `forDepth:` font ladders, which take the glyph
  size once inside. Hand them the STRIP depth; the
  `forContentDepth:` ladders are for a caller already holding a
  content depth (the Settings preview's schematic), and a live
  bar passing them the strip depth compiles and draws full size.
- **A box keeps the full depth**: an item, the front-app chip, a
  plate, a corner radius. A RULE inside an item is content — the
  identifier divider runs the content's share, centred on the full
  depth — while a section or layer divider between runs keeps the
  full depth.
- **A new consumer owes a clause** in `GlyphSizeSpaceBarTests`
  or `GlyphSizeAppBarTests`, which render both bars at a glyph
  size and read no list of sites; the preview's own guard is
  `GlyphSizePreviewTests`.

## Bar text takes its face from `BarFont`, never a system call

`kiwishelf.font_family` and `font_weight` (#1681) are the face of
both bars' text — Space identifiers, titles, counts — so a site
that builds a system font of its own draws text the setting never
reaches.

- **A bar text site asks `KiwiShelf.textFont(ofSize:)`, and a
  count `badgeFont(ofSize:emphasis:)`**, handed the size the
  section above derives (the look's `forDepth:` ladders, the
  content depth) — size from the glyph size, face from the shelf —
  and never `systemFont` or a
  family of its own; an App Font glyph and an app icon never ask
  either. A site that MEASURES text (a slot width, a segment's
  extent) asks the same, or it sizes for a face it does not
  draw. `BarFontSeamTests` counts every system-font spelling in
  `Bar/` and `Layouts/`, by path, against its `allowed` map —
  the one copy of who is exempt — and `BarFontSiteTests` builds
  each site and holds its face to the shelf's; a new site owes
  the latter a clause, since it reads no site list.
- **A key chord a bar surface draws takes `BarFont.chordFont(ofSize:)`,
  never the bar font** (#2923 ▸ Ruling 4): key notation the bar's
  family often lacks glyphs for, so a chord in it splits across two
  faces. It is the one exception to the face rule above; a new chord
  site asks `chordFont` and owes `BarPeekPocketKeysTests` a clause, as
  the peek's Pocket key column has (`BarPeekPocketKeysTests` ▸
  `keyColumn`).
- **Resolve the weight in `BarFont` at render time, never on
  write**: the stored weight is the user's number whatever the
  family, and a missing family is kept by name and reported
  (`ConfigIssue.Kind.missingFontFamily`). What a family has is
  memoized inside `BarFont` and forgotten only by the one
  font-set observer (`KiwiCore+FontSet.swift`, wiring pinned by
  `BarFontSeamTests` ▸ `fontSetObserverIsWired`); the one copy
  beside it is the Settings picker's list and row faces, read
  when it opens and kept for that open only. The argument is
  `docs/design-decisions.md` ▸ The bar font's weight is stored as
  asked. `BarFontTests` ▸ `familyRoundTripKeepsWeight` holds the
  round trip and ▸ `variableFamilyIsExact` the in-between
  weights.
- **Derive the missing-family issue at `updateBars()`, never in
  a writer**: every settings landing — a load, a profile apply, a
  Desktop binding, a monitor change, a Settings Save, a verb —
  reaches the one bar refresh, and `setConfigIssues` re-derives
  the font issue on every publish, so no writer hands it in or
  owes a call. A writer-side refresh is the shape that left the
  issue stale after `load_profile`. `BarFontIssueTests` ▸
  `followsProfileSwitch` and ▸ `fontSetChangeRederives` hold it.
- **Set every bar text's baseline through `BarTextGlyph` — the
  font's `Band` centred on the item, one baseline per font and
  band — never by centring its line box and never by a string's
  own ink** (#1707): an old-style 3 descends where a 1 does not,
  so per-string ink centring gave each digit its own baseline,
  and a tall face's ascent lifted a centred line box off its
  item. The band is the SITE's role, never read off the string:
  a count or badge takes `.figures` (the ink of the font's ten
  digits, since old-style figures sit below the caps' middle), a
  title or name `.caps`, and only a Space identifier is judged
  by its text through `Band.of(identifier:)`. A string-read band
  put "3" and "+3" badges in one item on two lines
  (`BarTextBaselineTests` ▸ `identifierFigures`,
  `BarTextBaselineSiteTests` ▸ `overflowBadgeLine`; one baseline
  per band is ▸ `numeralsShareABaseline`). A
  cell site takes `frame`, free-running text (the App Bar title,
  the front-app name, `ShelfCountView`'s number) `originY`, and a
  badge cell `lineTop`; an App Font ligature is an icon and
  centres its line box. Never set `usesSingleLineMode` on bar
  text: it draws a tall face above its own ascent, clipping it.
  `BarTextBaselineTests` and `BarTextBaselineSiteTests` render
  each site in Apple Chancery, and `SpaceBarGlyphCellTests` ▸
  `identifierInFaceIsWholeAndCentred` a tall and a mono face; a
  new site owes one of them a clause, and `BarTextFieldCensusTests`
  holds every bar text field to a named door. The Settings
  preview draws SwiftUI `Text`, which centres its line box, so it
  is not baseline-faithful for a tall face — residue, stated; so
  is `ShelfCountView`'s stacked arm, whose number takes the same
  `originY` line as the side-by-side arm the suite renders.
- **A preview of the bar draws the draft's face** through the
  same resolver (`BarSpec.textFont`); that the strip then draws
  with it is review's — no clause renders the text.

## The App Bar's row reorders; its floats do not (#1826)

- **List a float after the App Bar's row, never in `barGroups`**:
  `moveBarItem` indexes `barGroups`, so a float there would be a
  slot a drop could land in and a reorder would write into the
  tiled order. The overlay reads which items float from
  `Item.floating` alone — `tiledCount` and `breakAfter` take the
  tiled prefix from it — and Core's highlight reads the same flag
  (`appBarActiveIndex`). `AppBarFloatTests` ▸ `floatsTrailTheRow`
  holds the order and `AppBarFloatOverlayTests` ▸
  `floatDoesNotReorder` the drop.
- **Judge an App Bar item's visibility once, in
  `KiwiCore.appBarVisibility`, from the frames KiwiDesk issued and
  the order it intends, never a WindowServer read** (#2234): the
  bars refresh on every switch and focus report, and a compositor
  round trip there stalls under GPU load (#1925). The verdict is
  `BarVisibility.judge`'s, a group taking the window its click
  focuses, and a reader asks the item's `visibility` rather than
  judging again. A new frame input to the verdict owes the bar
  refresh an arm, as a float's own move or resize has
  (`AppBarVisibilityTests` ▸ `floatMoveRefreshesTheBars`).
  `FrameSetReaderCensusTests` holds which frame set it reads; that
  no compositor read joins it is review's. The trade is
  `docs/design-decisions.md` ▸ App Bar. **The verdict has a second
  reader, `list_windows` (#2492)**, through the one
  `windowPlacements` it is built on, which also judges the layouts
  no App Bar hosts — so a change to a layout's arm, the bar's or
  not, owes `ListWindowsTests` or `ListWindowsLayoutTests` a case.
  **Its `z` is a compositor read beside the verdict, never in it
  (#2546)**: the rank comes from the `frontStack` seam and stays
  out of `windowPlacements` and `BarVisibility.judge`, so
  `visibility` never reads it and the CLI and the App Bar keep one
  verdict (`ListWindowsStackingTests`); the trade is
  `docs/design-decisions.md` ▸ *A window's frame is reported from
  KiwiDesk's own placement*.
- **A bar click, menu row or drop is user motion (#804)** and
  opens `withUserMotion`; a held layout pass still refreshes the
  bars at once — state-and-layout-passes.md ▸ Window motion says whose
  it is. A bar pick that can switch Spaces also opens
  `fromSpaceBar`, so it pays no Space cue (#2591,
  input-and-animation.md ▸ the Space switch bullet).
