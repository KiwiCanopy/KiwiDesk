---
paths:
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Coding.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+Handle.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStyle.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBarStyle+Coding.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle.swift"
  - "Sources/KiwiDeskCore/Layouts/AppBarStyle+Coding.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutAppBar*.swift"
  - "Sources/KiwiDeskCore/Layouts/BarStyleKeys*.swift"
  - "Sources/KiwiDeskCore/Layouts/BarLooks*.swift"
  - "Sources/KiwiDeskCore/Appearance/*Look*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference+Retired.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPaint.swift"
---

# Where a bar field lives, and what retires it

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
  (profiles-looks.md ▸ the look library); the owner's test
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
