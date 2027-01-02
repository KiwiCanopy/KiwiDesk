---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+BarTitles.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarGroups.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+HoverTitle.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Layout.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Collapse.swift"
  - "Sources/KiwiDeskCore/App/SpaceShelf.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverviewController+Panels.swift"
---

# A title is drawn and announced

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
- Refresh a standing cell plate's title through this same refresh
  (#4586), gated on the plate the overlay has on screen
  (`plateOverlay.plates`), never on the engine's plate record: a
  window with no plate and no bar showing its title schedules
  nothing, since some apps retitle many times a second
  (`CellPlateRedressTests` ▸ `titleReachesThePlate`,
  `titleWithoutAPlateIsFree`).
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
