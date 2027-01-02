---
paths:
  - "Sources/KiwiDeskCore/State/StateCoordinator.swift"
  - "Sources/KiwiDeskCore/State/WorkspaceManager*.swift"
  - "Sources/KiwiDeskCore/State/SpaceHistory.swift"
  - "Sources/KiwiDeskCore/State/LastSwitch.swift"
  - "Sources/KiwiDeskCore/State/Placement.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+SpaceMemory.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+TilingOff.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Placeholder.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Support.swift"
  - "Sources/KiwiDeskCore/Models/SpaceModel.swift"
  - "Sources/KiwiDeskCore/Models/Space+*.swift"
  - "Sources/KiwiDeskCore/Models/SessionRatios.swift"
  - "Sources/KiwiDeskCore/Models/DesktopKey.swift"
  - "Sources/KiwiDeskCore/Models/HeldOrigin.swift"
  - "Sources/KiwiDeskCore/Models/TilingStart.swift"
  - "Sources/KiwiDeskCore/Models/TemporarySpace.swift"
  - "Sources/KiwiDeskCore/Models/LiveOnlySpace.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceHistory.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TilingToggle.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PlaceholderSpace.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LuaSpaceOrder.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ConfigReload.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Config.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceMint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GuiSpaces.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Reset.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppWideLive.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDeclaredIn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceOrLineupLast.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ModeCycle.swift"
  - "Sources/KiwiDeskCore/Tiling/EffectiveFloat.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingToggleSettings.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+SessionRatioWrite.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+BspSplitSession.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppBarVisibility.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+InPlace.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+SessionSizing.swift"
  # The Space doors and the stores the Space register holds.
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpaceEnds.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileSpaces.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileRename.swift"
  - "Sources/KiwiDeskCore/Power/SleepWakeManager.swift"
  - "Sources/KiwiDeskCore/State/CrossSessionMatch.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Profiles.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopFocusMemory.swift"
  - "Sources/KiwiDeskCore/Profiles/DesktopMemory.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+HeldSpaceReads*.swift"
---

# Spaces: lifetime, session stores, tiling off

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **A per-Space session store follows a Space's renumber and its
  end (#1655).** One keyed by `SpaceID` rekeys where a held Space
  is renumbered (`carryStores(of:to:under:)`, from `moveMembers`)
  and forgets in the one Space drop,
  `forwardWindows(of:to:)`; the Space history's trails and the
  `LastSwitch` record beside them are the instances
  (`SpaceDropHookNeedleTests`); it carries to the origin's number
  where a held Space goes home (`refileHeldSpaces`), ahead of the
  drop. A held Space's renumber and its go-home carry one list,
  `carryStores(of:to:under:)` (#4137): a new per-Space session store
  joins it, never one caller alone, and a setting the user made
  there — sizes, the tiling toggle with the Desktop that owns it,
  the stack flip — replaces what the target number held on every
  Desktop, absence included, as does its Monocle hold where it has
  one, while visits and remembered focus merge
  (`SpaceStoreDoorParityTests`, `HeldSpaceHomecomingTests`).
  A dropped Space's screen pin ends in `forwardWindows(of:to:)`
  alone (#4138): no caller clears it by hand, or an apply keeps a
  pruned temporary Space's pin (`DroppedSpacePinTests`).
  A new Space-keyed stored
  property on `StateCoordinator`, `TilingEngine`, `KiwiCore` or
  `DesktopMemory` joins `SpaceStoreDoorParityTests`' register and
  answers each door or gives its reason there; one wrapped in a
  type of its own, as the history is, owes its own door test
  (#4001). The one ruled exception
  is the layout undo stacks, which clear at both instead
  ([state-and-layout-undo.md](state-and-layout-undo.md)). A new store
  that holds a profile's name joins `ProfileStoreDoorParityTests`'
  register, and follows both `renameProfile` and `deleteProfile` or
  says in `left` why not (#4612). A verb walking the Space
  history resolves its trail, shown Space and reachability through
  the one `spaceHistoryWalk()`, and a toggle reads the trail's
  `left`, never the entry behind the cursor (#3206,
  `SpaceHistoryLastTests`). A Space-keyed CONFIG map
  in `TilingSettings` (`gap.override`, `min_window_size_override`)
  does neither: it belongs to the arrangement that declared the
  Space and returns with it (`MinWindowSizeOverrideHoldTests`
  holds the return; a rekey added there is review's, since the
  apply's wholesale settings replace would hide it).
- **A Space whose tiling is off is placed as Floating, through
  the one `StateCoordinator.placementMode(of:)` (#3008).** The
  toggle is per-Desktop, per-Space session state (owner,
  2026-11-09): `tilingToggles` holds the shown Desktop's, and
  `DesktopMemory.tilingToggles` every other Desktop's, swapped at
  each switch by the one `refileTilingToggles` and never at a
  screen move, so a Space moved to another screen keeps its
  toggle; both rekey at `carryStores(of:to:under:)` and forget at
  `forwardWindows(of:to:)`. It sits over the start-tiled value
  `tilingStart` mirrors in (the Space's `tiling.start_override`,
  else the profile's `tiling.start`, else the app-wide
  `tiling.start_global`). The Space's stored `mode`
  never changes, so the Floating gather (#1177) never runs on a
  toggle and resuming lays the same array out again: remembered
  slots, windows opened while off appended (`.last`), closed
  ones gone. A hidden Space about to lose its tiling seeds its
  layout's slots as stash captures first, through the one
  `seedSlotsBeforeTilingOff`, or its parked windows have nothing
  to return to; a held Space going home whose number's tiling
  goes off seeds the same way, and a parked window re-anchored to
  another screen is seeded with its translated frame, never
  written (`HeldSpaceHomecomingTests` ▸ `parkedWindowsComeAlong`).
  A reader that decides HOW a window is placed — the
  layout input, the stash capture, every `EffectiveFloat.applies`
  mode arm, the maximize gates, the App Bar's visibility verdict
  and the drag's reorder gates — takes `placementMode`; a reader
  that names the layout (the config seed, the snapshot, events,
  the App Bar host, the layout menu, `cycle_mode`, the spawn's
  track rule, and the stranded-float recovery, so a toggle never
  re-centres a layout's park) keeps `mode`.
  `TilingOffPlacementSeamTests` reds an `EffectiveFloat.applies(`
  file that does neither, its `storedMode` map the ruled ones. Set
  `tilingStart` only through `KiwiCore.mirrorTilingStart`, called
  where its inputs change (the `tiling` group's settings hook and
  `appWideLiveChanged`), so a read never writes. The focus and
  navigate verbs keep the stored layout's rules while tiling is
  off, and a keyboard swap still reorders the array; a change to
  either owes a ruling on #3008. The toggle rides
  the in-place capture alone (`SpaceSession.tiling`), never
  `snapshot()` or a profile.
- **A Space seeded before any config declares one is
  PROVISIONAL (#1526).** Whoever plants one arms
  `StateCoordinator.placeholderSpace`, and the next config load
  retires it through `retirePlaceholderSpace` unless a source
  declares it — asked of the sources (`declaredSources(of:)` and
  the sidecar's list), never of `referenced`, which records what a
  run touched rather than what a source declares. An unarmed seed
  is a Space nobody made that every launch brings back
  (`PlaceholderSpaceTests`).
- **The live Space order is itself each Space's place: order Spaces
  through `StateCoordinator.orderSpaces`, or `placeSpace` for one,
  and store no place beside it (#4530).** Hand it the Spaces your
  door knows. One the list does not name stays behind the Space it
  stands behind, and a held one goes last, unless the list names it
  because it is going home. A config load and the first arrangement
  of a session go through `orderLoadedSpaces` and
  `orderAppliedSpaces`, which put what only an earlier source seeded
  behind the named ones (`SpaceOrderDoorsTests` ▸ `firstApplyLeads`). A door that pushed the unknown ones to the
  end lost the place of every Space made next to another
  (`SpaceOrderSeamTests`, `SpaceOrderMergeTests`,
  `SpaceOrderDoorsTests`).
- **A Lua-owned config's Space order is `init.lua`'s
  first-reference order, imposed on every load (#3625).** Keep
  `WorkspaceManager.referenced` an ordered ledger, and reorder
  through the one `applyLuaSpaceOrder` in `loadConfig`'s
  non-GUI-managed branch, ahead of `reapplyActiveProfileState`, so
  an active profile's order still wins; a Space the run never named
  stays behind the Space it stands behind (#4530; ruling 2026-12-31).
  A door that places or shows a
  Space enters only a Space it creates in `referenced`, or the run
  reimposes the live order (`LuaSpaceOrderTests` ▸
  `displayResolveKeepsTheScript`). A second Lua-side order source,
  such as a `set_space_order` verb, owes a ruling on #3625.
- **Never store which Space a window holds PER DESKTOP; do store
  it per PROFILE (#1230).** The two look alike and are
  opposites, and the discriminator is **when the record is
  authoritative**, not who owns the fact. A window's Desktop is
  read from the compositor continuously, so a copy is read while
  the thing it copies is still moving and every disagreement
  loses or duplicates a window. A profile's partitioning is
  written as that profile goes inactive and read as it comes
  back, so the store and live truth are never both authoritative
  and cannot disagree.
  The weaker form of this — "KiwiDesk's own fact versus the
  WindowServer's" — does NOT hold and must not be restated: the
  away ledger's `AwayWindow.nativeSpace` is a stored copy of a
  WindowServer fact, admitted because a census reconciles it
  continuously. That is the one such WINDOW→Desktop ledger; a
  second owes the same reconciliation and the argument for why it
  needs to exist at all. (`lastDisplaySpaces` copies a compositor
  reading too, and is re-read each switch rather than
  reconciled.) `ProfileSpacesSeamTests` pins one door per axis,
  and pins every `[DesktopKey: …]` map in `KiwiDeskCore` against
  a named register so a new one has to argue for itself — the
  GUI's own binding rows are outside that scan;
  `KiwiCore+DesktopSpaces.swift` carries the argument.
  **A choice the user makes on one Desktop may be keyed by the
  Desktop's native id (#2771)** — it copies nothing from the
  compositor — but only as session state, read through one door
  every reader takes as a required argument, rekeyed at
  `carryStores(of:to:under:)` and forgotten at `forwardWindows(of:to:)` like any
  per-Space session store; `stackFlips` and the session sizes
  (#2921) are the instances — a store also keyed by arrangement
  files under the one `sizingOwner(of:)` (a held Space's origin,
  else the arrangement an apply in flight installs, else
  `liveArrangement`), its clears each name the axis they reach
  (Desktop, arrangement or Space), and a renumber or drop of a
  Space reaches only the arrangement whose Space it is, read while
  the hold that names it still stands (#1230)
  (`StackFlipSeamTests`, `SessionRatioSeamTests`) — a reader names
  the Desktop through `shownDesktop(of:)`, never a resolver of its
  own, which is review's since nothing scans for a second — and a
  new native-id-keyed map joins `ProfileSpacesSeamTests`' register
  with what it holds. A
  per-Desktop choice that must outlast the session is a profile
  bound to that Desktop, never a durable map. A native id names a
  Desktop within one login only, so such a store may ride the
  in-place capture alone, never `snapshot()` or a profile — the
  session sizes are the instance (#2921,
  `SessionRatioCarryTests` ▸ `plainCaptureCarriesNone`).
- **Ask the adoption state, through `KiwiCore.liveArrangement`,
  which arrangement that store is filing FOR** — a saved profile
  or a composed Standard (#1829) — rather than reading or adding
  a second answer beside it. The obligations that fall on moving that name
  are [profiles-adoption.md](profiles-adoption.md) ▸ "Whose
  arrangement is live", which is where they load: this file's
  `paths:` do not reach
  `Sources/KiwiDeskCore/Profiles/**`, where every toucher lives.
- **A profile's record beats where a window departed from
  (#1248).** The remembered Space answers ONCE across every
  profile, so for a window not in state the two authorities
  disagree and the ledger wins by default — the same window then
  landing in a different Space depending on whether it happened
  to be on another Desktop at switch time, which the user cannot
  see and did not choose. A profile becoming live therefore
  re-files an absent window it has a record for, through the one
  `StateCoordinator.refileAway`; a window the profile has never
  seen keeps its memory, matching the live half's "stays where
  the prune put it". **Re-filing to the Space a window is ALREADY
  remembered in is refused rather than a no-op** — the #1207
  return rank goes with the move, so a redirect that changes
  nothing spends the slot and the window comes back last after
  any switch (`AwayProfileSpaceTests`).
