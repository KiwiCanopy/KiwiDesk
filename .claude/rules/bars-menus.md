---
paths:
  - "Sources/KiwiDeskCore/Bar/BarMenu*.swift"
  - "Sources/KiwiDeskCore/Bar/BarContextMenus*.swift"
  - "Sources/KiwiDeskCore/Bar/LayoutModeRows.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontAppMenu.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfSectionRoot.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Views.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfDividerHandle.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfCountView.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarGlyphTarget.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Targets.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPill.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarLineup*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarLineup.swift"
---

# A bar's right-click menu

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
  policy is [profiles-writes.md](profiles-writes.md)'s (`BarMenuRowsTests` ▸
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
  `KeyCombo.isCarbonTwin` ([input-and-animation-keyboard.md](input-and-animation-keyboard.md);
  `BarMenuChordTests`, `BarMenuWiringTests` ▸ `verbsReadTheirRows`).
