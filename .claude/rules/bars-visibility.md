---
paths:
  - "Sources/KiwiDeskCore/Commands/*SettingEffect*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingEffectCoverage.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/BarsGates.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/KiwiShelfCard+Placement.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/ShelfShowRow*.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf+MaximizedVisibility*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfVisibility*.swift"
  - "Sources/KiwiDeskCore/Layouts/ShelfEdge*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Shelf.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+PocketRest.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBar.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarRun.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketPlace.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketVisibilityCrossing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfRevealC*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenEdges*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenCovering*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TilingToggle*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingToggleSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceShelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RestingShelves.swift"
---

# What a bar's Show reads as, and when it stands down

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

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
