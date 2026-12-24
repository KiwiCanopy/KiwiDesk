---
paths:
  - "Sources/KiwiDeskCore/Bar/BarPeek*.swift"
  - "Sources/KiwiDeskCore/Bar/BarWindowRow.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfPanel.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Hover.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarGlyphTarget.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+HoverTitle.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Place.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarPeek.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Borders/PocketPlate.swift"
  - "Sources/KiwiDeskCore/Borders/PocketPlateOverlay.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+PeekInk.swift"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
---

# The hover peek

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Both bars feed ONE hover peek, read when it shows and never
  stored on a view** (#1946). An item hands the shelf's one
  `BarPeek` its WINDOWS (`BarPeekSource`), never a string, and
  Core builds the content as the peek shows, through the one
  `KiwiCore.barPeekContent` over the state-only `barWindowRows`
  the glyph menu's rows are built from — never the menu rows
  themselves, whose enablement reads the compositor on every
  show and swap (#1925; `BarPeekSeamTests` ▸
  `contentReadsStateOnly`). It is a third title channel, and it owes
  the refresh gate in [bars-titles.md](bars-titles.md) no arm only because nothing caches it;
  a view that keeps a title brings back the stale one with no
  gate watching (`SpaceBarGlyphWiringTests` ▸ `peekIsReadAtShow`,
  `AppBarHoverTitleTests` ▸ `peekIsReadAtShow`). An App Bar group
  always asks, as a multi-window glyph does; a single App Bar item
  asks only where it hides text — Core's cut verdict
  (`barItemTitle`, the one branch the item text also takes) or a
  label it did not draw in full (#1514). An overflow mark (#2235)
  feeds the same peek through `BarPeekSource.run`. The lineup
  cell (#4230) stands for no window: it hands its lineup's name
  through `BarPeekSource.lineup`, a label whose content is the
  text form `BarPeekContent.Empty`. Every LIST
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
  the one `pocketRowOwners` (#2923, borders-pocket.md ▸ The pocket rides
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
