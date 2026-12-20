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
