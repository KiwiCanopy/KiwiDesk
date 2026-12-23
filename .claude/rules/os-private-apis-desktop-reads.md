---
paths:
  - "Sources/KiwiDeskCore/OS/NativeSpace*.swift"
  - "Sources/KiwiDeskCore/OS/SpaceTopology*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowCensus*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowSpaces*.swift"
  - "Sources/KiwiDeskCore/Profiles/DesktopMemory*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+WindowServer*.swift"
  - "Sources/KiwiDeskCore/App/JumpState*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Accessors*.swift"
---

# Reading Desktops and the windows on them

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

- **The per-Desktop window list is one `dlsym` symbol, read
  through one builder, reached through one seam (#1146).**
  `SLSCopyWindowsWithOptionsAndTags` (`SkyLight+WindowCensus.swift`,
  whose docstring carries the option semantics and the device
  measurement — read them there, never restate them) answers
  which windows a native Space hosts from a foreign connection.
  `NativeSpaces.desktopCensus(spaces:)` is the one builder,
  intersecting the per-Desktop lists with the layer-0 owner map
  `AXHelper.allNormalWindowOwners()` reads; a production
  consumer reads it ONLY through `DesktopMemory.readCensus`, the
  one door a test pins too (`DesktopCensusTests` the builder,
  `DesktopCensusSeamTests`, whose
  `testCorePinsEveryDoor` holds that `makeTestCore` pins it and
  the per-window `readWindowSpace` to "no compositor"), because
  the builder reads the host's WindowServer under a suite. Boot
  names the owner of each restored filing it keeps from the owner
  map, without the census, once per boot, through
  `DesktopMemory.readWindowOwners`: read that door for who
  owns a window, never for whether one exists, since a closed window
  lingers there. `JumpState.knownWindows` is the one ruled existence
  read; a new reader of the map is a ruling here (#4042,
  `DesktopCensusSeamTests` ▸ `ownerListHasOneReader`,
  `ownerMapReadersAreRuled`). **Nil is absent, never
  faked**: a consumer answers a nil census with its pre-#1146
  behavior (`AwayLedgerTests` ▸ `noCensusIsNoVerdict`,
  `AwayBootSeedTests` ▸ `noCensusSeedsNothing`,
  `LifecycleReasonTests`' `.unknown` clauses), and a new
  consumer owes that clause. The per-window symbol
  (`SLSCopySpacesForWindows`) has FOUR ruled doors and no fifth
  (#1410, #2968, #4233): the census's `SkyLight.windowSpace` behind
  `DesktopMemory.readWindowSpace` — the classifier's hosted/gone
  reading — and three over the `SkyLight.windowSpaces` list, which
  ask a different question (is any host shown): the raise gate
  per window behind `KiwiCore.windowIsOnShownDesktop`, which the
  pocket's keys and KiwiHub's moves read too (`windowIsAway`,
  #4233), the heal stand-down in a batch behind
  `DesktopMemory.readOffShown`, and a hidden app's Move here
  against the Desktops its press found behind
  `DesktopMemory.readWasShown`.
  `DesktopCensusSeamTests` ▸ `rawWindowSpaceReadHasRuledCallers`
  pins every door's sites and the symbol's one spelling, and each
  door's default binding has its own guard (`rawHostReadLivesInSeams`,
  `batchReadIsPinned`). Two readings that must not be
  confused: **"gone" is the SPACE LIST being empty**
  (`SLSCopySpacesForWindows` answering `[]`, or the id on no
  Desktop's list) — never absence from
  `CGWindowListCopyWindowInfo(.optionAll)`, for the reason on
  `allNormalWindowOwners`' docstring. And the census is
  downstream of the removal: the sweep never reads it
  ([accessibility-removals.md](accessibility-removals.md)).
- **Core reads the Space topology through its own
  `desktopMemory.topology`, never a static `NativeSpaces` reader
  (#4171)**, and the GUI through `KiwiCore.desktopReading()`. A
  test pins a topology on its own core, since a process-wide pin
  leaks into every suite that runs while it is held
  (`SpaceReadSeamGuardTests` ▸ `topologyHasOneDoor`,
  `TestCoreSpaceReadPinTests` ▸ `topologyPinStaysOnItsCore`). Give
  a new topology read the empty answer `pinnedOnly` gives the rest
  (#4216, `TestTopologyHostGuardTests` ▸ `liveReadsAreGated`). A
  `NativeSpaces` helper deriving from the topology takes a `reading:
  SpaceTopology` and never reads the statics itself
  (`SpaceReadSeamGuardTests` ▸ `osReadsHaveRuledHomes`).
