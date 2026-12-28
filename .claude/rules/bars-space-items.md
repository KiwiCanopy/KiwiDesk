---
paths:
  - "Sources/KiwiDeskCore/Bar/SpaceBarGlyphTarget.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarWindowMenu.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+AppViews.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Marker.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Targets.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Walk.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Hover.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceGlyph.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStrip*.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+MenuBarIcon.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarItems.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarRun.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Lineup.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+BoxGlass.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarLineup.swift"
---

# Space Bar items: glyphs, strips and markers

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
  stays gated on the active Space
  ([bars-areas.md](bars-areas.md)).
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
- **Reuse a Space item's glyph and badge views slot by slot,
  and mint a state badge only where it is drawn (#1942).** A
  switch that changes no app list then mints nothing; a walk and
  a slot handed another Space re-mint, since a reused glyph would
  finish motion it never started. `SpaceBarItemReuseTests` ▸
  `switchKeepsViews` pins one item's subview identity and
  `SpaceBarItemReuseRenderTests` ▸ `switchMintsNothing` the same
  through `SpaceBarManager.sync`.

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

## The lineup cell stands beside the run, never in it (#4230)

`SpaceBarLineup` is no `Item`: the items scroll, and their first
may be the layer. Obligations:

- **Its length comes from the shelf's depth alone**, through
  `SpaceBarLineup.cellLength`, never from what it shows, so a
  lineup switch moves nothing (`SpaceBarLineupCellTests` ▸
  `constantLength`).
- **The plan places it and the draw reads `ShelfPlan.lineup`**,
  both taking its room from `SpaceBarLineup.extent`, so the length
  the shelf keeps is the one the bar draws (▸
  `needMatchesTheDraw`). A new reader of
  the run's axis starts past the cell, at `ScrollGeom.leadingAxis`
  (▸ `overflow`).
- **A change to the lineups that no Space switch follows repaints
  through `repaintLineupCell()`** (`SpaceBarLineupDriverTests` ▸
  `repaints`); a settled current lineup owes none, since the switch
  that showed it drew the bars (▸ `alikeLineups`).
- **It wears the current Space's indicator while a lineup is
  current**, through the one
  `BarAccent.paintIndicator` the front chip paints with
  (`SpaceBarLineupMarkTests` ▸ `outline` and
  `SpaceBarLineupMarkTests` ▸ `edgeMark`;
  `ShelfBorderSeamTests` ▸ `noSecondRim` holds the one painter).
- **Under Boxed it stands on an idle Space's box, whether or not a
  lineup is current, and under Plain on none**
  (`SpaceBarLineupMarkTests` ▸ `boxedHasIdlePlate` and
  `SpaceBarLineupMarkTests` ▸ `plainHasNoPlate`). On glass the box
  is a `GlassBox` beneath the cell and never hosts it, so its
  strokes draw above the glass's rim (`SpaceBarLineupGlassTests`).
- **It draws only where its list has a row**, so a click never
  opens nothing (`SpaceBarLineupTests` ▸ `temporaryElsewhere`).
