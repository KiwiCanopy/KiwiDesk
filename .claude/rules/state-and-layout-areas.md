---
paths:
  - "Sources/KiwiDeskCore/State/WorkspaceManager*.swift"
  - "Sources/KiwiDeskCore/State/Placement.swift"
  - "Sources/KiwiDeskCore/Models/ScreenArea*.swift"
  - "Sources/KiwiDeskCore/Models/ScreenSplit*.swift"
  - "Sources/KiwiDeskCore/Models/ScreenShares*.swift"
  - "Sources/KiwiDeskCore/Models/ScreenOrder*.swift"
  - "Sources/KiwiDeskCore/Models/ScreenPins.swift"
  - "Sources/KiwiDeskCore/Models/DisplayModel.swift"
  - "Sources/KiwiDeskCore/Models/ScreenSlotKey*.swift"
  - "Sources/KiwiDeskCore/Models/ScreenLabel.swift"
  - "Sources/KiwiDeskCore/Models/ScreenShape.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SharedDesktopScreens.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AreaAtPoint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AreaShelf.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenAreas.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenOrder.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenArrangement.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SessionScreenOrder.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenFit.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LuaAreaSplits.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StatusSpaceMark.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+DesktopOverviewAreas.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenLabel.swift"
  - "Sources/KiwiDeskCore/App/LuaAreaSplits.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Areas.swift"
  - "Sources/KiwiDeskCore/Tiling/ScreenShiftPlan*.swift"
  - "Sources/KiwiDeskCore/Tiling/ScreenList.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+ScreenSlot.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopAreaSpaces*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopSwitchScreens.swift"
---

# Screen areas

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A Space lays out in a placement, an area of a physical screen
  (#3517).** Take a physical read — NSScreen, WindowServer,
  parking, positional numbering, Desktop binding counts — from
  `WorkspaceManager.displays`, never from `placements`; key a
  Space, its shown Space and a per-area store by the placement,
  and write `placements` only through `rebuildPlacements`, which
  derives them from `displays` and the stored splits (an unsplit
  screen is one area 0 keyed by its bare fingerprint). Mint a
  `PlacementID` only where a screen and its split are in hand
  (`WorkspaceMapSealTests` counts the constructions), never
  `area: 0` to make a call site compile, which sends a split
  screen's Space to its first area whatever its pin says; the one
  `area: 0` fallback a door may take is for a screen with no
  placement record yet (a fixture that never upserted it), after
  `leadPlacement(of:)` answered nil. Store a reference as a
  `ScreenAreaKey`, never a `PlacementID`, and resolve it through
  `WorkspaceManager.placement(keyed:on:)`, an area gone falling
  back to area 0 (`AreaPinResolveTests`, `AreaArgumentTests`,
  `PlacementIdentityTests`). Stored splits reach the placement
  list through `syncAreaSplits` alone, which every write of
  `display_areas` runs through `TilingEngine.onAreaSplits` — a
  config load and a profile apply included, since each installs
  the settings whole — never a call beside a settings install
  (`AreaSplitSyncTests`). A split is a screen NUMBER's shares
  (#3647), crossing to a screen's points only through
  `ScreenShares+Order`, so the placements also depend on the
  order: a writer of the order that installs no settings — the
  total resolve, the session renumber, the end of an apply's
  in-flight order — re-runs `syncAreaSplits()` with no previous
  shares, so a renumber never reads as a merge, and an apply sets
  its in-flight order before its settings install
  (`SessionScreenOrderTests` ▸ `splitFollowsTheNumber`,
  `profileSwitchLaysOutItsOwnNumbers`). A floor change is such a
  writer too: `TilingEngine` hands `onAreaSplits` nil, and the
  sync judges each split through `ScreenSplit.verdict` at the
  floors it installs (`ScreenFitApplyTests` ▸
  `floorRaiseDrawsWhole`). A per-area reader beside
  the placement
  list — a write's scope, a Settings row — reads the stored splits
  it is handed (`AreaEdgeTests`). A reader asking which Space a
  screen shows names the placement it means: the area a window,
  the pointer or a bar sits in through `PlacementID`, the screen's
  first area through `leadPlacement(of:)`, and the `DisplayID`
  read — the active Space where it sits on that screen, else the
  first area's — only where that is the answer meant, as the
  menu-bar Space mark means it; which reader is which is review's.
  A merge's keys move in the write that merges, from Settings or
  Lua alike: the pins, the bars' per-area maps and the live
  Spaces to the survivor (`AreaMergeStickyTests`).
  A Desktop stays the physical screen's (ruling 17): a switch
  files each area's shown Space under the Desktop left through
  `rememberAreaSpaces` and moves every other area of the screen
  through `showAreaSpaces`, beside the cursor's own target, so a
  new switch arm takes both doors (`AreaDesktopMemoryTests`,
  `AreaDesktopSwitchSeamTests`). A shared Desktop files every
  screen's areas in one write instead
  ([profiles-desktops.md](profiles-desktops.md), #4423). A merge
  reaches the live memory
  through `remapAreaSpaces` at the one split feed.
