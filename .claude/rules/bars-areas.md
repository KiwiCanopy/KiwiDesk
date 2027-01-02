---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPlan.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfReveal.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfHandleTarget.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarGroups.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBar*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarPeek.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarTitles.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketPlace.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarWindowMenu.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceShelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RestingShelves.swift"
---

# One bar per area: which Space and whose focus

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
  `Bar/**`. KiwiHub's Spaces side (#1229) is no bar: it reads
  the ledger by ruling, for a screen behind a full-screen Space
  and for windows in full screen alone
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
