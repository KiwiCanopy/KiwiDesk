---
paths:
  - "Sources/KiwiDeskCore/Bar/BarFont*.swift"
  - "Sources/KiwiDeskCore/Bar/BarTextGlyph.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekBody*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekHeader.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Sizing.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Style.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+StateBadges.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontApp.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontSlot.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfCountView.swift"
  - "Sources/KiwiDeskCore/Bar/IndicatorBarBadgeCell.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Font.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
---

# Bar text and its baseline

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

## Bar text takes its face from `BarFont`, never a system call

`kiwishelf.font_family` and `font_weight` (#1681) are the face of
both bars' text — Space identifiers, titles, counts — so a site
that builds a system font of its own draws text the setting never
reaches.

- **A bar text site asks `KiwiShelf.textFont(ofSize:)`, and a
  count `badgeFont(ofSize:emphasis:)`**, handed the size
  [bars-glyphs.md](bars-glyphs.md) derives (the look's `forDepth:` ladders, the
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
