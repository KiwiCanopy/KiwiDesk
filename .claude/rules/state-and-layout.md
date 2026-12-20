---
paths:
  - "Sources/KiwiDeskCore/State/**"
  - "Sources/KiwiDeskCore/Tiling/**"
  - "Sources/KiwiDeskCore/Layouts/**"
  - "Sources/KiwiDeskCore/Commands/**"
  - "Sources/KiwiDeskCore/App/**"
  - "Sources/KiwiDeskCore/Tabs/**"
  # `Space` and the values it holds live in Models, so the
  # flat-array rule and the per-space session state below govern
  # an editor there. parity-tests.md and config-vocabulary.md
  # glob it too — they own the mirror and the naming halves,
  # this one owns the shape.
  - "Sources/KiwiDeskCore/Models/**"
  # The snapshot's writes and its boot read live here, so the
  # snapshot bullets below govern it; the rest of Power is not
  # state.
  - "Sources/KiwiDeskCore/Power/CrashRecovery.swift"
---

# State, tiling & layout

Canonical for this subsystem (AGENTS.md §1 and §5 index it). Every
section below binds an edit here.

Contents — one line per `##` section; a new section adds its line:

- Spaces and their members
- Placements, bounds and the layout context
- Window arrival, moves and app rules
- Away Desktops, pockets, sticky and fullscreen windows
- Focus, recency and z-order
- Sizes, resizes and scrolling
- Tiled or floating
- Snapshots, restarts and restore
- Float placement, applies and passes
- Cross-layout logic must account for each layout's navigation model
- macOS native tabs are one `NSWindow` per tab, coalesced temporally

## Spaces and their members

- Windows live in a **flat `[WindowID]` array per space**. Do not
  introduce tree or container structures into state or layout code.
- **A per-Space session store follows a Space's renumber and its
  end (#1655).** One keyed by `SpaceID` rekeys where a held Space
  is renumbered (`moveMembers`) and forgets in the one Space drop,
  `forwardWindows(of:to:)`; the Space history's trails and the
  `LastSwitch` record beside them are the instances
  (`SpaceDropHookNeedleTests`). The one ruled exception
  is the layout undo stacks, which clear at both instead (the
  bullet below). A verb walking that
  history resolves its trail, shown Space and reachability through
  the one `spaceHistoryWalk()`, and a toggle reads the trail's
  `left`, never the entry behind the cursor (#3206,
  `SpaceHistoryLastTests`). A Space-keyed CONFIG map
  in `TilingSettings` (`gap.override`, `min_window_size_override`)
  does neither: it belongs to the arrangement that declared the
  Space and returns with it (`MinWindowSizeOverrideHoldTests`
  holds the return; a rekey added there is review's, since the
  apply's wholesale settings replace would hide it).
- **A user act that changes a Space's arrangement runs inside a
  layout undo bracket (#3515)** — `recordingLayoutStep`, or the
  gesture and glide brackets in `KiwiCore+LayoutHistory`. A door
  that rearranges without `execute` opens one, or its change reads
  as unrecorded and clears that Space's history. A rewrite no user
  chose — a config load — takes `undoable: false`, which clears
  rather than records. The undo stacks are a per-Space store that
  CLEARS at `moveMembers` and `forwardWindows(of:to:)` rather than
  rekeying, since every step names the old Space id. A new `Space` field
  joins `SpaceArrangement` or that suite's ruled-out list
  (`SpaceArrangementParityTests`). A window opening or closing,
  a minimize, a hide and their returns included (#3878, #3882,
  `LayoutUndoMinimizeTests`, `LayoutUndoHideTests`), rebases the
  stacks rather than clearing them (#3601), through
  the event fold's rebase in `KiwiCore.handle` (`layoutUndoFold`
  ahead of `state.apply`, `rebaseLayoutUndo` after the handler's
  last write; `LayoutUndoRebaseTests`). A native tab's rekey
  renames the window in every step and an open act's before
  through `rekeyLayoutHistory` in the rekey handler (#3996); a
  new window-keyed field of `SpaceArrangement`, or a new id-keyed
  store in the undo ledger, joins that rename
  (`LayoutUndoRekeyTests` ▸ `rekeyMovesEveryWindowField`). A new
  door that changes
  membership outside an act and should keep history goes through
  that rebase, and a new spawn branch that should rebase sets
  `AppliedEffects.spawnPlaced`; a return by rank that should
  rejoin the steps sets `AppliedEffects.rankPlaced`, only where
  its departure left the steps; all three are review's,
  since no scan can name a membership door. Which departures
  leave the steps is `WindowGoneReason.leavesStoredSteps`, never
  a list of reasons in the rebase; a departure event whose arm
  classifies nothing joins `layoutUndoFold`'s event list and
  answers `KiwiEvent.impliedGoneReason`, or it clears lazily. A
  rank return puts the window in the step the fold found at its
  live index, so the top step meets live, and in an older step at
  its rank among that step's windows (`LayoutUndoHideTests`). A
  rebased removal forgets a window's BSP splits exactly where the
  live store does, both reading
  `WindowGoneReason.endsWindowRecords`, or the next undo goes
  inert; a new ender of `forgetBspSplits`, or a gone reason the
  rebase starts admitting, decides both together
  (`LayoutUndoMinimizeTests` ▸ `minimizeKeepsTheSplit`). The argument is
  `docs/design-decisions.md` ▸ *Layout undo validates instead of
  hooking*.
- **A Space whose tiling is off is placed as Floating, through
  the one `StateCoordinator.placementMode(of:)` (#3008).** The
  toggle is per-Desktop, per-Space session state (owner,
  2026-11-09): `tilingToggles` holds the shown Desktop's, and
  `DesktopMemory.tilingToggles` every other Desktop's, swapped at
  each switch by the one `refileTilingToggles` and never at a
  screen move, so a Space moved to another screen keeps its
  toggle; both rekey at `moveMembers` and forget at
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
  to return to. A reader that decides HOW a window is placed — the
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
- **A Lua-owned config's Space order is `init.lua`'s
  first-reference order, imposed on every load (#3625).** Keep
  `WorkspaceManager.referenced` an ordered ledger, and reorder
  through the one `applyLuaSpaceOrder` in `loadConfig`'s
  non-GUI-managed branch, ahead of `reapplyActiveProfileState`, so
  an active profile's order still wins; a Space the run never named
  keeps its relative order behind. A door that places or shows a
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
  `moveMembers` and forgotten at `forwardWindows(of:to:)` like any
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
  are [profiles.md](profiles.md) ▸ "Whose arrangement is live",
  which is where they load: this file's `paths:` do not reach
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
- **`moveWindow` re-files a window into its own Space, so a door
  that must not re-file asks the window's Space first** — after the
  sticky gate, which answers a sticky window's own Space with its
  pill — as `move_to_space` does (`MoveToOwnSpaceTests`).
- **A command door that files through `moveWindow` never answers
  `.ok` over a refusal its gates drew** (#3990): it asks
  `spaceMoveRefusal` and `stickyMoveRefused` — the latter at the
  landing it hands `moveWindow` — before the call, as
  `move_to_space` does, or judges the membership after it, as
  layout undo does (`MoveToSpaceStickyAnswerTests`,
  `TravelerFocusedCommandTests`).
- It follows that **a new per-`Space` field is keyed by
  `WindowID` or it is SHARED across Desktops** — the Desktop
  partition is emergent from window residence, and a per-window
  record partitions by Desktop for free. Do not restate which
  fields are which — here or in a docstring — since that list is
  true the day it is written and silently false after (#614);
  read `Models/SpaceModel.swift`'s stored properties, the only
  statement of it that cannot disagree with itself.

## Placements, bounds and the layout context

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
  `AreaDesktopSwitchSeamTests`). A merge reaches the live memory
  through `remapAreaSpaces` at the one split feed.
  A Space switch that shows several areas at once hands the others
  to `switchSpace`'s `alsoShowing`, never a `show(_:on:)` loop
  beside the switch: a loop retiles and emits per Space, and a show
  on the active area takes the focus (#3821, `FocusSpacesTests` ▸
  `onePass`, `FocusSpacesTests` ▸ `seamSkipsTargetArea`).
  A switch that leaves the active Space and every area's shown
  Space as they were emits no `space_change` (#3845). Keep that
  gate in `switchSpace`, never in `emitSpaceChange`: a config
  apply, a restore, a wake or a window drop owes its event with the
  shown Spaces unchanged (`UnchangedSwitchEventTests` ▸
  `emitterIsUngated`). It skips the event alone: the retile and the
  lineup settle still run (`UnchangedSwitchEventTests` ▸
  `focusSpacesShown`, `UnchangedSwitchEventTests` ▸
  `lineupOverTheSameSpaces`), and so does the history visit, which
  is review's.
  A door that activates a Space and wants `lineup_change` after
  its `space_change` runs its retile inside
  `holdingLineupSettle`, never a flag of its own, and settles at
  its tail even where it emits nothing; a config load
  settles the lineup once at its tail, and the lineup trail is
  pruned to `lineups.effective` at settle, so a trail reader
  settles first (#3821, `LineupTrailEdgeTests` ▸ `eventOrder`,
  `LineupTrailGapTests` ▸ `holdNests`,
  `LineupTrailEdgeTests` ▸ `reloadKeepsTheTrail`,
  `LineupTrailEdgeTests` ▸ `deleteDrops`,
  `LineupTrailGapTests` ▸ `nextSettlesFirst`).
  **A door that shows a Space by the user's own act records it
  through `recordingSwitch`, around the state write alone, ahead of
  its retile (#3821 ruling 24).** Every other show — a macOS Desktop
  switch, a screen change, a profile load, a heal, an edit of the
  arrangement (a Space pinned or deleted, a screen split), a follow
  paid after one of them — records nothing; never derive the record
  from a retile or a trail. A follow the user did not ask for hands
  `followSwitch` `byUser: false`, and one that undoes our own
  earlier follow takes that follow's record back through `takeBack`,
  on the branch that returns, as the delayed close does. Each caller
  of `workspaces.activate(`, `show(` and `followSwitch(` states which
  it is in `SpaceShowDoorCensusTests`. Answer "what was shown just
  before" from that one record, never by comparing the Space trails
  with the lineup trail
  (`SpaceOrLineupLastTests`, `LastSwitchDoorTests`,
  `LastSwitchDesktopTests`, `LastSwitchScreenTests`).
- **Never emit `layout_change` from a door that writes a mode
  (#3989).** `settleLayouts` is its one emitter, after the pass,
  against the mode it last announced. A door that writes a mode
  twice — the reset of a config load and what follows it — holds
  the settle to its tail with `holdLayoutSettle`, or a subscriber
  reads the reset as a change (`LayoutChangeSettleTests` ▸
  `unchangedReloadSendsNone`, `LayoutChangeSettleTests` ▸
  `adoptionSendsNone`, `LayoutChangeSettleTests` ▸
  `bootSettlesOnce`).
- Layout algorithms are **pure functions** over that flat array —
  keep them actor-free and unit-testable; no AX or AppKit calls.
- Display **bounds** reach layout only through
  `TilingEngine.visibleBounds` (#531) — layout slots, track
  capacity, the resize spans in `Commands/` and the float region
  in `App/` all read it, never `GeometryUtils.axVisibleFrame`
  directly. A direct call re-imports the host's real screen,
  which is what made identical code build different arrangements
  on a dev Mac and a CI runner (#523).
  `VisibleBoundsRoutingTests` scans the whole `KiwiDeskCore`
  target and fails on an unlisted direct call; **its `allowed`
  map is the exemption list** — which files may call it, and
  why — so add the entry there rather than a note here.
- **A screen's usable area is read through
  `GeometryUtils.visibleFrame(of:)`** (or its flipped
  `axVisibleFrame`), never a bare `NSScreen.visibleFrame` (#1386).
  That member is AppKit's cache, refreshed only alongside
  `didChangeScreenParameters`, which macOS skips on some menu-bar
  auto-hide toggles — a bare read then keeps the hidden bar's top
  and puts what it places under the menu bar. The derivation
  clears the bar the WindowServer draws (`DrawnMenuBars`).
  `VisibleFrameReadCensusTests` reds an unrouted member read in
  `KiwiDeskCore`; its `allowed` map is the exemption list.
- A layout **span** reads one hook further in:
  `TilingEngine.layoutBounds(on:for:)` (#537), which reserves the
  KiwiShelf strip where a bar draws in that Space's layout or the
  pocket rests (#293, #1517, #1731, #2784; the reservation per
  edge is bars.md's) so a resize divides its
  delta by the region the layout filled, not the whole display. Routing
  through `visibleBounds` and then dividing by the display
  passes the guard above and is still the bug —
  `LayoutBoundsRoutingTests` is the second net, and its
  `allowed` map is likewise the exemption list. The exception is
  a rect used as a *containment box* for a window the layout does
  not place: no span, no midpoint, and the painted-strip clamp
  (#242) owns its relationship to a bar. Which files qualify
  lives in that map, not here.
- **A what-if placement hands its settings through, never swaps
  `tiler.settings` (#3719).** `layoutInput`, `layoutBounds(on:for:)`
  and `shelfInput` take an optional `settings:` that
  `placedFrames(of:on:state:settings:)` threads, so the look
  picker's card places the desk wearing a look; a settings read
  added anywhere under that pass takes the value handed in, never
  `self.settings`, or every card silently shows the live look.
  Swapping the live value fires its `didSet` hooks, which re-split
  the screens and set the wallpaper (`LookCardDeskTests`; a new
  live read under the pass is review's, since nothing scans for
  one). The card's shelf pass is the same kind (#3777): the bar
  host, the area's shelf settings and the marks' colours take the
  card's `settings` (`barHost(for:settings:)`,
  `shelfSettings(on:wearing:)`, `stateMarkColors(in:)`;
  `LookCardShelfTests` ▸ `threadsTheLayoutStyle` holds the bar
  host, the other two are review's).
- **A per-space override never carries `appBar`.** The shelf's
  reservation is answered per layout MODE and per screen
  (`shelfEdges(in:on:)`, #1948), and
  the App Bar a Space draws is its mode's; a per-space `appBar`
  would draw a bar where the reservation left the windows, or
  reserve a strip nothing draws on. `MonocleOverrideTests` and
  `ScrollingOverrideTests` list `appBar` in `notOverridable`, so
  their parity check reds an override that gains it until the
  entry leaves that list too; taking it out is the one edit that
  unlocks the move, and it owes a per-space reservation first.
- **Every read of the minimum window size goes through the one
  resolver, `TilingSettings.minWindowSize(for:in:)` (#2237)**, and
  a read for one window through `KiwiCore.minWindowSize(of:)`,
  which hands every window `EffectiveFloat.applies` to Floating's
  floor, so one window has one floor. Never read the stored
  `minWindowSizes` beside a call site: the value is per layout, so
  a raw read answers for no layout and disagrees with the one the
  layout draws. `MinWindowSizeReadCensusTests` reds an unrouted
  read, and its `allowed` map is the exemption list; a Space's
  own value outranking the layout's is `MinWindowSizeOverrideTests`'
  (#2422). Hand the
  resolver the Space the floor is asked for, and nil only where
  none exists (the quit grid, a preview of a layout's own value):
  the Space argument is where #2422's per-Space level
  (`minWindowSizeOverride`) outranks the layout's, so a consumer
  handing nil for a Space it has drops that Space's own value. A
  new `LayoutMode` gets a floor in
  `MinWindowSizes` or an `exempt` entry with its reason
  (`MinWindowSizesParityTests`); the argument is
  `docs/design-decisions.md` ▸ *Minimum window size: per layout,
  one per window*.
- Space identifiers are **strings** and case-sensitive; numeric
  strings and integers are equivalent (`"1"` == `1`).
- A retile may **promise** that every window it touches is
  spring-sized (`BatchSizing.allSpringSized`, #593), which lets a
  shrinking pane slide its shared edge instead of snapping. The
  promise is false for any pass that opens, closes or re-slots a
  window — that reintroduces #45 — so it is opt-in and
  allow-listed by `BatchSizingRoutingTests`. The argument lives
  on `BatchSizing`; it is named here because every site that can
  break it is in `Commands/`, `Tiling/` or `App/`, while the
  subsystem rule that owns it
  ([input-and-animation.md](input-and-animation.md)) only loads
  under `Animation/`.

## Window arrival, moves and app rules

- **A window changing state — float, tile, maximize and its end,
  pocket in and out — is named on its pass through
  `retile(stateChange:)`, never by a pass-wide `animated:` (#2676).**
  The pocket's window parks and returns in one write, its motion
  drawn by the brief pocket (input-and-animation.md ▸ Pocketing's
  motion is DRAWN too).
  The named windows alone follow `animations.on_state_change` and
  spring their size where no newcomer shares the pass; their
  neighbours keep the pass's toggle. A pass names every window whose
  state changed — a follow's re-point names the window left and the
  one arriving (#3063) — and the ring's hold takes the focused one.
  A door whose own pass draws a
  maximize's return passes the ended window (`retireEndedMaximize`
  returns it, `retileEndingMaximize(_:)` requires it); a maximize
  a rearranging write ends returns inside that write's pass. The
  float verb's own placement, outside a pass, takes
  `placeFloating(_:asStateChange: true)` while a detected float
  keeps `on_relayout` (`StateChangeAnimationTests`); `center_floating`
  writes the same way (#3007, `FloatCentreCommandTests`). A verb moving
  a float at its own size resolves it through `floatMoveFocus` and
  clamps through `floatMoveFrame`, never the raw clamp, which reads a
  traveler's home (`FloatCentreRenderSpaceTests`); one stepping by a
  delta also takes
  `FloatMove.holdingTheAsk` against that clamp's push
  (`FloatNudgeRenderSpaceTests`). A float's DEFAULT size — the centred
  placement's and `size_floating`'s — is read through the one
  `defaultFloatSize`, over the `floatGrowBounds` of the Space the
  window renders on and floored at its `plannedMinSize` inside it,
  so `float_size` and the derived size mean one thing to both
  (#3554); a caller passes no floor of its own. A verb that resizes
  a float on the user's own ask fits an aspect-locked app to its
  ratio and writes it at once, and cues the limit
  `FloatPlacement.defaultSize` names; a correcting path never sizes a
  placed float through it, which #3163 forbids
  (`FloatSizeCommandTests`, `FloatSizeSettingTests`).
- The **create fold's spawn grant** — the focus a fresh window
  gets for existing, not one macOS reported — consults
  `ManagedWindow.isTransientOverlay`
  first, and asks **state** rather than the incoming snapshot,
  because the create fold clears the flag when a remembered-tiled
  restore heals the window. A popup that surfaces as an AX window
  collected the whole apparatus of being focused, dismissal
  handoff included, from a grant nobody asked for (#671).
  Weigh the reach before widening this to a slot-wide rule: the
  same flag covers layer-0 dialogs and panels, which `#300`
  ruled behave correctly and want their focus, so barring them
  from the slot would put every focused command on the window
  behind the one being typed in.
  `TransientOverlayFocusTests` pins both arms; the product
  argument lives in `docs/design-decisions.md`. **How an arrival
  may take the focus is ONE mirrored value,
  `StateCoordinator.arrivalFocus` (#3122, #3152)**, written once by
  `KiwiCore.arrivalFocus(of:)` ahead of the fold, as `arrivalDisplay`
  is, and consumed on every arrival. A quiet open's window
  (`.quiet`) takes neither the grant nor a rule follow; a NEW
  window takes the grant only where its app holds the keys
  (`.foreground`), read through the #1322 gate
  (`reportsFromActiveApp`), never a bare `lastActivePid ==`, and
  KiwiDesk's own windows always do (#1281, #1414). The nil arm
  stays for every case but `.quiet`, and `.background` keeps its
  rule follow. A new fold arm that grants focus or sets
  `placedByAppRule` reads that value, never a flag beside it
  (`KiwiVisionAutoOpenWiringTests` ▸ `foldReadsTheMirror`,
  `BackgroundArrivalFocusTests`, `KiwiVisionAutoOpenFocusTests`).
  The fold's TARGET skips the App Rule for a POPUP only —
  `ManagedWindow.isPopup`, an overlay on a raised layer (#1602)
  or with no title-bar button (#2475, a Chromium extension
  popup) — since filed into an unshown Space a popup is parked
  the moment it opens; it asks state, as the grant does. A
  layer-0 overlay with a button, or whose button read did not
  answer, keeps its rule by owner rulings (2026-09-23,
  2026-10-20), so a change widening the skip to the whole flag
  owes that ruling again (`TransientOverlayRuleTests` holds both
  popups, the button and unread controls, the state read and the
  tracker's writes on the no-arrival path). The verdict is an
  ADOPTION fact: its layer and button are never refreshed, so a
  reader past the create fold refreshes both on the recheck path
  first or does not ask it. The fullscreen arm's button read is
  ruled adoption-scoped: a stale `false` keeps a close's verdict
  (#2935, accessibility.md).
- **A window that lands on another screen takes THAT screen's
  space, through the one shared predicate** (#1010):
  `StateCoordinator.screenHome(of:leaving:landingOn:)`. Two
  call sites ask it about the same defect, and **each must gate
  itself so that exactly one answers a given move**: the create
  fold answers only for a departure it WATCHED (never a
  `.restored` filing), and `moveToDesktop` only for a Desktop
  its screen is ALREADY showing (`target.isCurrent`), which is
  the case that produces no departure at all. Answering a hidden
  target in the verb as well is not redundant but WRONG — the
  destination would be the space that screen shows now, while
  the reveal can activate a different one, and the reap would
  then remember the window on the arrival's own display and
  stand the fold's rule down. A third site that needs "which
  space does that screen show for a window landing on it" joins
  the predicate rather than re-deriving it; the stand-downs —
  float, sticky, same display, nothing shown — live on it,
  once. A hand DROP is not that question: it is a verb resolved
  from the cursor, not an arrival resolved from the frame, so
  `relocateDroppedFloat` (#1686) answers it beside the predicate
  and never through it. The product ruling is
  `docs/design-decisions.md`'s.
- **Resolve the arriving frame's screen ABOVE the pure core,
  and let the fold decide from it** (#1010). `KiwiCore.handle`
  writes `StateCoordinator.arrivalDisplay` inside the
  `.windowCreated` arm and BEFORE `state.apply`, which consumes
  it; the decision itself stays in the fold, on pure state. A
  frame is AX coordinates (y grows DOWN) while `Display.frame`
  is AppKit's (y grows UP), so comparing them inside this
  actor-free core is silently wrong on exactly the topology
  that needs the rule — a second screen at a negative y.
  `TilingEngine.screen(containing:)` resolves the pair
  correctly, over `GeometryUtils.axVisibleFrame(of:)`, which
  owns the flip. **Hand it the frame through the one
  `KiwiCore.arrivalFrame(of:)` (#3052)**: a departed window's
  answer is the WindowServer's, since its app's AX frame can still
  read the screen it left when the arrival lands (measured on a
  follow, 2026-11-07, macOS 27.2, separate Spaces on), and the net
  would stand down (`DesktopFollowAcrossScreensTests`). Its gate
  mirrors the fold's `arrivalScreenHome`: widen them together.
  A frame names an area only through `areaPlacement(holding:)`,
  and a parked frame names none there, while the screen read keeps
  the park, whose corner is its own screen's (#3517 ruling 6); a
  caller with no area for a park falls back to the window's own
  area on that screen before the lead's (#3839,
  `AreaDesktopReturnHomeTests`).
  Re-home through `workspaces.add` — the fold's
  own, or `addFocusedToSpace` at the command altitude — never
  `moveWindow(_:to:follow:)`: it fires a focus hand-off, the
  move latch and the #446 wallpaper focus yield, and both
  callers have already chosen their own focus policy.
  A command-altitude re-home also owes what `moveWindow` owes:
  the destination's focus stamp (#22 — `workspaces.add` nils
  `lastFocused` and hands the origin's `focused` to a
  successor) and a retile of its own, since the branch it rides
  may stand down without one. `ArrivalScreenHomeTests` and
  `ScreenHomePredicateTests` pin the rule and each stand-down;
  the verb's re-home reaches no unit test, and
  `ArrivalDisplayWiringTests` and `DesktopMoveRehomeWiringTests`
  pin the two production wirings.
- **An explicit `space:` on a Desktop move is a PENDING
  assignment, paid at the DEPARTURE (#1150)** — never an eager
  membership write for a hidden target, which the reveal
  reconcile would fight (#890's arrival ruling). The command
  records the name (`PendingSpaceAssignment`), the gone handler
  claims it and re-files the departure the fold just recorded
  (`StateCoordinator.redirectDeparture`, which also drops the
  #1207 slot rank, meaningful only in the Space it was taken
  in, unless a KiwiHub swap trades the two windows' records,
  #2884), and the arrival's remembered-space rule pays it; a
  Desktop its screen ALREADY shows files NOW through
  `addFocusedToSpace`, on the same `isCurrent` gate the #1010
  re-home splits on, and the explicit name outranks that
  re-home. A Space assigned to another screen than the
  Desktop's is REFUSED at the parse — the layout would carry
  the window back (#1010) — and a Space no screen owns yet (one
  not yet created: a live one is placed before anything reads
  its screen, see profiles.md for #1994)
  is accepted on ONE screen only: with more it has no settled
  screen (the layout falls back to the key window's, the
  placement resolve to the menu bar's — two readings, and
  #1150's review found them disagreeing), so it is refused with
  the pin hint, never hand-assigned, because the next
  `resolveSpaceDisplays` would move it back and re-open the same
  undo. A shared Desktop names no screen and macOS moves no frame with
  a window, so a move naming a Space off the window's screen writes
  the frame across before the arrival, or that net drops the name
  (#3048). A tracked window writes at its departure, its frame carried
  on `PendingSpaceAssignment`; an away window writes ahead of its move,
  which waits on the write, so a second Desktop move of it refuses
  until the first lands and its command answers from the parse; a
  Move here's hop inside that wait is the residue the landing's
  re-checks do not see. A new crossing
  route writes through `writeCrossingFrame` and `FrameApplier.writeAway`
  rather than a write of its own, which is review's, and a read-back
  asks `readWindowBounds`, never `screenHolding`, whose fallback passes
  a failed write, and stands down once the window arrived. A window the
  write cannot reach is refused through `canWriteCrossing`
  (#3033, `DesktopMoveCrossingTests`, `DesktopMoveCrossingTrackedTests`,
  `FrameApplierWriteAwayTests`, `DesktopMoveSharedSpaceTests`). A
  window already away produces no
  departure: its filing is written at once through
  `StateCoordinator.fileAwayMove`, always `.departed` so the #1010 net
  answers its arrival, a follow onto a shown Desktop owes Move here's
  plain arrival focus and never a #1007 debt, and its move re-reads
  the ledger's hosts in the reap, with no prune, rather than writing
  `nativeSpace`; a plain move is the one reader that takes a parked
  entry, and a follow refuses one (#3034, `DesktopMoveAwayTests`).
  Carry the screen a
  Space lands on ON the resolution
  (`SpaceTargetResolution.space(_:landing:)`) and hand it to the
  sticky gate as `landingOn` — the gate reads a nil assignment
  as "elsewhere", so the thread is load-bearing exactly where
  the carried value and the ledger read disagree
  (`DesktopMoveSpaceGateTests` ▸ the single-screen landing case
  is that arrangement; the assigned case cannot red it). Create
  the Space where it is FILED — the shown route's filing, the
  hidden route's CLAIM at the departure — never at the parse or
  the record, or a refused move or an expired name leaves an
  empty Space (`DesktopMoveSpaceTargetTests` ▸ the bridge
  refusal and the expired name); `livingRememberedSpace` drops a
  record whose Space is gone. At the ARRIVAL the #1010
  screen-home net outranks the name — a Space moved to another
  screen between the command and the reveal is what that net
  exists for — and a change that lets the name win owes that
  suite's arrival-precedence case a new verdict. The explicit
  Space is a MEMBERSHIP write where a bare Desktop move is not:
  it takes `stickyMoveRefused` before anything moves, and every
  membership filing — this route, `moveWindow`, the #1010
  re-home, the Space Bar spring drop — goes through the one
  `fileMembership` (add, float placement or else re-anchor,
  focus stamp, emit), save a swap's trade (#2509), which moves
  two windows in one step through the one `fileTrade` — both
  doors settling through the one `settleFiling`, which
  `PendingSpaceSeamTests` counts —
  never a hand copy of that list, which is how the re-anchor went
  missing once; no fixture can see a float cross fake screens, so
  `PendingSpaceSeamTests` counts the callers and pins the
  re-anchor inside the helper. The ONE ruled exception is the
  #492 drop-commit (`relocateAcrossDisplay`), which files where
  the POINTER placed the window — a float since #1686 — and so
  must never re-anchor; routing it through `fileMembership`
  would move the float off the drop, and
  `PendingSpaceSeamTests` ▸ `dropCommitNeverReanchors` holds its
  body free of both. A float trade (#2887) is the third: the
  window that floats takes the float's frame, already on the
  target's screen, through `settleFiling`'s `placedAt`, handed by
  `fileTrade` alone and placed by `placeFloating(_:at:)`, never
  centred or re-anchored; its flags move ahead of the trade in
  `writeFloatTrade` (`PendingSpaceSeamTests` counts the caller,
  `SwapFloatTradeTests` holds the trade). The ledger is bounded
  and per window, rekeyed on a tab switch; a new route that produces a departure
  claims through the gone handler rather than beside it, and
  `PendingSpaceSeamTests` is the register of those wirings.
  `DesktopMoveSpaceTargetTests` drives both routes and the
  control through the real dispatch and fold,
  `DesktopMoveSpaceGateTests` the refusals and the gate;
  `PendingSpaceAssignmentTests` holds the record.
- **A follow owes the window it sent away a focus, and pays it
  at the ARRIVAL** (#1007). `move_to_desktop_and_follow` onto a
  Desktop nobody is showing cannot focus the window at the moment
  of the move — AX does not list a window on an unshown Desktop —
  so `FollowFocusIntent` records the debt and the `.windowCreated`
  arm pays it, that being the moment the window is addressable
  again. Three obligations, and violating any of them leaves
  the behavioural suites green — `DesktopFollowTests` drives the
  paid path end-to-end and stays green through all three
  (guard-prover, #1007): the debt is recorded **only** for a
  switch that HAPPENED
  (a Desktop already shown produces no vanish and no reveal, so a
  debt recorded there is never drained); paying it is a space
  SWITCH — activate, focus, emit — because a bare focus leaves
  `focusedWindowID` naming the space the user left, so their next
  command acts there; and the departure stands the close-return
  raise down through the one `closeReturnRaiseStandsDown`
  predicate (the #936 clause below) rather than beside it.
  Key the drain to the arriving WINDOW, never to the reveal: a
  reveal is not scoped to the window that owes, so an unrelated
  switch inside the drain window would pay the debt and yank
  focus mid-swipe.
  A follow's eager departure takes its presence from the host
  `departEagerly(_:to:)` names, hosted and unshown, over any answer
  `gonePresence` read, never over no answer, where a ledger entry
  would have no census behind it (#3052,
  `DesktopFollowAcrossScreensTests` ▸ `departureIsNoClose`,
  `noAnswerFilesNoEntry`); a new eager route names its host the same
  way. The argument is `docs/design-decisions.md`'s.
  `FollowFocusSeamTests` is the register of the production
  wirings — add a site there in the same change, since deleting
  any one of them leaves `FollowFocusIntentTests` fully green
  while the follow silently stops carrying focus. The ruling is
  `docs/design-decisions.md`'s.
- **The window switcher's Move here owes a plain ARRIVAL focus, never a
  follow (#1875).** `JumpState` records it only where a move was
  DISPATCHED for that window — a hop the bridge accepted, an
  un-minimize — so the arrival is certain; the `.windowCreated`
  arm pays it with a bare focus while the Space it was owed for
  is still active. **Its two debts are paid apart (#2883)**: the
  filing — a Move here that landed elsewhere filed there through
  `fileMembership` (a hidden Space parks it), a hopped float
  placed through `reanchorFloat`, both only while that Space
  exists and the sticky gate passes — is the move the user asked
  for and is paid at the arrival whatever was pressed, focused
  or switched since, never ahead of the arrival, which may not
  come; only the focus stands down off that Space or after a
  press or a commanded focus since. Past
  `FollowFocusIntent.drainWindow` neither is paid
  (`JumpFocusTests`, `JumpMoveHereCrossScreenTests` ▸
  `pressStillFiles`). KiwiHub's swap with a window on a hidden
  Desktop (#2884) pays both of its halves through these same
  doors, never a payer beside them. The hop goes first, so no
  refusal leaves yours on another Desktop. The two windows trade
  their departure records whole, rank and break provenance as one
  value: the away window's record is taken unpromoted
  (`takeDepartureRecord`) and rides your pending name
  (`carry(_:to:)`), and `redirectDeparture` hands your own record
  to the hop while it is still away, so its arrival fold returns
  it into your slot; an arrival ahead of your departure is seated
  through `Space.seat` on that debt (`JumpState.SwapSlot`)
  (`JumpSwapAwayTests`, `PendingSpaceSeamTests`). Its swap with a
  minimized window rides Move here's un-minimize the same way and
  writes nothing to yours before the arrival; at the arrival, after
  the focus payment and off the handler (`JumpState.afterArrival`),
  yours is minimized first and the arrival seated only once that
  write took, so a refused minimize leaves a plain Move here, never
  yours without its slot (`JumpSwapMinimizedTests`). The hidden-app Move here never takes that
  split: its window is named by the app's first honored focus
  report, not by a dispatch, so a press or a commanded focus
  since stands it down whole (`JumpHiddenAppTests` ▸
  `pressStandsDown`). Keep it off `followFocus`: that debt
  pays as a Space switch and, while it stands, holds the #1207
  return and the #1564 sticky return down — the follow's
  register therefore names no Jump site
  (`JumpActionsTests` ▸ `moveHereAwayPaysAtArrival`;
  `JumpFocusTests` holds each stand-down arm). **KiwiHub's "here"
  is the Space the area under the pointer shows, read through the
  one `moveHereSpace(in:)` over the `PlacementID` `jumpArea()`
  answers** (#3572) by its list's rows, its Move here and its
  Layout line alike, and its Desktops side reads the overview over
  that same area; never a `DisplayID` read, which names a split
  screen's first area — `awayFilingSpace(on:)` is the Desktop
  move's, not KiwiHub's (`JumpHereAreaTests`,
  `JumpMoveHereTargetWiringTests`, `DesktopOverviewAreaTests`);
  and an arm makes that Space active through
  `enterMoveHereSpace` only once its move is dispatched, so a
  refusal switches nothing and the arrival pays in the active
  Space (#2791, `JumpMoveHereScreenTests`); the `move_here` verb
  has no panel and keeps the focused Space. Move here's hop
  (`hopAwayWindows`' `only:`) may take a window from any screen's
  Desktop while `gather`'s keeps its own screen's, and the hop owes
  its focus with `relocates`, since a landing on another screen —
  or under one shared Desktop set — is not certain (#2770,
  `JumpMoveHereCrossScreenTests`). A hop that lands where it was
  filed owes no filing, so its payment places a float through
  `reanchorFloat` itself — a ruled exception beside the #492
  drop-commit, since macOS moved the window with no write of ours
  and an app may report its pre-move frame — and only for a hop,
  never a plain Jump's un-minimize (`JumpMoveHereTargetWiringTests`).
  A Move here on a
  HIDDEN app owes its second debt, `JumpState.owedApp`, to the
  window the unhide brings back focused, and it is paid at that
  app's first HONORED focus REPORT rather than an arrival — ahead
  of `rememberHonoredFocus`, so the #1207 memory files the Space
  the window now holds, and ahead of the focus follow, which would
  otherwise switch away to it; the handler, not the payer, decides
  whether that report retiles (`JumpHiddenAppTests` ▸
  `reportWiring`, `onePass`).
- **Opening an app follows its window into its app rule's Space,
  and only an OPEN owes it (#1599).** The debt is
  `LaunchFollowIntent`, keyed by the app's bundle id because the
  window does not exist when it is owed, and owed through the
  one `oweLaunchFollow` door: by Open or Focus, by `new_window`
  (#1518, which retires its own debt when the app answers that
  it opened nothing) and KiwiHub's ⌘↩ (#3704), both pressing
  through the one `pressNewWindowRow` (`JumpNewWindowTests`), by
  the window switcher's un-minimize (#1875, an open by the same
  rule), and by `noteAppActivation` for an
  activation within `pressGrace` of a click or key-down, of a
  process started within `launchGrace` or showing no window (a
  reopen, an un-minimize — owner ruling 2026-09-23), or of a
  process that started at most `pressGrace` AFTER the last press
  and activates within `coldStartGrace` of its start — a slow
  cold start (#2201) — outside a Desktop switch. That press-keyed
  arm reads the press timing through `pressBefore` alone, and a
  press older than `watchedFor` (KiwiDesk's own start) never
  counts, or the login password launches every restored app
  (`LaunchFollowColdStartTests`) — never on "the app is
  active" or "a press just happened" alone, which the boot scan,
  a switch's arriving app and any app that activates while the
  user types satisfy (the measurements are
  `docs/design-decisions.md` ▸ *Opening an app follows its
  window into its rule's Space*). The fold's only input is
  `AppliedEffects.placedByAppRule`, set where the RULE chose a
  Space other than the active one; the arrival arm CLAIMS and
  pays with `followSwitch` IN PLACE of its own event retile — a
  whole switch, settle included, since no native switch rides
  along, and never after that retile, which parks the new window
  for the switch to bring back (`LaunchFollowSeamTests` ▸
  `paidInPlaceOfTheArrivalRetile`). A window that lands BEFORE
  its app's activation is noted as the ledger's one placement and
  paid by that activation, only where it arrived after the press
  (`LaunchFollowReopenTests`); a press that opened nothing
  retires its debt (`LaunchFollowRetireTests`). Open or Focus owes only where
  nothing of the app is up; one already showing is merely
  focused. A new route that should follow an open owes through
  that door, and a new moment that is "not an open" retires
  through `forget(` beside those there — `LaunchFollowSeamTests`
  counts them, since both seams default inert and a lost wiring
  turns the feature off with `LaunchFollowTests` green. Its bound
  is derived from `FollowFocusIntent.drainWindow` plus one
  adoption-heal period and must stay above the measured heal
  latency (`LaunchFollowIntentTests` ▸ `boundCoversTheHeal`).
  **A NEW window follows owed nothing (#2478)**, decided at the
  claim by the one `spawnVerdict` and never by teaching the
  #1161/#465 distrusts to stand down. What makes it new is
  WindowServer's create, not `.windowCreated`, which a boot
  sweep, an unlock's heal, a re-track and a Desktop reveal also
  emit. Feed `WindowCreateLedger` from `windowServerChanged` alone
  (`LaunchFollowSeamTests` ▸ `ledgerHasOneFeeder`); it reads
  closed until that route reports itself active
  (`LaunchFollowSpawnTests` ▸ `deadRouteStays`), so a new
  adoption pass owes no guard of its own here, and a host
  without the route follows only an open. The process-age and
  press clause is the one `LaunchFollowIntent.spawnFollows`, the
  age read through its `processAge` seam over
  `ProcessIdentity.startAge`, never LaunchServices on the arrival
  path; a create trailing its arrival pays through the one
  `spawn` slot within `lateCreateBound`, as a whole
  `followSwitch`. Which filings may follow stays the fold's
  `placedByAppRule` alone, so a door that must not follow keeps it
  unset rather than adding a check at the claim
  (`LaunchFollowSpawnTests`, `LaunchFollowSeamTests`).
  **A launch's popups ride the owed follow (#3189).** The fold
  names the rule it skipped for a popup
  (`AppliedEffects.popupSkippedRule`) and files it where the user
  is, as before; the claim's door notes it on the debt only
  while that app's debt stands, and
  `payLaunchFollow` files each rider still in the Space it opened
  in through `fileMembership`, ahead of the switch
  (`LaunchFollowSeamTests` ▸ `ridersFiledAheadOfTheSwitch`). Keep
  the riders inside the debt's one value, handed out by its claim
  alone, so nothing that ends the debt can leave them, and the
  unowed arm carries none (`LaunchFollowRiderTests`,
  `LaunchRidersLedgerTests` ▸ `endersRetire`).
  **A lens's quiet open (#3122) is owed through the same door**,
  `oweLaunchFollow(quietly:)`, onto the ledger's `quietOpen` slot:
  one focus move, claimed ahead of the follow at the first member
  arrival and paid by a bare focus, never a switch, within
  `quietBound`. Its apps' activations owe no follow while the mark
  stands, `record` and `forget(keeping:)` retire it with the debt,
  and a new owe or retire of it joins `LaunchFollowSeamTests`'
  register (`KiwiVisionAutoOpenFocusTests` holds each cancel).
  **`open_in_background`'s hold (#3141) is the ledger's
  `holds` slot**, per app and stamped per app, never the lens's
  `quietOpen`: owed at the verb beside the quiet mark, lifted by
  `record`, never retired by an activation. It is claimed ONCE per
  app at whichever door comes first, the app's activation
  (`noteAppActivation`, since its first window is adopted late) or
  the focus report of its tracked window, which sits ahead of the
  #1161 re-assert. The activation's own report, asked after the
  door ran, is handed back with it inside `echoGrace`, never by a
  second claim: the echo is marked by the activation door's
  hand-back alone and ended by that app's next activation
  (`holds.noteActivation`), unlike the hold, which no activation
  retires. The hand-back is `focusWindow`, the command
  path (#1281), and drops the app's windows from the #1161 ledger
  so a second take is honored. **A Space the open named (#3152)
  is the quiet mark's own** (`noteQuietApps(_:at:place:)`, read as
  `.quiet(into:)`): it takes the app rule's place in the fold,
  below `held` and through the rule's gate, is re-checked against
  a living Space there, and never follows. A new quiet-mark writer
  files a Space or a Desktop only through that `place`, and a new "the user took
  the app" moment lifts it with `liftQuietSpace`, beside the two
  doors' click reads and `record`, whatever the hold's state
  (`OpenInBackgroundSpaceTests`). The arrival's #1322 read is the
  one arrival read that may ask LaunchServices, for sibling-process
  apps only, and is no precedent for another. **A Desktop the open named (#3153) is the
  mark's own place too**, one `QuietPlace`, so the fold never files
  a window the arrival also moves. The arrival sends only an arrival
  the provenance door reads as new, never a reveal or re-track, and
  only through `moveQuietArrival`'s call of `moveToDesktop`'s own
  body, never a copy, in place of the arrival retile, which still
  runs when the send is refused. The verb asks every check that
  needs no window up front (`spaceLandingRefusal`, shared with
  `resolveSpaceTarget` and held by `DesktopMoveSpaceGateTests`; a
  Desktop already shown), so a refusal left for the arrival is the window's own
  (`OpenInBackgroundDesktopTests`, `LaunchFollowSeamTests` ▸
  `wiringsArePinned`). A create trailing its arrival waits through
  the door's hold: `settleArrival` hands it to `settleQuietArrival`, which sends it
  through the same `sendQuietArrival` once it lands, standing down
  on `departing`, and logs an expired one where it stays. Accepted residue: on a host with no
  create route, a re-track of a window moved back by hand is sent
  again. A new door claims through
  `holds.claim(` and joins `LaunchFollowSeamTests`' register
  (`OpenInBackgroundHoldTests`, `OpenInBackgroundSeamTests`).
  **Every reader of "was this arrival created" goes through ONE
  door with ONE late-create resolution (#2630)** — the follow,
  the `window_created` reason, and any pocket claim (#2629, #2612)
  take the provenance `handle` reads once ahead of the fold
  (`KiwiCore.arrivalProvenance` over `ArrivalProvenanceDoor`, the
  one reader of `WindowCreateLedger`), and a consumer
  that must wait for a create waits through the door's hold,
  settled once in `settleArrival` by the create (off the
  WindowServer drain), by `lateCreateBound`, or by its window's
  destroy, re-key or app exit — never by a consumer's own timer
  or ledger read. A boot step's adoption answers existing on every
  host (`EventLoop.adoptsAsBootStep`). Never hold an id
  WindowServer already created, since a re-show gets no second
  create (#2867): a close return reads new on every host, and
  every provenance consumer takes it as new save the spawn follow,
  which stays (`LaunchFollowSpawnTests`), the door taking
  the fold's `closedDepartures` mark — a pocket window's close
  included — as an input and never keeping a set of its own; any
  other id whose ledger create is at least the bound old reads
  existing (`ArrivalKnownWindowTests`). Only what a consumer owes
  waits; placement, focus and the retile never do. A new consumer
  adds its arm to `settleArrival` — an arm that changes state
  ahead of the owed event, so the event reports where the window
  landed, and the follow last — and stands down on `departing`. A
  consumer inside the fold takes the value `handle` read, never a
  read of its own (`ArrivalProvenanceSeamTests`,
  `LifecycleArrivalReasonTests`).
- **An app rule files a window at most once, and never after the
  user acted on it (#3341).** The create fold reads the rule through
  the one `StateCoordinator.appRuleSpace(of:)` — a titled rule over
  the bare one. A window whose title matched no titled rule there is
  recorded in `titledRulePending`, and only where the fold's rule
  gate was open, no follow was owed, neither a Pocket key's claim
  nor a quiet open held the window, and the arrival's provenance
  read `.created`, `.awaitingCreate` or `.closeReturn` (the stamp
  `handle` mirrors in, `watchedOpen`), so a boot
  sweep, a re-track or a heal records nothing. A match found while
  the arrival's create is still due waits for `settleArrival`,
  whose arm runs after the pocket claim's, pays it on a created
  settle and ends the record past the bound; a departing settle
  leaves the record to the departure's own fold. A host whose
  create route is not live records only a close return, every
  other arrival reading `.unreported`
  (`TitledRuleLateMatchTests` ▸ `closeReturnRecords`). Its first
  matching title
  report files it through `payLateTitledRule`, which reads the press
  and the `CrossSessionMatch.titleSettle` bound against the arrival
  stamp mirrored in like `arrivalDisplay`, and stands down for the
  focused window, which a move without a follow would strand. A
  late filing goes through `fileMembership(restoring: true)`, never
  `moveWindow`, and sets no `placedByAppRule`, so it owes no follow
  and stamps no user filing (review's). A user filing
  (`stampUserFiling`), a destroy, the app's exit and the #634 reset
  end the record, a rekey moves it (`WindowRekeyParityTests`) save
  for an arrival whose create is still due, which it ends, and a
  new door that
  files a window for a rule ends it the same way
  (`TitledRuleLateMatchTests`, `TitledSpaceRulesTests`).
- **An app's windows are walked through ONE ring (#637, #3131).**
  Open or Focus's repeat press and `focus_app_window` step it through
  the one `cycleAppWindow`, which builds it with `cycleRing`; a verb
  that walks an app's windows — a follow variant, a bar chip's cycle
  — takes that step or that ring, never a ring of its own, which
  would drop the away reach, the frontmost check, the sticky arm or
  the overlay exclusion the day one copy changed. A new reader of
  either joins `AppWindowCycleSeamTests` ▸ `sitesArePinned` with its
  reason; the step's outcome names each refusal
  (`AppCycleStep`), so a new caller answers each case.
- **A new writer of focus recency alone stamps a window its app has
  focused (#3971).** A launched app reports its first window before
  KiwiDesk observes it, so `stampArrivalFocus` asks the app which
  window that is and `followLaunch` stamps the one it went to.
  Neither stamps a background or returning arrival, nor the boot
  scan's or a switch's first fold, and a stamp whose window is read
  later takes the place it reserved, never a newer one
  (`ArrivalFocusStampTests`; `LaunchFollowTests` ▸ `launchFollows`).

## Away Desktops, pockets, sticky and fullscreen windows

- **A Desktop switch is not a close (#1207).** Leaving a Desktop
  folds its windows as destroys, and the close-return walk moves
  `Space.focused` down the departing windows to nil — or onto a
  carried sticky window (#1145), the one member that stays — so
  on the return the first re-track used to take the vacancy
  (#636's nil arm) and the settle asserted it. Each space's last
  HONORED focus is remembered in `DesktopMemory.honoredFocus`,
  written at the focus REPORT (`handleWindowFocused`, after the
  honored verdict) under the native Space the WindowServer hosts
  the window on (`NativeSpaces.nativeSpace(of:)`) — a writer
  other than the report goes through `rememberHonoredFocus` and
  joins `ReturningFocusSeamTests`' register; the frontmost seed
  (`seedStartupFocus`: boot, the AX grant, the wake restore) is
  that one other writer, OS truth about the window focused NOW,
  and so retires a standing return debt as a report does (#1345,
  `StartupFocusSeedTests` ▸ the seed's two cases) — never a fold,
  never the switch handler, and never under a cached
  Desktop: the device showed a fast app's own AX observer folding
  its windows BEFORE the switch notification, so a handler-time
  read remembers a focus the walk already moved, and a report
  that beats the handler would be stamped with the Desktop being
  LEFT (log, 2026-09-02; the same measurement is the #40 caveat
  on `WindowGoneReason.classify`'s stamp). The arrival arm owes
  the target space's entry for the snapshot's `mainCurrentSpace`
  — the main display's current native Space, with the global
  fallback where the topology cannot name that display (shared
  mode) — as
  `DesktopMemory.returnFocus`, a second `FollowFocusIntent`
  INSTANCE (same drain key, the arriving window; same
  cardinality), only for a window GONE from state: a present one
  — a carried sticky, or a window macOS restored and KiwiDesk
  already honored — needs nothing, which is how the restore
  never prefers the sticky and never yanks a focus the OS got
  right; and a focus HONORED in the active space while the debt
  stands RETIRES it (`rememberHonoredFocus`, the third reader of
  the debt) — the report is the OS's or the user's own choice,
  and the owed window's later arrival must not pay over it (CI,
  2026-09-02: `OpenOrFocusRingTests` ▸ the re-track after the
  focus report). The payment claims BEFORE it raises, so its own
  echo finds nothing to retire. The one PRESENT window a return
  does owe is a carried sticky window its Desktop was LEFT with
  (#1564): filed at the DEPARTURE by `rememberDeparture` from
  `lastHonoredOn` — macOS's restore report beats the handler and
  overwrites the memory, so the departure's filing is what
  survives; the handler only COPIES that report-time memory and
  never reads a live focus — owed by `oweStickyReturn` behind the
  follow's precedence, taken at the head of every settle and paid
  there by `payStickyReturn` once the carry landed, standing down
  on a press or a commanded focus since the return — never on a
  focus REPORT, unlike the #1207 debt, since macOS's own restore
  may land after the handler and is the report this debt
  overrides; a ⌘-Tab inside the settle's 600 ms is the residue
  (`StickyReturnFocusTests`, `ReturningFocusSeamTests`). The `.windowCreated` fold takes the debt mirrored in as
  `returningFocus` (the `arrivalDisplay` pattern) and rules two
  clauses: the owed RETURNING window takes the focus even beside
  a non-nil one — and into the ACTIVE space only
  (`ReturningFocusFoldTests` ▸ `returnIntoInactiveSpaceIsNotPaid`)
  — and while it is still `.departed` from that space no other
  returning window may claim the vacancy. The arrival arm
  RETIRES the last return's debt before deciding whether to owe
  a new one — a debt lives from one return to the next, never
  across a return that owes nothing — and owes nothing while a
  follow (#1007) stands: the verb named its window, and two
  debts paid on one arm would let the last re-list win. The
  payer runs in the `.windowCreated` arm, where the owed window's
  arrival ENDS the debt either way — raised with the settle's own
  shape (`refocusRetile: false, warp: true`), so the state pick
  becomes the OS's and the arrival retile pans to it, or dropped
  where the fold declined; `desktopSettle` stands its refocus
  down while the debt is owed — raising `Space.focused` there IS
  the first-in-row jump — and an unpaid debt expires at the
  follow's bound, macOS's own restored focus standing (the
  accepted-limitations row); the #634 arrangement reset forgets
  the memory with `rememberedSpaces`. A window returning from a
  CLOSE is a NEW window (#1414/#1561): the gone handler marks the
  departure through the one `rememberClosedDeparture`, inside its
  `closed` arm and nowhere else — a Desktop `vanished` keeps
  #636's rule, a hide #913's — and the fold, consuming the mark
  on EVERY arrival, drops the departed memory, the slot record
  and any restore filed over them since — frame included, the
  close outranking a snapshot adopted after it
  (`ClosedReturnPlacementTests` ▸
  `restoreFiledAfterTheCloseDoesNotOutrank`) — and takes the
  new-window path: the app rule, else the active
  Space, the focus a new window gets there, its old slot and
  break given up (`ClosedReturnPlacementTests` ▸
  `closedReturnLandsWhereYouAre`, `closedReturnFollowsTheAppRule`,
  `closedReturnGivesUpItsSlot`); the departed memory and the
  slot record are read at a return only where no mark was filed
  — a Desktop `vanished`, a hide — and a placement path that
  reads them for a marked return re-opens #1561. The mark rides
  the re-key with the departed memory
  (`ClosedReturnFocusTests` ▸ `markFollowsRekey`, and
  `WindowRekeyParityTests`' count) and a path retiring that
  memory retires the mark beside it; and the report
  that follows is intended, never an exemption in the #1161
  predicate (`ClosedReturnFocusTests`, `ClosedReturnSeamTests`
  the one writer inside the arm). The ROW comes back too: a
  departed window carries its slot in `departedSlots` —
  written at a departure by `rememberDepartedSlot`, and at a
  restart by `rankRestoredRow`, `seatTrackedPending` and
  `refilePending` alone, whose
  ranks order the restored row and then the carried list and
  carry no break provenance or hand-off link, so
  `forgetRestoredFiling` retires one with nothing to promote
  (#2907; the residue is `docs/accepted-limitations.md`'s).
  Write a `.restored` filing only through `remember` or
  `refileAway`, which retire any older slot,
  `renameRememberedSpace` being the one carry that keeps its
  rank, so no `.restored` filing inherits a slot no restart gave
  it (#3879, `RestartRowOrderTests`,
  `CrossSessionSeamTests` ▸ `restoredHasThreeWriters`) — and the
  fold re-inserts a `.departed` return, and a `.restored` filing
  the restart ranked, by RANK against the members already back,
  a departure counting both as siblings — never at the index,
  which a later slot already back would overtake
  (`ReturningSlotFoldTests`) — and AHEAD of the track spawn
  rule, which placed a return as a new
  window, at index 0 in re-track order under `own_track`/`first`
  (#1387). The return takes back the BREAK it had too:
  `Space.remove` hands a departing head's break to its successor,
  so the record carries the break's provenance
  (`Space.BreakProvenance` — member, head, or handed), read off
  the Space's own `handedBreaks` set, which is the LIVE truth for
  a member still in the row — the record is the copy for a window
  no longer in it. The hand-off has ONE door,
  `handTrackBreakToSuccessor`, which every membership writer
  reaches through `Space.remove`, and a handed break is NEVER
  handed on (owner ruling, 2026-09-15) — the door drops it
  instead, so the hand-off is one hop, its head re-inserts its
  own on return, and a stray break lives at most one Desktop
  stay. The door hands as an OWN break; a writer that MARKS one
  handed (`markHandedBreak`) records its holder on the departure
  record first, in the same fold, and marks from THAT record —
  never from a link an earlier departure left
  (`DepartedSlot.handedTo`, read through the one `handOffTarget`
  ahead of the removal, and spent on EVERY arrival whatever the
  route, since a restore or a re-home returns a window outside
  the departed branch and a mode flip while the head was away
  is where a stale link came from) — so a head minimized, quit
  or moved hands for good, no record being able to reclaim it
  (`HandedBreakEnderTests` ▸ `unrecordedHandOffIsOwn`,
  `staleLinkNeverMarks`, `restoredReturnNeverMarks`). The link
  is consumed by the return's
  take-back and by the promotion, which both refuse a holder
  that dropped the break —
  never a positional guess, since a member back ahead of its
  head sits between the two and a head whose successor already
  held a break handed nothing. A head gone for good makes its hand-off permanent: a
  departure record ends only through `retireDepartureRecord`,
  which promotes the named holder — live, in the Space; away, on
  its record — ahead of dropping it, `DepartedSlotRetireSeamTests`
  refusing a bare `departedSlots[id] = nil` anywhere else, the
  gone handler's `.closed` arm being the one promote-without-retire
  since the rank is kept for later arrivals
  (`HandedBreakEnderTests` ▸ `everyEnderPromotes`,
  `ClosePromotesHandedBreakTests`); a record a KiwiHub swap takes
  out of `departedSlots` (#2884) ends traded, put back, or through
  `retireTakenRecord`, never dropped
  (`JumpSwapAwayRecordTests`) — while a hide or a Desktop
  departure keeps it revocable. The residue the ruling accepts: a
  departing window of ANOTHER Desktop, live in the same-named
  Space for the settle's beat, hands its break into this row the
  same way, and the stray column lasts until that holder's next
  departure (`docs/accepted-limitations.md`). Keep the rank and the provenance
  ONE value, so every ender and the re-key carry both or neither
  (`ReturningSlotTrackFoldTests` ▸ `rekeyCarriesTheProvenance`).
  The secondary-display arm owes nothing — not because it activates
  no Space, which stopped being true in #1230, but because the
  debt is recorded per SPACE at the focus report and paid by the
  create fold, while that arm moves a DISPLAY
  (`SecondaryDisplaySpaceTests`; `accepted-limitations.md`
  carries the residue). `ReturningFocusFoldTests` pins the fold and
  `DesktopFocusMemoryTests` / `DesktopFocusPaymentTests` the path
  through the real handlers, so
  a DELETED site reds there; `ReturningFocusSeamTests` is the
  register of the wirings' placement and order, which is what it
  adds: a site MOVED or DOUBLED still pays in a fixture whose
  events arrive in one order. Add a site there in the same
  change; the follow's own register pins that the follow
  instance never calls `forget()`. The ruling is on the issue and
  in `docs/design-decisions.md`.
- **A window on an away Desktop is KNOWN, in a ledger beside
  the state — never a member (#1146).** `StateCoordinator
  .awayWindows` (pid, app, bundle id, native Space) is written
  on a `vanished` (`KiwiCore.handleWindowGone`) — confirmed by the
  compositor, or named by a follow's verb, which the census then
  reconciles (#3052, the #1007 bullet) — and by the boot seed (`seedAwayWindows`) — a new FILING goes
  through one of those two, never an assignment beside a call
  site (review's: nothing scans for one). **The BOOT SEED admits
  only a window that is UP** (#1234, `AwayBootSeedTests` ▸
  `skipsParked`, `allParkedArmsNothing`): every reader requires
  it, so a parked entry serves nobody, and it can only LEAK —
  nothing tracks such a window, so no return ends it, and the
  compositor still hosts it, so no prune does either. An immortal
  entry keeps the 5 s census armed for the life of the process,
  which is why this is a leak with a cost rather than clutter.
  The gone handler needs no such clause and carries no guard for
  one: it writes only for a window that WAS tracked, and a
  tracked window that is minimized stays tracked, so it never
  reaches that path parked. A THIRD writer would owe the seed's
  clause and a case of its own — the two above see
  `seedAwayWindows` alone (measured, `guard-prover` 2026-09-03). The enders differ by
  what they mean: the RETURN pays whatever named the window (the
  create fold and the arrival arms), the #634 reset forgets the
  memory with everything else (`forgetDesktopFocus`), and the two
  enders for a window GONE FOR GOOD — the census prune
  (`pruneAwayWindow`) and the app's exit (the `.appTerminated`
  pre-fold in `KiwiCore+Events.swift`) — retire what still names
  it through the one `retireAwayDebts(of:)`: the #1207 memory
  and every arrival debt (`AwayLedgerTests` ▸ `pruneRetiresDebts`,
  `exitRetiresDebts`). The gone handler makes the same call for a
  window its app's quit closes (#4002, `AppExitDoorTests` ▸
  `exitRetiresTheDesktopFocus`); a new gone-for-good ender takes the same
  call. The departure's space and rank stay in #1207's two
  records, and the three are read together. An
  entry ENDS on the return (the create fold), on a census that
  no longer hosts the id (`refreshAwayWindows`, which emits the
  corrective `closed` — at the Desktop settle and on the 5 s
  `awayCensus` task while the ledger is non-empty — at
  `awayBackstopInterval` while WindowServer's destroys are live and
  the per-window read resolves, since a destroy of an away id then
  prunes it on `readWindowSpace`'s `.gone`, accessibility.md's ruled
  exception (`AwayDestroyPruneTests`) — on the app's
  exit, on the #634 reset with `rememberedSpaces`, and moves on
  a re-key (`WindowRekeyParityTests`' fixture populates it, so the
  reflection scan discovers the container; `AwayLedgerTests` ▸
  `rekeyFollows` holds the move). A prune retires all three
  records through the one `StateCoordinator.forgetGoneForGood`.
  **What an app's exit decides about a live window is decided at
  that window's close (#4002).** The event loop closes each one ahead
  of `.appTerminated`, at the one door `EventLoop.retireExited`, so a
  new exit route takes that door, and an arm of `.appTerminated` that
  reads `state.windows` runs over nothing. A close that must tell a
  quit asks `KiwiCore.quitsNow(_:)`: the gone handler does, so a
  window still registered at the quit is `closed` whatever the
  compositor says, and so does the close-return, which leaves a
  quitting successor to its own close. A read that finds an
  observed app whose process no longer runs lets it go through
  `EventLoop.letGo(pid:)`, which tells an exit from a running app. A
  test holding a `KiwiCore` quits an app through
  `KiwiCore.quitApp(_:)`, never by folding the event over live
  windows (`AppExitDoorTests`).
  **An app's exit ends every departed window of that app, a
  HIDDEN one included (#3988).** Read which through the one
  `StateCoordinator.goneAtExit(of:)`, ahead of the fold, and end
  each through the pair a prune takes: `forgetGoneForGood` in the
  `.appTerminated` fold and `retireAwayDebts(of:)` in
  `prepareAppExit` (`HiddenThenQuitTests` ▸
  `quitEndsTheHiddenDeparture`, `quitEndsTheHiddenSplit`). Report
  each to subscribers as one `window_destroyed` `closed`, after the
  fold, from `AppliedEffects.closedAtExit`; a departure record
  therefore carries its app's name and bundle id beside the pid
  (#4046, `DepartedAtExitTests` ▸ `listenerReadsTheEndedState`). A new
  kind of departure that names its app's pid joins that accessor,
  never a loop beside it. A filing that crosses a restart arrives
  with no pid: name its owner at boot, in `recordRestoredOwners`,
  under `DepartedOwner.Kind.restored`, and read an arrival as an
  unhide only from `.hidden` (#4042, `RestoredThenQuitTests` ▸
  `quitEndsTheFiling`, `arrivalIsNoUnhide`).
  **A reader that takes a census absence as gone first asks
  whether the window is hosted on one of the census's
  `fullScreen` Spaces** (#2930): the census lists user Desktops
  alone, so a window left on its native full-screen Space is
  absent but alive — the prune keeps it and the Open or Focus
  reach lists it (`AwayFullScreenTests` ▸ `fullScreenHostIsKept`).
  A boot filing for a window on a hidden full-screen Space reads the
  census's `hiddenFullScreenHosts`, never `hosts`, and goes through
  the seed's one admission, `admitBootAway`, which both arms share —
  the UP clause and the carried departure's resume included — and
  files no Space of its own (#2949, `AwayBootSeedTests` ▸
  `seedsFullScreenUnfiled`, `fullScreenResumesCarried`).
  **The ledger is reach and bookkeeping, never a bar row**
  (#1228): the Space Bar draws the Desktop in front of the user,
  so `spaceBarApps` reads `state.effectiveMembers` alone and a
  new bar derivation that merges the ledger is the bug, not a
  feature. A reader that needs a Space's row as it WILL return
  takes `withAwayMembers(_:of:)` — the fold's own rank insert —
  never a hand merge, and a profile's PARTITIONING record is such
  a reader, since a record that omits what is away forgets it on
  every switch (#1248) — and it also takes every window filed
  there that has not arrived, the snapshot's one
  `pendingFilings(in:)` set, a restored filing and a parked away
  window included (#2015, `PartitioningPendingFilingTests`); a
  reader keyed by app takes
  `awayWindows(bundleID:)`. An entry with NO Space (a boot-found
  window nothing has filed) is UNFILED: every reader carries the
  skip branch — `awayMembers(of:)` omits it, `get_state` lists it
  only at the top level — and a new reader owes the same branch.
  A per-away-id side store prunes itself to the ledger at each use
  and re-checks the id, so it takes no ender or re-key wiring
  (`AwayElements`, #2939). What the ledger must never become: a member of `space.windows`
  with a flag (every `space.windows` consumer would gain an
  exclusion, and the return-by-rank fold above would be
  reworked), or a reason for the sweep to remove anything
  ([accessibility.md](accessibility.md)).
  `AwayLedgerTests` pins the writers, the enders and the merge;
  `SpaceBarAwayTests` the bar's ABSENCE of them (#1228);
  `OpenOrFocusReachTests` the reach and the ring;
  `AwayBootSeedTests` the boot filing order;
  `GoneReasonEventTests` the classification through the handler.
  The ruling is on the issue and in `docs/design-decisions.md`.
  **Two residues on that #1228 clause, both measured by
  `guard-prover` 2026-09-03 and neither closable by a scan.**
  First, `SpaceBarAwayTests` pins `spaceBarApps` and nothing
  else: a merge added in another bar derivation — a new item
  builder, the front-app segment — reds nothing, so each new
  author owes the branch deliberately. KiwiHub's Desktops side
  (#1229) is the ruled ledger reader beside the bars: a Desktop
  no screen shows lists the ledger's up windows through
  `awayMembers(of:)`, a shown one its members alone, and a new
  reader there states which half it is
  (`DesktopOverviewTests`). Two halves are ruled beside them
  (#3486): a window away on a full-screen Space lists on its
  remembered Space's line on its host screen's shown Desktop, and
  while that screen shows a full-screen Space the Desktop
  `heldDesktop(on:in:)` names — `tilingToggleDesktop`'s record,
  never a store of its own — lists its members, then its ledger
  windows by rank, then the full-screen ones; the overview's move
  door reads that Desktop as shown through the same resolver
  (`DesktopOverviewFullScreenTests`).
  Second, the bar is kept clean at TWO independent points — the
  member list (`state.effectiveMembers`, which never yields an
  away id) and the resolution (`state.windows[id]`, which drops
  one) — so EITHER alone suffices and restoring only one is
  invisible: re-wrapping the member list in `withAwayMembers`
  left all three cases green until the away-resolving lookup
  came back too. A reviewer reading a half-revert as harmless is
  the failure mode; the pair is the guard, not either half.
- **A pocketed window is KNOWN in its slot, tracked, and never a
  member (#2446).** `StateCoordinator.pocket` names it and
  `windows` keeps it, but no Space lists it — the away ledger's
  shape above, for the same reason. So a new reader of
  `space.windows` owes it no exclusion, and the pocket never
  becomes a Space or a flag on a member. The obligations run the
  other way:
  - **A new pass over EVERY tracked window — `state.windows.all`,
    as the stash park, the marks, the Desktop carry, the window
    switcher and `get_state` walk — asks `pocketPhase(of:)` and
    rules on the window in both phases**: it reaches the window
    where a Space reader does not, so forgetting it there acts on a
    parked window rather than hiding one.
  - **A new path that files a window into a Space consults the
    slot first** — on an arrival or re-adoption, as the create
    fold does through `readoptPocketWindow` (an unhide, a boot
    scan, a replay), and on a re-file, as the profile
    partitioning restore (`restorePartitioning`) skips
    `isPocketed` — or it files the pocketed window and draws
    it (`PocketCommandTests` ▸ `hideKeeps`,
    `outReadoptKeepsFlags`). A new per-window flag memory that a
    departure parks or an end files skips the pocket window, whose
    flags are the slot's; its reach pin is its own and is kept
    (`KeptIntentTests` ▸ `pocketKeepsTheSlot`,
    `PocketCommandTests` ▸ `closeLeavesNoMemory`).
  - **Ask whether a window is the pocket's through
    `StateCoordinator.pocketPhase(of:)`**, which answers the phase
    too, or `isPocketed`; a new consumer that draws, refuses
    or skips for it states which phase it means. **The screen a
    pocketed window waits on is `pocketHomeDisplay`**, the active
    Space's, which the stash park and the Desktop carry both read;
    a new reader of that screen takes it rather than deriving one.
  - **macOS focusing the pocketed window takes it out in
    `handleWindowFocused`, after every distrust arm** — the
    ignored-panel re-report, the z-order echo, the #958 and #1532
    returns — so a report one of them claims never takes it out; a
    new focus distrust sits ahead of `consumePocketedFocus`, and
    the move latch, stamped by `putInPocket` at the press and again
    at its hand-off, swallows the pocketing's own echo
    (`PocketCommandTests` ▸ `activationTakesOut`).
  - **A pocket press moves state focus at once where a window can
    take it, and raises at its brief pocket's
    `BriefPocketPlan.Timeline.handOff`, never before the flight
    ends (#2703)**, so for one play the key window is not the
    state's. A raise activates an app on the thread the plate's
    frames tick on, where KiwiDesk's own Settings window redraws
    whole. A put-in hands off once the play is over; a take-out
    as its window lands, so it rises under the plate's fade
    rather than showing behind the window it came out over — at
    the cost of an activation inside the last 0.2 s of that play,
    the plate's fade and the pocket's lift (#2845). A take-out's
    raise and its held write share `handOff` unordered, so a slow
    app may front its park corner until the write lands; a change
    that orders or separates them keeps the write first
    (`BriefPocketPlanTests`, `BriefPocketTests` ▸
    `putInRaiseWaits`, `takeOutRaiseWaits`,
    `takeOutRaisesAtLanding`). The one
    `handPocketFocus` pays the raise, through `focusWindow` handed
    as `leaving` the anchor the press read before its write, so its
    changed-focus arms decide as an immediate hand-off would; a new
    focus path that must pre-empt it changes the state focus,
    which its guard compares, or goes through that door
    (`BriefPocketTests` ▸ `stateFocusLeadsTheRaise`,
    `movedFocusDrops`, `movedSpaceDrops`).
  - **The slot crosses an in-place restart in
    `StateSnapshot.pocket`, written by that capture alone**, and a
    slow app's window adopted after the replay comes back to it
    unfiled (`PocketEdgeTests` ▸ `adoptWaitsForSlowWindow`); a
    verb naming the pocketed window's id files it nowhere
    (`explicitMoveRefused`), and a Desktop move refuses it in both
    phases, the carry bringing an out one back whatever a move does
    (#2888, `DesktopMoveNamedWindowTests`); a quit
    releases the pocket ahead of its capture
    (`releasePocketForQuit`), so no other snapshot carries one
    (`PocketSurfaceTests` ▸ `inPlaceCarries`,
    `plainSnapshotCarriesNone`). The slot follows a native-tab
    re-key through `rekeyPocket` (`PocketCommandTests` ▸
    `rekeyFollows`).
  - **The slot fills only through the mark (#2675).** A window
    becomes the pocket window through
    `StateCoordinator.markPocketWindow` alone, out and never
    pocketed — no frames, no `cameFrom` — and `pocketWindow`
    refuses any window that is not the out slot's; a new entry
    path (a pick, #2678's list) marks first, and gates the mark
    on no count of marked windows (#2978, `PocketListTests` ▸
    `everyShowTakesAnotherMark`). A reader of "the
    pocket holds something" states whether it means any slot or
    the windows `pocket` works, since a per-app key's slot (#2612)
    is the one but not the other. **Which slot an app's key owns is
    answered by the one `PocketSlot.keyedApp`**, whether its row
    exists by the one `KiwiCore.pocketAppRow(for:)`, which the GUI
    reads for the chord too, and the list `pocket` steps is
    `generalPocket`, never a filter beside it;
    a general-list verb on a keyed window refuses through
    `refuseKeyedPocketWindow`, and a removed row unties its window
    only at `reconcilePocketKeys`, run after each install of the
    bindings that is no profile apply, judged against every saved
    profile's resolution, and after a restart's restore (#2612,
    `PocketAppTests`, `PocketAppKeyTests`). "Focused last" among
    out windows is `focusRecencyRank`, never a pocket record of
    its own. Marking is the one
    placement at the float size, and a window already floating
    skips it (`PocketWindowTests` ▸ `floatKeepsItsFrame`,
    `fallbackKeepsAFloatsFrame`); a take-out restores the frame
    filed at the put-back and never re-places it, the centring
    being the fallback for a screen with no filed frame
    (`PocketWindowTests` ▸ `takeOutKeepsTheSize`,
    `fallbackPlacesBeforeThePark`). A put-back of a maximized
    window files the frame its Maximize returns to, read through
    the payment's own `returnFrame(_:of:)`, never the fill, and
    ends that Maximize through the verdict, adding no ender of its
    own (#3385, `PocketMaximizeTests` ▸ `putBackFilesTheReturn`,
    `PocketMaximizeTests` ▸ `filedReturnIsConfined`). The put-back
    files that Maximize's shape on the slot, read from the verdict
    of the Space the window is drawn on, never from
    `maximizedFloatReturn`, which can outlive the Maximize; the
    take-out spends it and maximizes only through
    `maximizeOnTakeOut`, which admits through the press's
    `maximizeAdmits` seeded with the frame the window comes out
    at, never the park, and lands plain beside any stored
    Maximize, so `Space.maximized` stays the one owner (#3408,
    `PocketTakeOutMaximizeTests` ▸ `takeOutRemaximizes`,
    `PocketTakeOutMaximizeTests` ▸ `staleRecordIsNoFlag`,
    `PocketTakeOutMaximizeTests` ▸ `renderSpaceMaximizeIsRead`).
    Emptying the slot is
    `releasePocketWindow`, for a quit and an unmark alike; the unmark's filing goes through
    `fileMembership`, and it then tiles through the Tile's own
    `setFloating` unless the reason `tileRefusal` names
    `refusesTile` (#2680, #2975, `PocketWindowTests` ▸ `unmarks`).

  The argument is `docs/design-decisions.md` ▸ *The pocket is one
  slot beside the Spaces, not a Space*.
- **The ignored-panel distrust mutates through its ONE state
  machine** (#21/#244/#951): `armIgnoredPanel` and
  `shouldConsumeIgnoredPanelReport` in
  `KiwiCore+IgnoredPanel.swift` are the only writers of
  `KiwiCore.ignoredPanel`, and `handleWindowFocused` the one
  consulting site — the #292 command guard is a read-only
  consumer. An inline `.insert` / `.removeAll` beside a focus
  call site is exactly the shape #951's disarm race grew from,
  and nothing scans for a new one, so each new focus-path
  author owes the routing deliberately. The #958
  accessibility-steal return is that machine's SIBLING, not a
  second writer: `KiwiCore+AccessibilityReturn.swift` owns its
  own debt the same one-machine way
  (`AccessibilityReturnTests`), and a new consumer of either
  latch routes through the owning file rather than reading the
  stored state beside a call site. The #1532 menu-bar reveal
  return is the third of the family and takes the same one-home
  shape: `KiwiCore+MenuBarRevealReturn.swift` owns the arm and
  its debt, decides at the report and again at the payment — the
  arm's docstring is the roster of what it reads at the report,
  `payMenuBarRevealIfDue`'s of what it reads at the payment, and
  a new stand-down joins the roster of the moment it reads at
  rather than a call site — OWES the return while the bar shows
  or KiwiDesk's quick menu is open — and at the OPEN for the one
  report the arm declined only for the menu being shut, since
  the quick menu's activation reports ahead of `menuWillOpen`
  and its press reaches no local monitor (#2224, measured
  2026-10-13 on macOS 27.0.1): `statusMenuDidOpen` looks back
  within `menuBarRevealOpenGrace` on `oweDeclinedReveal`'s
  roster, the open's — the candidate ended by a report for
  another window at the arm, by a commanded focus or a click on
  the revealed window since, and the owe cancelling the Space
  follow the honored report scheduled — never a second arm
  beside it — and never raises
  before the
  bar hides, since a return raised at once was taken back every
  ~1.3 s (#2224), then pays it once with the
  STAMPED raise, `raiseWindow`, so the report that follows is our
  own echo (#1281) and the scrolling placement distrust does not
  bounce it (#1414's class): never a bare `AXHelper.raise(`, and
  never the focus command, whose displacement note would arm
  that bounce against every later report. The
  live strip read stays behind `mouse.pointerInMenuBarStrip`,
  and both `makeTestCore` twins pin it false, since a live default
  reading the developer's pointer would return foreign reports
  in every focus suite. The #2002 delayed-close debt is the
  fourth member and takes that shape:
  `KiwiCore+DelayedCloseReturn.swift` is its one writer, noted
  at its one consulting site in `handleWindowFocused`, marked
  by the focus follow's landing and consumed by the
  close-return tail (`DelayedCloseSeamTests`). A
  further member takes the same one-home shape with its own
  consulting site there, and a new live host read on any arm
  takes a `MouseTracker` seam pinned in both twins
  (`MenuBarRevealReturnTests` the arm's verdicts,
  `MenuBarRevealPaymentTests` the payment's,
  `MenuBarRevealSeamTests` the stamped raise and the arm's place
  between #1161 and #958 and the quick menu's GUI wiring,
  `MouseButtonSeamGuardTests` the read's
  home and the pins).
  `IgnoredPanelGraceTests` pins the machine's transitions (the
  dismissal grace, the click-provenance escape, expiry, the
  re-arm reset); the trade the grace accepts is argued in
  `docs/design-decisions.md`.
- **The sticky render verdict is DERIVED, never handed in
  (#1225).** `StateCoordinator.stickyRenderSpace(of:)` and the
  three derivations over it — `effectiveTiledMembers`,
  `effectiveMembers`, `floatingFocusCandidates` — read
  `workspaces.activeSpace` themselves. They used to take it as an
  argument, and across 25 production call sites not one wanted a
  different Space: a caller passing something else was never
  configuring the predicate, it was lying to it. #1214 handed each
  display's own shown Space in and every screen's bar was told a
  global-sticky window rendered on it, twice over (the glyph strip, then the
  `+n` tint) before the argument came out. So a new consumer takes
  the verdict as it is, and a site that believes it needs a
  counterfactual frame — "this row as it would look if that Space
  were active" — states what reads the answer, because the one
  site that had that shape was computing a row no layout ever drew
  (`AppliedEffects.RemovedWindow.tiledSlot`, whose contract still
  scopes it to the `focusLost` path where the two coincide).
- **Sticky Desktop reach is a CARRY, never a membership (#1145).**
  `KiwiCore+StickyReach.swift` MOVES every enabled sticky window onto
  the current Desktop of the screen it RENDERS on — from the switch
  handler's one snapshot, and again from the settle as the net — because
  the bridge MOVE is the one membership write macOS applies cross-app
  ([os-private-apis.md](os-private-apis.md) owns why the ADD is not
  one). Keep the carry ledgerless: where the WindowServer shows the
  window IS the state, so a pass must stay idempotent for the settle to
  repeat, quit owes no undo, and a change that adds a membership record
  to reconcile is the #1205 shape and is refused. Three more
  obligations. A carry is scoped to the screen the window RENDERS on —
  #445's `stickyRenderSpace`, screen-sticky its home screen and
  global-sticky the active space's — so it lands where the retile draws the window and never crosses
  screens because some OTHER screen switched; the eager pass therefore
  runs AFTER the switch handler activates the arriving Space, and a
  screen on a fullscreen or system space is no carry target (#670). A
  verb that changes who is carried (the toggle, the pin, a profile or
  Settings apply) calls the refresh so its windows come to the user NOW;
  a site that merely marks the visible focused window sticky owes no
  refresh, since a carry onto the Desktop it is on moves nothing. And a
  carried window's vanish at the switch is the event loop's to distrust,
  not this machine's ([accessibility.md](accessibility.md), the carried
  arm) — what this machine owes that arm is the in-flight stamp,
  written by this file alone (`StickyReachDispatchSeamTests` ▸
  `ledgerHasOneWriterFile`): per dispatched move, and from
  `switchDesktop` for every window a switch WE dispatch will carry,
  before any notification (#1213, `StickyReachDispatchStampTests`;
  why the stamp must precede the notification is the carried arm's)
  — and, for a GESTURE switch nothing of ours dispatched, the
  `stickyReachAwaitsCarry` verdict the gate's third arm reads: the
  enabled set AND the compositor hosting the window on the Space
  the handler last filed for a display that now shows another, so
  the destroy that precedes the handler defers and the handler
  finds the window to carry (#1215, `ReachAwaitsCarrySeamTests`;
  the arm itself is accessibility.md's).
  `StickyReachCarryTests` drives the handler, the settle and the
  verdicts through the fake bridge; `StickyReachOverrideTests` the pin.
  **The carried set, `stickyReachCarried`, also holds the pocket
  window in both phases whatever `sticky.desktop_reach` says
  (#2446)**, the pocketed one carried to `pocketHomeDisplay`'s
  Desktop; every reader of the set — the carry, the in-flight
  stamp, and the readers that inherit it — takes the pocket window
  with it, so a new reader states whether it means that window
  too.
- A **native-fullscreen window keeps its `space.windows` slot
  but leaves both tiled-member derivations** (#670) — a layout,
  navigation or z-order consumer of the tiled members routes
  through `localTiledMembers` / `effectiveTiledMembers` rather
  than re-checking `isFullscreen` at its own call site; a walker
  whose domain is WIDER than the tiled members — one that parks
  floats, or reads `space.focused` — states its own check
  deliberately and says what it decides from it. macOS moved
  the window to its own Space, so a frame-set, navigation step
  or raise aimed at it fights the fullscreen app or yanks the
  user into its Space. Nothing scans for a fresh open-coded
  `!isFloating` partition, so each new site owes the routing
  deliberately — three shipped without it in this rule's own
  change set. **`resize` is such a walker, and it refuses a
  native-fullscreen focus ONCE, ahead of every path, cued**
  (#1298). Full screen is a fact about the WINDOW, never the
  layout — no layout places it, so no store a resize path
  writes is about it — so put the guard in `resize()` before
  the float branch, never per path: a per-path answer is how
  three paths WROTE for such a focus (bsp's no-slot sign
  fallback, stack's `inMaster` fallback, scrolling's
  focus-blind slot write) and moved the NEIGHBOURS while the
  float route refused silently. The refusal is
  `windowIsFullscreen`, never `layoutHasNoResize`, and it
  DRAWS — a pill reaches a native full-screen Space (owner,
  device, 2026-09-07). `resize()` is the keyboard, CLI and IPC
  entry to the `writeCapped*` writers; the MOUSE entry is
  closed by the drag pipeline's slot gate — `handleDragEnd`
  resizes only a window `calculatedFrames` placed, which a
  full-screen one is not — so a new input path to those
  writers, or a relaxation of that gate, owes the same
  refusal. `FullscreenResizeCommandTests` holds the two float
  arms; `FullscreenResizeTiledTests` holds the tiled ones — the
  four writing paths each with a control proving it WRITES when
  the focus is not full screen, monocle's `default:` arm (grid
  rides the same one) with a control proving it cues
  `layoutHasNoResize` there — and the drop gate, with a control
  proving the drop writes. A fullscreen flip
  is a membership change and retiles (`shouldRetile`), and the
  **fullscreen-space verdict comes from `NativeSpaces.isUser`**
  — never from the nil Mission Control number, which cannot be
  told apart from "SkyLight unavailable", where the
  single-space fallback must keep bars and settles running.
  A Desktop move refuses a full-screen window, named or focused, since
  its macOS Space is its own (#2888,
  `DesktopMoveNamedWindowTests` ▸ `fullScreenRefuses`).
  A door that files a window into another Space owes the same
  refusal (#3119): a verb or a drop asks `spaceMoveRefusal` ahead
  of its target, a gate that greys asks the pure
  `spaceMoveBlock`, and a door filing past `moveWindow` — the
  Space Bar spring — asks it beside its sticky arm
  (`MoveToSpaceFullScreenTests` ▸ `namedRefuses`,
  `MoveToSpaceFullScreenTests` ▸ `barRowGreyed`,
  `SpaceMoveDoorSeamTests` ▸ `springAsks`).
  A verb filing a window into the Space a SCREEN shows owes the
  refusal of a screen on a full-screen or system Space, asked
  through `screenShowsUserSpace(on:)`, never a
  `NativeSpaces.currentSpaceIsUser` read of its own (#3117,
  `ShownUserSpaceSeamTests` ▸ `liveReadIsPinned`,
  `FullscreenStandDownTests` ▸ `screenMoveRefusesFullScreen`), and
  files through the one `moveToScreen(_:window:follow:at:)`, never
  its checks one by one, as a row swap's move-over does (#3756;
  review's, since nothing counts its callers).
  `FullscreenLayoutExemptionTests` pins the membership half and
  `FullscreenStandDownTests` the verdict and the gated surfaces;
  the argument lives in `docs/design-decisions.md`. **The
  `windowIsFullscreen` refusal closes the class, not one
  cause**: a focus
  `activeSpace.focused` names that `effectiveTiledMembers`
  drops is floating (its own branch) or full screen (refused),
  and never an elsewhere-rendering sticky — `stickyRenderSpace`
  reads the active Space for `.global` and the home display's
  shown Space for `.display`, which `activeSpace(on:)` answers
  with the active Space whenever it lives there, so an ACTIVE
  home keeps its own sticky (#1301,
  `ActiveHomeStickyMembershipTests` ▸
  `activeHomeKeepsItsSticky`, with the hidden-home drop as its
  control). A new way for the active Space to drop a member it
  can hold as `focused` owes one ruling in `resize()` ahead of
  every path — a refusal like full screen's or a branch like
  floating's — never a per-writer answer, so the writers'
  `tiled.contains` stays a construction net rather than a served
  case.

## Focus, recency and z-order

- A switch that **can land on a Space it un-stashes** raises
  that Space's float layer once, after its own retile, through
  `raiseLandingFloats(thenFocus:)` — or through
  `raiseFloatsAndSticky` where an empty float layer still owes
  its direct hand-off (#412, #1727). A stash
  restore repositions but cannot re-order, so a landing without
  the raise leaves its floats buried under the tiled plane until
  the next genuine focus. A Space shown beside the active one, in
  another area or on another screen, is lifted in the same
  sequence as a pass of its own, judged against its own tiles
  alone, never a union floor, which lets one screen's stacking plan
  raises on another. The one `floatRaisePasses` builds them: give
  each float at most one pass, the Space `renderSpace(of:)` names —
  a sticky float's included, never geometry — save the focused
  float, which rides the active Space's; order the shown Spaces
  by id, then the active one, whose floats a spent shared budget
  therefore costs first; and give no pass to a shown Space with no
  floor or on a screen not showing a user Desktop (#1345). A shown
  Space's pass spares the key window, so a focus that takes the key
  off such a Space's tile — a hand-back, or a float's own focus —
  owes another raise behind it (`keyLeavingOwesFloatRaise`,
  `ShownAreaRaiseSequenceTests` ▸
  `leavingTheOnlyTileRaisesAfterwards`, `floatClickPaysTheAreaLeft`),
  scheduled only where that focus landed: a refused one leaves the
  key and would owe itself for good (`refusedHandBackEnds`).
  `focusWindow` and the focus report alone decide that debt, so a
  door adds no raise of its own (`hoverPaysTheAreaLeft`); one that
  moved `lastFocused` ahead of its focus command hands `focusWindow`
  the window it left as `leaving` (`moveIntoAShownAreaLifts`), read
  before the first write that moves it, an arrival fold's focus
  grant included (#3850, `ShownAreaRaiseSequenceTests` ▸
  `gatherOneWindowLifts`, `lateMoveHereLifts`); where a drag's
  crossing writes a turn ahead of the drop, the gesture carries the
  key to every layout drop's focus command
  (`keyLeftByCrossing`, `ShownAreaRaiseSequenceTests` ▸
  `crossedDropElsewhereLifts`, `crossedDropOnATravelerLifts`);
  a move that empties the active Space yields to the desktop and
  lifts nothing, so that float waits for the next focus. Where
  the focus moved ahead of the raise, the shown passes name it as
  their `front` and wait for it (`followWaitsForTheKey`). A raised
  float's report is an echo, so its Space keeps the focus it
  remembers (`echoKeepsTheOtherSpacesFocus`), and a switch onto a
  Space with nothing to focus decides its hand-off ahead of the
  raises and pays it behind them, through `EmptySwitchHandOff`
  (`emptySpaceYieldsAfterTheRaise`). A Desktop switch re-lists every
  area, and a re-asserted focus raises nothing, so the settle, and a
  return focus paid after it, lift them through the one
  `raiseFloatsAtSettle` — only where the settle re-asserted the focus
  or the active Space has no focus anchor, since the hand-back would
  undo a stand-down (`settleStandsDown`, `settleOnAnEmptySpaceLifts`);
  under a sticky visitor the other areas' floats wait for the next
  focus (`settleUnderAVisitorRaisesNothing`). An
  empty switch's hand-off never activates an app whose windows are on
  another Desktop (#1345, `crossingHandBackIsDropped`).
  Readers that mean the focused Space alone — the per-focus gate's
  `floatLayerTargets` clause, KiwiVision's request — keep
  `floatLayerTargets` (#3826, `ShownAreaFloatRaiseTests`,
  `ZOrderDrainPassTests`). The raise is paid on every landing of
  such a path, an already-shown Space included, where it is
  harmless; a path that can ONLY land on a shown Space (the #446
  display follow, `handFollowFocus`) un-stashes nothing and
  states that it owes none, save the per-focus raise `focusWindow`
  owes, also where only the key leaves another area's tile (#3826,
  `hoverPaysTheAreaLeft`); a Desktop follow whose window held no
  focus, or whose Space is not shown, takes `followSwitch`
  (#2888, `DesktopMoveNamedFocusTests` ▸
  `focusedFollowToUnshownSpace`); a profile restore's follow
  takes `followSwitch` too (#3191, profiles.md). The
  focus the raise hands back, and the one
  `raiseFloatsAbove` re-reads, is the focus ANCHOR, never the
  Space's slot, or a sticky traveler loses it
  (`FollowSwitchFloatRaiseTests`; the focus-follow's deferred
  call, which no unit test reaches, is
  `ZOrderSequenceWiringTests`' needle).
- **An app's recency is stamped only by `noteAppActivation`, on
  the shared `focusTick`, and ended only by the app's exit through
  `forgetRecency` (#3135).** KiwiHub's app strip reads it through
  `appRecencyRank` and `jumpApps` alone; never add a second
  app-recency store, and never let the strip's order and
  `focus_app_window`'s cycle share one (`docs/design-decisions.md`
  ▸ KiwiHub's app strip; `JumpAppStripTests`).
- **KiwiHub's "your window" is one reading per snapshot (#3168):**
  the window the list leaves out and the greyed current window it
  names are both `jumpFocusedWindow()`, drawn only where it is also
  `jumpSwapPartner`'s answer so the row and ⌥↩ never name two
  windows, and its app's tile is
  placed first in `jumpSnapshot`, never left to recency; a second
  reader of "the window you are in" in the list takes that value
  (`JumpYoursTests`).
- **A focused float schedules no float-tier raise of its own, save
  where it takes the key off another area's tile (#3826,
  `ShownAreaRaiseSequenceTests` ▸ `floatClickPaysTheAreaLeft`), so a
  raise owed ahead of it and any mode's restore ending under it pay
  through `raiseFloatsForFocusedFloat` (#2985,
  `FocusedFloatRaiseTests`)**, and a Space with no tile owes none,
  save where another shown Space's floats ride the same raise
  (#3826, `ShownAreaRaiseSequenceTests` ▸ `floatWithNoPlanePays`).
- **A commanded focus onto another window owes the float-tier
  raise at the command (#2284)** — its report comes back as our
  own echo, which the focus handler's `!selfEcho` arm skips, so a
  Space Bar or App Bar click and a keyboard focus move lifted
  nothing. `focusWindow` schedules it for a focus that changed,
  never for a re-assert of the same window, which is the raise's
  own hand-back, save one that takes the key off another area's tile
  (#3826, `keyLeavingOwesFloatRaise`); scrolling's deferred raise
  schedules it after the tile's. The per-focus raise carries the shown Spaces' passes as
  the landing raise does, a tile's focus gated on the state read
  `shownSpacesHoldFloat`, never a WindowServer read before the
  coalescing (#3826). A door that raises the layer itself supersedes it:
  `raiseFloatsAndSticky` cancels a scheduled or owed raise. The
  raise is OWED, never issued, while the tiled plane still moves
  — a pan, an owed #804 pass, a restore armed or draining — asked
  through the one `tiledPlaneMoving`, and a site where the tiled
  plane comes to rest pays it through the one
  `tiledPlaneCameToRest(restore:focusRaise:)`, never a payer
  beside it — `scheduleZOrderRestore`'s and `focusWindow`'s
  immediate runs being the two ruled non-rest callers (#2343,
  `FloatRaiseLandingWiringTests` ▸ `debtIsPaidAtRest`); the float
  raise's own drain is no tiled restore, so a newer focus still
  supersedes it at once (`CommandedFocusFloatRaiseTests`).
  **The raise lifts only floats the WindowServer draws (#2840).**
  A float drawn with a side of 1 pt or less is left out through
  the one `floatIsDrawn` verdict, which the raise reads through
  `floatRaisePass` and the per-focus gate directly;
  `floatLayerTargets` never asks it, so the target set stays a
  pure state filter. The verdict is read live through the
  watch's `readWindowBounds` seam, never a fact cached at
  adoption, so a float that grows is lifted on its next focus; a
  read with no answer keeps the window
  (`FloatRaiseVisibilityTests`, `FloatRaiseVisibilitySeamTests`).
  **The empty-switch desktop yield stands down for the drawn floats
  on the active Space alone**, read through `drawnFloatTargets` and
  `rendersFloat`: an undrawn float takes no raise and is no focus
  recipient (#2850, `EmptySwitchYieldVisibilityTests`), nor is one
  drawn in another area (#3826, `ShownAreaRaiseSequenceTests` ▸
  `stickyElsewhereStillYields`).
  **Hand the key to the desktop through the one `yieldToDesktop()`,
  never `desktopYield.focus` itself (#3861).** That door stamps the
  hand-over, and the focus Finder reports behind it for a window off
  the active Space is KiwiDesk's own doing: `consumeDesktopYieldEcho`
  drops it ahead of the focus follow and the honored focus, and a
  click on that window, or a later focus KiwiDesk gave it, is
  honored. A hand-over that ended ahead of its front switch leaves
  no stamp, and a fallback that stood down adds none
  (`DesktopYieldEchoTests`, `DesktopKeyHandOverTests` ▸ `pickAheadWins`,
  `refusedFallbackSendsNothing`, `movedOnInTheGap`; the one door is
  `DesktopYieldSeamTests` ▸ `seamHasOneCaller`).
  **End that echo at the first proof the next report is the user's,
  never by the report itself**: macOS reports an app once as it comes
  forward, so a pick dropped here is lost for good. There are two
  proofs beside the age: the desktop read back as the key
  (`desktopTookKey()`, which also outdates a report still being read,
  through `reportOutdated` alone: a debt asks `focusCommanded`, which a
  landing must not answer, `DesktopYieldEchoTests` ▸ `landingIsNoCommand`)
  and another app coming forward, unless a raise of ours from before
  the hand-over brought it (`raisedAhead`, which the hand-over asks
  too). The Finder fallback gives no
  first proof, and never re-read Finder's focus to make up for it:
  the window it names is the one our own activation keyed, so
  following it is the defect again (`DesktopYieldEchoTests` ▸
  `pickAfterTheLandingIsHonored`, `returnIsHonored`,
  `ownLandingKeepsTheEcho`, `laterRaiseEndsTheEcho`).
  **A removal that leaves the active Space nothing to focus arms
  `noteEmptiedSpace(closing:)`, behind the close-return's one
  stand-down, and hands nothing over by itself (#3932).** So a hide
  arms nothing (`EmptiedSpaceTests` ▸ `hideArmsNothing`), and an
  app's quit arms at the close of its last window
  (`EmptiedSpaceTests` ▸ `quitOwesTheSame`).
  The app macOS brings forward behind it is no switch of the user's:
  `consumeEmptiedSpaceReport` drops a report for a window whose Space
  is not shown, every one until the record ends, and yields to the
  desktop once. A window shown on another screen or area keeps the
  key (owner, 2026-12-16), and one made since the removal is an app
  opening it. The record ends at `emptiedSpaceWindow`, an honored
  report, a counted key write, a Desktop switch, or a click or
  stamped key since the removal (`EmptiedSpaceTests`). It keeps the
  key stamp gate open (`EmptiedSpaceTests` ▸ `gateStaysOpen`,
  `EmptiedSpaceTests` ▸ `earlyReportOpensTheGate`), or a ⌘Tab inside
  it is dropped for good. On a ⌘Q the report comes first, so the
  removal takes an honored one back, only for the closing app's own
  window or once that app has exited: an app that closes a panel as
  the user leaves it runs on. A report that stands arms no record,
  since its app may report it again, and it stands with no newer key
  too while its follow is pending (`EmptiedSpaceTests` ▸
  `earlyReportIsTakenBack`, `leftAppTakesNothingBack`,
  `pressSinceStands`, `leftTwoWindowAppArmsNothing`).
- **A raise sequence's closing re-assert asks
  `raiseHandsBack(to:)` first, after its own staleness guards
  (#3847)**, so a focus the user took during the raises wins; a new
  caller of `performZOrderSequence` joins
  `RaiseHandBackSeamTests` ▸ `sequenceHasTwoCallers` and
  `closersAsk`. `payEmptySwitch` hands back no anchor and keeps its
  own stand-down. `raiseVerdict(for:)` is the one judge of whose
  front it is; a new way for KiwiDesk to take the front joins it
  there (`RaiseHandBackTests`). Record `newerKey` only at the honored
  tail of `handleWindowFocused`, never for a self-echo, clicked or
  not, nor for a latched move, nor a sibling of the window just raised
  (`ShownAreaRaiseSequenceTests` ▸
  `selfEchoIsNoNewerKey`, `clickedEchoIsNoNewerKey`,
  `latchedReportIsNoNewerKey`), the sibling unless a click reached it
  (`ShownAreaRaiseSequenceTests` ▸ `siblingReReportIsNoNewerKey`).
  It is stale once `WorkspaceManager.keyWrites` moved: a key write
  counts unless it folds or undoes a macOS report, or re-homes the key
  unchanged, and a new uncounted writer of `lastFocused` joins
  `RaiseHandBackSeamTests` ▸
  `uncountedKeyWriters` and says which. The user leaving for an app
  that writes nothing ends it at its follow with no raise running, or
  at the closing stand-down; never a clock, since an animation
  can hold the raises longer (`ShownAreaRaiseSequenceTests` ▸
  `leftKeyEnds`, `newerKeyOutlastsAnAnimation`). Never derive it from the
  `.focusFollow` slot, which a sticky or latched window never fills.
  A new door that gives the anchor the focus records the moment
  through `noteCommandedFocus` or `noteNewerKey`'s report fallback,
  never a write to `anchorFocus` beside them, and a closing re-assert
  passes `reasserting`, which keeps a fresh moment (#3859,
  `RaiseHandBackTests` ▸ `reassertKeepsTheMoment`); any other focus
  command restarts it, being a focus of its own, and a distrust's
  re-assert takes `reassertOverReport`, which commands none. The moment holds
  the key stamp gate open as a live placement does
  (`KeyStampGateTests` ▸ `focusMomentHolds`, `RaiseHandBackTests` ▸
  `reportOpensTheGate`). The sequence's start splits the time: an app
  newly in front after it counts by the baseline compare, and one
  already in front as it began is the user's switch only where a
  press after the moment brought it, read once at the start through
  `pressedForward` from the one `PressedActivation` pick, never a
  front-app reading and never at the close, which a long sequence
  reaches past the moment (`RaiseHandBackTests` ▸
  `earlySwitchStands`, `keyPressStands`, `pressBeforeFocusIsNoSwitch`,
  `lateReportKeepsTheMoment`, `repeatedCommandRestarts`,
  `longSequenceKeepsThePress`, `unpressedSwitchIsNoSwitch`).
  A settle that re-raises the anchor asks it too
  (`RaiseHandBackTests` ▸ `switchSettleStandsDown`), and stands
  down for a press since it was scheduled, the moment captured
  outside its closure (`SpaceSwitchSettlePressTests` ▸
  `schedulersCaptureTheMoment`, #3913). A placement
  bounce, a sibling distrust or an `open_in_background` hand-back puts
  the focus back on `restoreTarget`, never on the anchor it read, so a
  newer key wins, and an empty switch's payment and the desktop
  hand-over stand down through `desktopYieldStands` once one is
  recorded (#3857, `ShownAreaRaiseSequenceTests` ▸
  `bounceKeepsTheReport`, `siblingKeepsTheReport`,
  `backgroundReportKeepsTheReport`, `backgroundActivationKeepsTheReport`,
  `emptySwitchKeepsTheReport`, `liveHandOverStopsAtTheReport`;
  `DesktopYieldSeamTests` ▸ `handOverAsksTheReport`). A distrust
  puts the focus back through the one `reassertOverReport`
  (`RaiseHandBackSeamTests` ▸ `reassertHasOneDoor`); a hand-back
  that is no distrust takes `restoreTarget`, which is review's. The
  #958 and #1532 returns end at any later report, so a newer key
  can be undone through them only where it was recorded before
  their arm: an arm that names the window to return reads
  `restoreTarget` at the arm, never at the payment. Bring an app
  forward without a window raise through `activateApp`, reopen one
  through `reopenApp`, or record it
  with `noteOwnActivation`, or its late landing reads as the user's
  ⌘Tab (`RaiseHandBackSeamTests` ▸ `activationHasOneDoor`). A dropped
  echo in the active Space restores the trackers through
  `revertFocusEcho`, one of any Space through `undoReport`, never
  `workspaces.focus`, which takes the key from another shown Space's
  window (`ShownAreaRaiseSequenceTests` ▸ `consumedReportKeepsTheKey`,
  `revertLeavesANewerKey`, `selfEchoDropLeavesANewerKey`).
- A mutation that can change **which windows overlap** — a
  reorder, a swap, a focus move that crosses more than one slot
  or, in Scrolling, moves the row and shows another window (#2985,
  below) —
  **arms the matching z-order restore after its own retile**
  (`scheduleScrollingZOrderRestoreIfOverflowing`,
  `scheduleTrackZOrderRestoreIfOverflowing`, or
  `scheduleZOrderRestore`), or `requestZOrderRestoreAfterDispatch`
  when the retile belongs to the command dispatcher rather than
  the call site. Arming *before* the retile lets the settle
  callback consume the restore off the pre-mutation frames
  (#153). A Desktop switch's re-sync folds `handle`'s event
  retiles into one pass (`foldingSwitchResync`), so work in the
  handler's tail that must follow its retile — an arm, the
  close-return raise — goes through `afterSwitchResync`, never
  beside it (`SwitchResyncFoldTests`, `SwitchResyncSeamTests`).
  Nothing scans for a mutation that forgot to arm, so
  each new one owes its own arm deliberately — three have now
  shipped without one (#150, #153, #674).
  Arm **narrowly**: a restore drains a verified raise sequence on
  the blocking ordered queue — holding the mouse warp for as long
  as that takes — re-asserts the focus at the end of it, and
  leaves the tiled plane above the float layer until a float raise
  owed behind it is paid (#418, #2284), so "harmless, it re-raises
  the same order" is not an argument for arming on a mutation
  that scrambled nothing.
  And the close-return stand-down governs the ARM, not only the
  direct raise (#936): a removal whose return raise stood down
  arms no track restore either, because the drain ends in a focus
  re-raise of the very anchor the stand-down refused, one settle
  later; the next genuine mutation's arm heals the pile. **Which
  removals those are is
  `EventLoop.closeReturnRaiseStandsDown`
  and not a list here** — this row carried one, a third arm landed under it
  (#1007), and a rule file that reads as instructions was
  carrying a false census until review caught it. A new arm goes
  in that predicate rather than beside it, so the raise and the
  arm can never disagree about which removals are exempt.
  Command-driven arms are exempt by ruling — an explicit user
  command is not an event-driven return raise; the product
  ruling (and which arms that covers) is
  `docs/design-decisions.md`'s. `CloseReturnStandDownWiringTests`
  pins both consulting sites.
  **The raise keys on the focus the removal LOST, and only on
  that (#1930).** The activation reconciles the app the user
  left off the main actor, after the new app's focus report
  whenever that app's list read is slower, so a close it never
  reported lands with the focus already moved and raises
  nothing; where the report was dropped instead, it lands as it
  did before, removal and raise alike. A change keying the raise
  on anything but `focusLost` owes that order a test.
  **One re-filing reaches `focusLost`, and through the tail
  alone (#2002):** a close the #1157 census refusal delayed —
  read through `EventLoop.delayedCloseOpened(_:)`, the cause and
  opening instant the machine records when the episode OPENS,
  never the raw episode map nor the arms' state now — confirmed
  after macOS keyed the same app's window on ANOTHER Space and
  our own follow switched there, is re-filed by
  `healDelayedClose` as the focus loss it was when the episode
  opened, with the Space the return is owed in. The heal changes
  FACTS only: the one Space switch is the close-return tail's,
  on the branch where its raise runs and after its stand-down
  verdict, through the one follow-shaped `followSwitch`, so the
  Space's float layer lifts (#412) and the raise takes no retile
  of its own (#11). Nothing else switches for the debt. It
  stands down for a press since the episode opened, a commanded
  focus since the successor's report, any third honored report
  (our own raise's echo is none), a switch that was not that
  follow, an owed Space with no raisable fallback, and past
  `delayedCloseBound`; the debt dies with its episode —
  re-listed or re-keyed — and an undelayed close or a same-Space
  successor never reaches it (`DelayedCloseReturnTests`,
  `DelayedCloseLetOutTests`, whose undistrusted case is the
  #1930 order's test).
  An arm in `focusWindow` guards against its own re-arm (the
  restore's closing re-assert calls back in) **semantically** —
  refuse because the focus is unchanged (`previousFocused !=
  id`, the jump test), never by gating on
  `zOrderRestoresInFlight`: that counter is warp-scoped, a
  drain holds it for its whole verified span, and a counter
  gate then drops GENUINE restores for exactly the window a
  double-target correction clicks into — the monocle arm
  shipped that way twice (#689). `ZOrderMonocleArmTests` and
  `ZOrderFocusJumpTests` pin one arm each.
- **A scrolling restore raises only what shows, above what does
  not (#2985)**, through the one `KiwiCore.scrollingRestorePlan`,
  judged on the slots: a whole row's sequence outran the drain's
  budget and left the shown windows, raised last, unverified. A
  window off the area or inside one window stacked over it is
  buried, its order cannot show, and it is the plan's floor, the
  previous focus too when it is buried; a new reason to raise a
  window joins the plan rather than a filter beside it. An empty plan lifts the
  anchor over the floor, as Monocle's restore does, so the reliable
  raise and the closing re-assert still run.
  **The buried order is no longer kept, so a door that moves the
  focus and the row owes a restore where it would not have before,
  through `scrollFocusMoveOwesRestore`** — the row moved, by
  `Space.scrollRest`'s offset read ahead of the pass, and
  `scrollingRowShowsOthers` answers, whose area share is its own and
  not the App Bar's strip test. The door hands that ask the
  `leftWindowOwesRaise` answer, read before it drops or replaces
  `pendingFocusRaise`: a step inside the last step's pan replaces
  that window's deferred raise, so it never came to the front, and
  only a raise that also lifts the floats pays it
  (`ZOrderScrollingUnraisedLeaveTests`) — or, on a focused close,
  through
  `scrollingRowShowsOthers` alone, with the float raise the close
  owes. **A door that keeps the focus arms nothing**: a restore ends
  in a focus re-assert, and under a tiled focus owes no float raise
  (#936, #418), so it states its residue in
  `docs/accepted-limitations.md`. **A new window arriving with the
  focus arms through `arrivalScrollArm`** (#3024): its fold moved the
  focus, so the report asks of no move, and the fold's new-window
  grant records the focus it took in `AppliedEffects.focusBefore`,
  which the arm hands `scrollFocusMoveOwesRestore`, owing the float
  raise a focused close owes (`ZOrderScrollingArrivalArmTests`). A
  fold arm that grants an arrival the focus records `focusBefore`
  only where its arrival owes this arm, and one that owes none, as
  the #1207 return does, states its residue in
  `docs/accepted-limitations.md`.
  **The deferred focus raise pays ahead of the restore in
  `tiledPlaneCameToRest`, and the drain waits on it through
  `ZOrderDrain.front`**, since a quiet raise cannot beat the old
  key window (`ZOrderScrollingRestoreTests`,
  `ZOrderScrollingRestoreWiringTests`,
  `FloatRaiseLandingWiringTests` ▸ `debtIsPaidAtRest`).
- **An echo ledger is age-bounded and NEVER consumed by its
  echo** — `zOrderRaiseEchoes` (#689) and `selfRaiseStamps`
  (#887) alike. A lazy app reports a raised window's focus
  twice, ~150 ms apart, and the duplicate lands after the
  user's next step; a stamp the first echo consumed left it
  honored as deliberate focus — ring, pan and pointer snapping
  back (#887 device trace, 2026-08-31, on the very ledger the
  #689 fix left consuming). With nothing consumed, a reader
  telling "our raise" from "theirs" asks the ORDER of the
  stamps, never their presence: the #465 sibling distrust fires
  for a sibling raised AFTER the reported window
  (`siblingRaiseOutranks`), and a self-raise vetoes the z-order
  revert only when NEWER than the z-order stamp
  (`selfRaiseVetoesRevert`) — a presence test threads the
  restore's own echo past both nets. A presence read needs
  its own ruling here; the one so far is an own window the GUI
  fronted, which escapes the revert (`ownFronts`), since the
  front is an intent and the close-return restack stamps the
  window AFTER it — minted through `forceFront`'s hook into
  `noteOwnFront(number:)` alone and retired once focus is
  honored on a tracked window of another app (#1861, `OwnFrontEchoTests`,
  `OwnFrontWiringTests` ▸ `doorHasOneCaller`). A ledger is cleared where
  its id dies (`forgetGoneWindow`) and rekeyed on a tab switch,
  and a CONSUMER of the self ledger reads a stamp's liveness
  through `selfRaiseStamp(_:now:)` rather than comparing the stamp
  itself; every raise MINTS its stamp through the one
  `stampSelfRaise(_:now:)` — `PlacementBounceSeamTests` ▸ the
  write-site census holds the minter, the gone clear and the
  rekey as the only writers — while the click readers
  (`recentClickReached`, `recentClickInside`, `recentLeftPress`)
  borrow the constant as a click window, which is not a stamp
  read;
  nothing scans for a new reading, so a new reader owes the
  routing deliberately. `SelfRaiseDuplicateEchoTests`,
  `RaiseEchoClickTests` and `ActivationReReportTests` hold the
  three arms. One ledger of this shape answers by GEOMETRY
  instead of order, there being no second stamp to rank against:
  `TilingEngine.placements` (#1161), stamped at `applyFrame` and
  `setFrame` — the two leaves the retile, the stash and the
  App-level placers share, so a NEW placement path routes through
  one of them rather than writing a frame beside them (the quit
  teardown's direct `WindowControl.setFrame` is one ruled exception:
  the app is exiting, no focus report follows; a Desktop move's
  `FrameApplier.writeAway` is the other: the window is on no Desktop
  anyone sees, so nothing reports it, and its arrival's retile places
  it through those leaves, #3048) — with
  the window a focus command moved focus OFF noted in the same
  ledger by the one `focusWindow` path (`noteDisplaced`, kept
  across the pan's later placement), and read by
  `KiwiCore.placementBounce`, which `handleWindowFocused`
  consults ABOVE the focus-follow and BELOW the z-order revert.
  It fires for a clickless report, after focus moved on: in the
  ACTIVE scrolling Space on the live entry ALONE — a pan that
  moved the window, on screen or off, or a focus command that
  stepped off it — because every narrower discriminator honored
  a bounce on the device (the argument is the design-decisions
  entry; a narrower arm owes a device sitting that shows the
  case it exempts is not one the app answers) — and anywhere else
  only where the placement lay past the edge AND the window
  refused it by origin, a clickless focus being how a user
  reaches a parked window. It re-asserts the intended window with
  a direct raise, since no sequence's closing re-assert will, and
  RENEWS the placement through the ledger's one `renew` door —
  never a stamp — whose chain ends at a ceiling measured from the
  placement itself, so a user's own retries cannot extend their
  lockout past twice the window (`PlacementLedgerTests`). The
  ledger's liveness also decides when a stamp-only keyboard tap
  runs (#3914): every write that makes an entry live goes through
  `stamp` or `noteDisplaced`, whose `onStamp` hook opens the gate
  and never reads or writes the ledger, since it runs inside the
  ledger's mutation, and the gate closes on the ledger's own
  `liveFor()`, the raise hand-back's focus moment
  (`anchorFocusLiveFor`, #3859; `KeyStampGateTests`) and the emptied
  Space's record or early report (`emptiedSpaceGateFor`, #3932,
  `EmptiedSpaceTests` ▸ `gateStaysOpen`). These
  discriminators are FORGEABLE, unlike #465's ordering, and the
  trade is priced in `docs/accepted-limitations.md`. Its forget
  and rekey pair with the other ledgers' by hand, which review
  checks; `PlacementBounceTests` holds the two arms, the on-screen
  placement bounced, the renewal, the click escape and the bound,
  `PlacementDisplacementTests` the displacement and its wiring,
  `PlacementBounceSeamTests` the two leaves, the renew door, the
  one displacement recorder, the consult, the write-site census
  and the raise. A report from the app a left press brought
  forward — a Dock click reaches no window — is the user's, never
  a bounce (#3905): `PressedActivation` binds a press to the
  FIRST activation within `LaunchFollowIntent.pressGrace`, and a
  press a bar absorbed binds nothing (`PressedActivationBounceTests`,
  `PressedActivationBarTests`); the activation's pid names the app
  through `EventLoop.names(_:appOf:)`, never a bare compare. A key
  press binds the same way within `keyGrace`, read through its
  `lastKeyPress` seam over the keyboard tap's `KeyPressStamp`, and
  is honored only where it came after the window's placement
  (`placedAge`), so the key that panned the row never excuses a
  self-focus (#3914, `KeyPressActivationBounceTests`); a fired
  binding is its second writer, input-and-animation.md's (#3919,
  `BindingPressBounceTests`). Feed
  it from `stampLeftClick`, `noteAppActivation` and that seam
  alone: a new
  press or activation door feeds that record rather than a second
  one, which is review's, since nothing counts its writers. The
  raise hand-back's `pressedForward` reads the same pick (#3859), and
  the switch and move settles read it through `pressedForward(after:)`
  (#3913), so a change to how it binds or spends a press, or to
  `pick`'s life, decides every reader of `pick`, and a new reader
  compares a press with its moment through `pressedForward(after:)`
  rather than a comparison of its own. That answers WHICH app a press
  brought forward; only where no activation may follow the press, or
  the pick may be spent, ask `userPressed` whether there was one at
  all (#3932, `EmptiedSpaceTests` ▸ `longHeldPressIsHonored`). A
  report the focus command already INTENDED is never bounced —
  `intended != id` is the consult's first clause
  — and `focusOwnWindow(number:)`, beside the arm, is the door a
  GUI raise of an own window takes so its report arrives that way
  (#1281, `PlacementIntentTests`) — a raise CORE starts (hover
  focus, #1869) commands the focus itself and asks the GUI only
  for the front, once that focus moved, which is gui.md's ▸ "A raise
  Core starts" (`HoverFocusOwnWindowTests`): the command for a tracked
  window; a CLOSED one — re-shown under the number it kept —
  arrives as a return from a close, which the fold grants the
  focus a new window gets, so the report is intended before it
  lands (#1414, the returning-window bullet; #1380's own-window
  debt retired with that rule). A further ledger joins this
  bullet rather than earning its own consume.
- **A raise of a window the compositor is not drawing IS a Desktop
  switch, and no implicit raise performs one (#1345).** macOS
  switches Desktops to show whatever is raised, and the window
  such a raise names is the one the user just LEFT: it is still
  in state because its app's destroy notification runs seconds
  behind the swipe (Electron, measured 2026-09-08 — the argument
  is the design-decisions entry). So the verdict is TWO compositor
  reads, and either refuses (#1410): the draw list's on-screen
  flag (`kCGWindowIsOnscreen`, whose per-window stand-in owes the
  public read's nil — os-private-apis.md, #2634), which composites
  every neighbouring Desktop's windows for the second a gesture runs
  (measured 2026-09-13), AND the Space the compositor hosts the
  window on — ANY of them, since an all-Desktops window is hosted
  everywhere — against the displays' current Spaces, which lag
  the draw list the other way through a switch and let a
  re-assert through on device (2026-09-08); a read that cannot
  answer abstains, so a host without SkyLight keeps the flag's
  verdict — never state, never the away ledger, which that window
  has not reached yet. `KiwiCore.raiseCrossesDesktops` reads them
  through the two seams `windowIsOnScreen` and
  `windowIsOnShownDesktop`, each raw read living in its seam's
  default alone and `makeTestCore` pinning both to nil in both
  twins (`DesktopRaiseGateSeamTests`, `DesktopRaiseGateHostTests`
  holds the two-read verdict over the measured two-display
  topology); `focusWindow` refuses
  the VERB whole on it, ahead of the state write, the warp and
  the pan — a state-only move would split state from key focus
  (#952) — `raiseWindow` re-asks for the deferred raise, and the
  distrust re-asserts (#1161, #465, #958, #1532) stand down
  through the one `reassertCrossesDesktops` and HONOR the report
  instead. Unknown to the server passes: a close in flight raises
  nothing, and a host without the read keeps every raise. A verb
  that means to switch takes `switchDesktop`, never a raise — save
  Jump's full-screen arm below, which no `switchDesktop` reaches.
  `DesktopRaiseGateTests` holds the gate and both consumers,
  `DesktopRaiseGateArmTests` the three arms each beside a shown
  control, and `DesktopRaiseGateSeamTests` the census of files
  that may spell an activating raise (`AXHelper.raise(`, and
  `AXHelper.activateThenRaise(` in its one ruled file) — a new raise
  site joins it and asks the gate in the same file. Further arms follow from
  the same reading that a swipe is not a close — append one here
  rather than opening a bullet of its own: a window that LEFT
  WITH ITS DESKTOP — `vanished`, and not a move verb's own
  departure, which the verb records per window and the gone
  handler claims (`departedWithDesktop`, never the #482 follow
  latch, whose second expires before a slow app's destroy) —
  stands the close-return raise down as one arm of the ONE
  predicate (the #936 clause above says why that predicate, and
  not this file, is the census of its arms), since macOS picks
  the focus on the Desktop it shows
  (`DesktopDepartureStandDownTests`); and a report for a FRESH
  return's remembered focus — returned within
  `restoredFocusWindow` and the #1207 memory's entry under the
  compositor's host, `isRestoredDesktopFocus` — is macOS
  restoring it, so the #1161 placement distrust stands down on it
  rather than bouncing the OS's own restore, and on nothing older,
  where the memory names whatever was honored last
  (`DesktopRaiseGateArmTests` ▸ the restored-focus triple); a move
  verb's departure of a window that was not the focus anchor stands
  the raise down too (#2888), asked at the VANISH against the anchor
  read ahead of the fold and ahead of the record's claim, never at
  the command, since an earlier window of a burst can hand the window
  the focus after its verb ran (`DesktopDepartureStandDownTests` ▸
  `burstInheritsTheRaise`); and
  the settle's own (#1364): `desktopSettle` never re-asserts a
  focus the switch itself removed — a window whose departure
  `departedWithDesktop` filed, through the one
  `fileSwitchDeparture`, no earlier than the switch grace before
  the switch and inside `switchDepartureWindow`, asked through
  the one `departedWithThisSwitch` and never by reading
  `DesktopMemory.switchDepartures` at a call site — and that
  record is re-keyed, retired and #634-forgotten with
  `honoredFocus`, since it is id-keyed like it
  (`DesktopSettleDepartureTests`). The arm reads no on-screen
  flag on purpose: the argument is the design-decisions entry's.
  **Jump's full-screen arm goes around the gate on purpose
  (#2939)**: Jump means to switch and `switchDesktop` reaches no
  native full-screen Space (#670), so a Jump to a window hosted on
  one — tracked `isFullscreen`, or away on a census `fullScreen`
  Space (#2930), judged by the one `isFullScreenHost` — goes through
  the one `jumpToFullScreen`, which activates the app FIRST and then
  raises (`AXHelper.activateThenRaise`), never `AXHelper.raise`.
  No implicit raise calls the arm, its seam or its raise. An away
  window's element comes from `AwayElements`, read through
  `KiwiCore.awayElement(of:)` alone and never a remote-token scan,
  which is a ruling of its own; a press on it reads the window id
  beside the act, so no other window takes it (#3951,
  `WindowActionWiringTests` ▸ `awayCloseChecksTheWindow`); and a removal
  path that can vanish a window to any Space nobody shows releases its
  registration BEFORE it emits `.windowDestroyed`, in the same turn,
  since the gone handler claims the element there for Jump and for a
  Desktop move's frame write (#3048). A path whose release must follow
  the destroy notes the element first through
  `AwayElements.noteRelease`, as `departEagerly` does
  (`DesktopMoveCrossingTrackedTests` ▸ `followWritesInItsTurn`). A window with no
  element brings its app forward (`docs/accepted-limitations.md`).
  `JumpFullScreenSeamTests` holds the raise's one home, the seam and
  the arm to Jump and both twins to the pin, `DesktopRaiseGateSeamTests`
  every other raise site to the gate, `JumpFullScreenTests` the arms
  and the sweep's order; the
  argument is the design-decisions entry's.
- **Several raises that must land in a given ORDER go through
  `raiseSequentially` / `performZOrderSequence`** — never a loop
  of bare `AXHelper.raiseQuietly` calls. The AX call returns once
  the app has *accepted* the raise, not once it has performed it,
  so a loop issues the whole sequence inside the window where
  none of it has happened yet and the apps land it in whatever
  order they reach it — the pile settles scrambled (#684).
  `ZOrderDrain` owns the verification, the budget and the timings
  they are sized from; read them there rather than quoting them
  here. What earns the sequence is a landing worth verifying — an
  order to keep, or a floor the raise must clear; a raise with
  neither needs none of it. A further order with its own floor
  rides the same sequence as another `RaisePass`, judged against
  that floor alone, its floor exempting the key window through
  `raiseFloor` as every floor does; the passes share one
  generation and one budget (#3826). Nothing scans for a bare loop, so a
  new ordered raise owes this deliberately. Weigh a teardown
  raise harder than a live one, and buy it a bigger budget: the
  quit-grid restack's raises run after management stops, so no
  later restore can correct a miss and this rule's usual "the
  next restore heals it" does not apply there (#688,
  `KiwiCore+TeardownRaise`). Weigh, for any sequence, what the
  frontmost app's key window costs inside it: a quiet raise
  cannot beat that window, so it never costs only its own slot —
  every window the order puts above it waits out a whole
  `landingLimit` that can never be satisfied. The two shipped
  sequences answer that differently *because its role differs*,
  and a third must say which it is. The teardown restack drops it
  from its TARGETS, since the circle would otherwise order
  windows above it. The float raise and the monocle restore keep
  it out of the FLOOR instead (`raiseFloor`, which owns the
  measurement) — and knowingly leave it among the targets, the
  same class of residue `floatLayerTargets` already records for
  mixed CGWindow layers. Price that residue as **n ×
  `landingLimit`, not one**: the landing check carries the
  unbeatable window in every subsequent comparison, so a plan of n
  raises pays the limit n times and can spend the whole budget
  with the mouse warp held for all of it (architect review,
  2026-08-03). The two guards are
  `ZOrderTeardownDrainTests`
  (`aPinnedMemberIsDroppedNotAbsorbed`) and `ZOrderRaisePlanTests`
  (`floatFloorExcludesTheFocusedWindow`), and
  `ZOrderSequenceWiringTests` pins that the teardown call site
  still drops it.
- A context site that **materializes scrolled-out scrolling
  frames — or monocle's or a scrolled run's parked frames (#881,
  #2235) — threads `screenNeighbors`** (#878), and a park or an
  unpark the layout loop issues snaps on every pass through the
  one `TilingEngine.parkSnaps` (`RunParkSnapTests`). A layout
  parks against `LayoutContext.parkBounds`, the screen's
  unreserved visible frame the stash parks against and
  `looksStashed` judges, never the shelf-reserved `bounds`, or a
  park reads as no park (`RunParkSnapTests` ▸
  `parkBoundsAreTheScreens`). A park frame, from a layout or the
  stash, is `TilingEngine.stashFrame`'s, never a corner x
  spelled beside it: every parked judge rebuilds its target
  through that function, so a hand-spelled x reads as parked
  while it drops the left corner's whole-x rounding
  (`StashLeftPeekTests`, #2753); a bottom-left park in the issued
  set is laid at the width the window draws where that is wider
  than the ask, through the one `parkingAtDrawnWidth` in
  `placedFrames`, never at the issue door, so every reader of where
  a window is agrees with what is sent (`ParkDrawnWidthTests`,
  #2759); a window already at its park is skipped on a re-issuing
  pass too (`RunParkSnapTests` ▸ `liftedParkIsKept`). A
  z-order restore or gate that judges frames computed now leaves
  out what `parkedByRun` names, and a classifier of the last
  pass's slots takes `shownSlots()` (`RunRestWiringTests`); a
  run's two ends are written together — by `persistRunHeads`
  after a pass (▸ `retileKeepsTheTail`), through `RunZone.ends`
  at a resize write (#2709). A layout joins the runs through
  `RunZone.zones` alone, its zones naming their role through
  `RunZone.ordinal` where a window can change role among them
  (#2709), and a run reader — the focus step
  (`runStep`), the park keep beside the inward post-pass, the
  readers above — reads a `RunCover` (the recorded one, or
  `RunCover.of` on a pass that records none), never a list of
  layout modes; a mode write clears every sizing store — the
  session ratios and `Space.resetSizing`'s set
  (`SpaceSizingCensusTests`), which every run reads — never a
  list of the modes it leaves or
  enters (#2541, the #458 reseed). A layout whose stored ratios
  sit beside a run — BSP's chain (#2542) — routes every ratio door
  (the keyboard press, the mouse drag, the capped writer)
  through the run first: a press or drag along the
  chain takes the run's step through the one `resizeBspChain`, and a
  side classifier counts the chain as one block at its region
  through `BspSplit.sides(…, chain:)`, never its members' slots,
  so no ratio moves for a window no ratio places
  (`BspRunCommandTests`). Outside the chain, every BSP ratio door
  takes its split from the one `BspLayout.splitOwner` and writes
  it through `writeCappedBspSplit`, keyed by the window that owns
  it (#3672, `RunPushCommandTests` ▸ `trailingDragMovesOwnSplit`):
  a door resolving a split of its own, or writing the shared
  ratio for a tiled focus, moves a split the resize did not name.
  A new scrolling layout then needs no
  second wiring (`GridRunCommandTests` ▸ `focusStepsIntoTheRun`
  holds Grid's focus step; that no mode list returns is
  review's):
  `TilingSettings.context` defaults the flags to all-open (the
  single-screen verdict), and nothing scans for the omitted
  parameter, so a new site that computes real scrolling frames
  without threading the engine's per-retile detection
  (`ScreenNeighbors.detect` over the `allScreenBounds` topology
  seam) silently reverts every edge to open — the #878 defect
  returning without a red. `layoutInput` is the threading site;
  capacity probes, bar-strip carves and schematic previews
  rightly omit it and get every edge open. The wall verdicts
  are an input detected fresh each retile, never a cache —
  which is also why a stash or corner consumer reads the same
  seam rather than enumerating screens itself. And a park
  corner comes from the one scorer over the screen rects,
  `TilingEngine.optimalHideCorner(for:among:)` — the stash
  asks it, `detect` stores its answer for a layout's park
  (#881, #3335), read through
  `TilingEngine.optimalHideCorner(neighbors:)` — never from the
  edge flags, which answer a screen stacked above another
  differently (`ParkCornerScoringTests`).
  `ScreenNeighborsPlumbingTests` pins the threading and the
  default; `ScrollingBlockedEdgeTests` the clamp forms.

## Sizes, resizes and scrolling

- **An app-enforced size bound is learned, never assumed
  (#677).** AX exposes no min/max-size attribute, so the engine
  learns a bound from its own asks: `retile` records each issued
  size and reads the settled, echo-fed state frame as the app's
  answer — the same ask refused with the same answer twice
  confirms a per-axis, PER-ASK `EffectiveSizeBound` entry, and
  **only a SETTLED read may cast either of those two votes,
  with one named carve-out** (#1083). A raw echo seeds and
  refreshes a candidate; it promotes one only through #1049's
  comply-then-revoke pair, where an earlier echo reported the
  window AT the asked size and so proved it took it. Every
  other raw promotion is barred, because an echo reporting the
  pre-ask frame is the same bytes whether the app refused or
  has merely not redrawn yet, and under load the second is
  ordinary for any app. A new `SizeAnswerChannel` therefore
  owes an honest `isSettledRead`, and widening what counts as
  settled re-opens #1083 through that door —
  `SizeBoundBaselineTests` holds all three verdicts (the same
  fixture answered by a settled read, by one echo, and by a
  repeated echo) and is what reds if either term is dropped —
  ENTRIES never generalize across asks (a grid-snapping app
  answers each ask differently; the deliberate exceptions are
  the compliance contradiction sweep, argued on `complied`, and
  the run's planning floor below) —
  while a CORROBORATED bound does, revocably (#1055, owner
  rulings 2026-08-27/28): `consumedWidth/Height` and `explains`
  answer an ask BEYOND `maxWidth`/`minWidth` with that bound —
  re-resolved once through the entry at the bound's own span,
  since the consume rewrites the ask the ladder sees — a
  per-ask entry outranks the generalization for any ask it
  matches, a FORCED (explicit-apply) pass probes past
  corroborated bounds via `LayoutContext.probesBeyondBounds`
  (never widen its producers past `retile(pass: .apply)`),
  corroboration requires asks `corroborationDistinctness`
  apart (a coarse snap's row height beats the entry-keying
  tolerance), and a corroborated ceiling corroborates the
  single floor entry at the same span — the fixed-span lend,
  paired values only. **The corroborating second ask is SENT,
  never awaited (#1439)** — the argument is
  `docs/design-decisions.md`'s entry of that name; what binds
  here: a confirmation arms its probe from `promote`, and a
  second arm site owes the same guards (`promote` is its one
  caller today, unscanned); the retile loop issues it
  only in place of an ask the anchor already answers, never a
  new one and never on a forced pass; it is re-issued once and
  only once its first answer seeded a candidate; a probe's own
  confirmation arms none, and an ask that has had its probe
  stays probed for the ledger's lifetime, since the compliance
  sweep re-confirms an anchor a grid app answers inside the
  tolerance; a PERFORMED probe is decided by the SETTLED read
  alone — `wantsProbe` keeps the settle probe wanted for a
  compliance at a pending probe's ask, `complied` is the one
  site that retires a probe on one, and `observe`'s verdict
  raises the placement the sweep would not send, while the raw
  echo retires nothing, so the emulator's snap-back still
  pair-promotes (`SizeBoundCorroborationProbeLifecycleTests` ▸
  `performedProbeIsDecidedSettled`); and a further baseline
  producer beside the retile
  gate's verdict owes the probe's four terms — a settled
  confirming read, consumed by one issue, killed by any ordinary
  `recordAsk`, checked against the anchor's answer at take
  (`SizeBoundCorroborationProbeTests` ▸ `rawPairArmsUntrusted`,
  `ordinaryAskDistrusts`; the rest of the ladder in that suite,
  its lifetime in `SizeBoundCorroborationProbeLifecycleTests`).
  A new per-window store on the learner joins its lifecycle
  hooks — `forget` and `rekey` discovered by reflection
  (`SizeBoundLearnerLifecycleParityTests`), the tombstone's park
  and revive still by hand. The loop's
  substitution through the explained skip (the `close` half is
  `SizeBoundResiduePlacementTests`'), the forced pass, the
  performed probe's retile on both channels, the pin and the
  placement pass —
  bounded to two, since an echo-quiet pass can confirm the
  answer it issued, and its flag clear afterwards — are
  `SizeBoundCorroborationProbeEngineTests`'; the drain after
  that loop is belt, unguarded. An issue stays out until a
  SETTLED read answers it (#2758): on an ordinary pass the take
  door — the loop's one probe door, never a second beside it —
  carries the issue's ask into every target that still asks a
  span the anchor answers, the loop sends no frame for a
  question already out, an issue an ordinary ask overwrote is
  re-sent at most `maxProbeResends` times, and the answer to a
  frame bent to an issue owes the placement; a new ender of an
  issue answers it through `noteProbeAnswered`
  (`SizeBoundProbeHoldTests`, `SizeBoundProbeInFlightTests`).
  The cap
  consequence softens: an evicted
  ask beyond a still-corroborated bound consumes without
  re-dancing, while evicting the corroborating pair itself
  silently revokes the generalization until it re-learns. The
  argument and the probe evidence are `EffectiveSizeBound`'s
  header and the issue (`SizeBoundGeneralizationTests`,
  `ScrollingFixedSpanCueTests`, `ScrollingBoundRepackTests`)
  — and
  hold a ladder PER ASK up to `SizeBoundLearner
  .maxEntriesPerAxis` (alternating layouts starved a single
  slot, device QA 2026-08-18; keep that cap sized past every
  real producer, because an evicted candidate re-opens the
  starvation) — after which the
  un-forced skip treats the refused target as "already there"
  (ends the endless re-issue) and the layouts place the residue
  (scrolling re-packs, monocle and a lone scrolling window
  center, and the split layouts plate a cell too small for its
  window, below; `SplitOverflow.placed` places what residue is
  left on the issued frames, #934).
  **In a layout that plates — the one
  `CellPlates.applies(to:)` — an app's minimum never moves a
  cut, a count, a ratio or a track (#3808), save BSP's borrow
  below (#3822)**: every reader of
  the shape or the sizing there — BSP's count trigger and chain
  thickness, a run's plan (`RunZone`), Grid's cap and track
  floors, Track's `geometricCap` and track-floor heal, and the
  press clamp (`effectiveMinSize` and `plannedMinSize`, through
  `tilesInPlatingLayout`) — reads `min_window_size` alone.
  Whether a cell shows its window is the one `CellPlates.cells` verdict
  against `LayoutContext.plateFloor` — the corroborated learned
  floor raised to the least refusal (#2774), and the setting
  on a forced pass, which asks every window at its cell so an
  apply never leaves one plated, and for a traveler (#944). The issued frames
  (`CellPlates.resolve`), every reader of what a pass parks
  (`TilingEngine.platedParked`, beside `RunCover`) and the
  plate overlay take that verdict; a new reader asking whether a
  window shows in its cell takes it too, never a floor compare
  of its own, and a new layout that plates joins
  `CellPlates.applies` rather than a mode list beside it
  (`CellPlatesTests`, `PlateOpeningTests`,
  `ResizeRefusalAppBoundTests` ▸ `platedFloorIsTheSettings`).
  A plated window parks under its plate, or, while it holds the
  global focus, opens at its own size through the pure
  `PlateOpening.frame`; which window opens is the one
  `LayoutContext.plateOpener`, and the overlay draws a plate for
  every plated window the pass did not open, never a focus read
  of its own. A focus that opens or folds a plate owes a pass:
  both focus doors ask the one `focusCrossesPlate` after their
  other arms, so a pass they already run decides it
  (`PlateOpenKeepTests` ▸ `focusCrossesThePlate`,
  `CellPlateWiringNeedleTests` ▸ `focusCrossingPlateRetiles`).
  An opened window stays where it opened while its cell and
  size hold: the ledger's `openAt` records an unheld open or a
  play's target, never a hold's park, and reaches the next pass
  as `LayoutContext.plateOpened` for its opener alone, never a
  re-pick (`PlateOpenKeepTests`). A change to where an opening
  lands goes through `PlateOpening.frame`, whose docstring owns
  the tie order, and `PlateOpeningTests`. A change between live,
  parked and open
  is held on the window's last frame until its plate covers it
  (`TilingEngine+PlateMotion`, the timing `BriefPocketPlan`'s),
  and a window under a hold takes no corroboration probe, since
  a resize would show past its plate. A forced pass holds and
  plays nothing, and the pass a play's cover releases runs past
  the motion gate through `MotionGate.exemptingWatchedPlay`,
  since the user is watching it, never `exemptingSwitch`, which
  would forgo the settle probe its instant asks owe
  (`MotionGateOwedWriteTests` ▸ `watchedPlayIsNoSwitch`). The plate
  panel stays on its window's Desktop (`StickyOverlaySpanTests`
  ▸ `cellPlateStaysOnItsDesktop`). A new per-window plate record
  is a `PlateLedger` dictionary, which `forgetPlate`,
  `rekeyPlate` and the recording pass's `sweepPlates` reach
  (`PlateLedgerTests`); the engine's gone, rekey and stash
  paths call the first two.
  **A sheet opens a plated window only on a close mark (#3876)**:
  `pressClose` mints it, after its guards and ahead of the off-main
  press, and only for a standing plate; the sheet spends it, an
  app's refusal of the press drops it, `forgetPlate` and
  `sweepPlates` clear it, `rekeyPlate` carries it, and
  `plateCloseBound` expires it, never opening anything. The open
  spends the mark before any other check, so a refusal still ends
  it, and stands down where a press or a focus move came after the
  mark, as the other owed focuses do; the loop asks
  `SheetFocus.awaits` before any AX read. A focus that leaves and
  returns inside the bound reads as no act, an accepted residue:
  never answer it with `WorkspaceManager.keyWrites`, which our own
  re-asserts move. A
  new door that opens a window under a sheet reads that mark,
  never a focus or a timer of its own (`PlateSheetOpenTests`,
  `PlateSheetMarkTests`, `SheetFocusWiringTests` ▸
  `closeMarksBeforeThePress`). KiwiHub's ⌘W mints none: its
  `jumpClose` leaves the window under its plate, since opening it
  would leave KiwiHub, whose ↩ goes there (#3951).
  **BSP's one exception is the borrow (#3822)**: a plated cell
  takes spare room across the nearest cut on each side of its
  short axis, trailing first, through `BspPlateFit`, written as
  each moved split's session ratio; a cut beyond those two never
  moves, and no move changes the layout's splits or run
  (`BspPlateFit.Shape`, `BspPlateFitBoundTests`). That is the
  borrow's cap, read off the laid-out result, so it is the one
  ratio door that writes through `writeBspSplit` and never
  `writeCappedBspSplit`, whose clamp would store a ratio past
  what the layout draws. A new
  borrow shape owes a ruling on #3822. It runs only
  at a tiled-arrangement change. An event fits in
  `KiwiCore.handle` only where its retile runs, ahead of it
  (`fitPlates(after:…)`, the Spaces it leaves read before the
  fold); an act wraps its write in `fittingPlates`, which fits
  only Spaces whose tiled members changed, so a reorder fits
  nothing. Every fit files its Spaces in
  `PlateFitLedger.eventFits`, which the event's rebase
  carries, so a fit by an act inside a handler joins the step
  too. The fit reads the provenance `handle` resolved and waits
  on no hold: it is no `settleArrival` consumer, and an arrival
  whose create trails it fits at the next change, which is the
  accepted residue, never a precedent for skipping that arm. A
  new window's open owes one late fit, filed by `oweOpenFit` in
  `PlateFitLedger.opens` and paid by `fitOpenedPlates` at the
  head of every retile outside a user act's undo step, while the
  open's settle lasts and its Space's tiled order, session
  sizing and top undo step stand; a door that should
  void it changes one of those, never the ledger beside it
  (`BspPlateFitOpenTests`). A subrole or overlay change fits
  nothing (`PlateFitWiringNeedleTests` ▸
  `subroleAndOverlayNeverFit`). A new door that changes a
  Space's tiled set joins one of those, and a door that must not
  fit — a reveal, a re-track, a swap or `fileTrade`, a profile
  apply, a resize — calls neither (`PlateFitWiringNeedleTests`
  counts the callers; `BspPlateFitEventTests`,
  `BspPlateFitActTests`, `BspPlateFitUndoTests`).
  Outside those layouts — Floating and Scrolling — a SIZING
  reader (`plannedMinSize`) reads a window no smaller than its
  least refusal: the least answer among its entries that
  answered more than `refusalMargin` above their ask
  (`EffectiveSizeBound.refusedFloor`). The
  corroborated reading never emits: keep
  it out of `consumedWidth/Height`, `explains` and `centered`.
  The trade: a window is never asked below its refusal again,
  so only what drops the entry lowers it — a forced pass, an
  eviction, the gesture sweep, a forget — and a refusal learned
  under another layout counts here too. And only
  a SETTLED read — the retile-time gate, the
  settle probe — may clear learning on a compliance (#1049): a
  raw echo's compliance can be the transient half of an app's
  comply-then-snap-back (the Android emulator animates to the
  full ask, holds it ~0.4 s, snaps back), and clearing on it
  wiped the ladder every probe cycle, so "twice in a row" never
  accumulated and the dance re-issued forever
  (`SizeBoundInvalidationTests`,
  `SizeBoundTransientComplianceTests`). Three obligations
  follow. A frame-producing context
  build **threads `sizeBounds`** the way it threads
  `screenNeighbors`, and `travelers` beside them (#3794) —
  `layoutInput` is the site, probes and
  previews rightly omit it (`SizeBoundPlumbingTests`). A path
  that changes a window's size outside the engine's asks **owes
  the ledger an invalidation** — a genuine resize that is no
  user gesture forgets outright, rekey migrates — or a stale bound pins the window
  at a size the app no longer insists on
  (`RetileBoundSkipTests`). A user's resize gesture
  (`isResizeGesture`) owes the sweep instead: the open ask, the
  candidates and the pending probe's issue and baseline retired,
  and only the entries its size contradicts dropped — a forget
  there dropped Grid's cap mid-drag and the press solved against
  a shape the render never drew (#2706,
  `SizeBoundGestureResizeTests`). An unlearning sweep asks
  `EffectiveSizeBound.Axis.isContradicted`, never a floor/ceiling
  comparison of its own. A new per-window learner store answers
  the gesture sweep too (`SizeBoundLearnerLifecycleParityTests`).
  The gate tells our echo from
  that resize by the applier's recently-set stamp (and, past its
  grace, by `ledgerExplainsResize`), so the stamp is written at
  ENQUEUE ahead of the set and AGAIN after it, never only after
  it returns (#1254): an app posts its notification while
  performing the set, and the notification's read reached the
  main actor 57–74 ms after a press, before the per-app queue
  had stamped, so the gate wiped the ask on our own spring's
  first frame — every press learned nothing, the floor was
  corroborated late and only through the baseline arm, and a
  bound already refusing vanished on the next performed ask
  (`FrameApplierStampTests` pins the enqueue stamp,
  `SizeBoundGateNeedleTests` the pair; the measurement is on
  the issue). What that fix leaves is the learner's own latency
  — `docs/accepted-limitations.md`'s split-layout row states
  it. A GONE path (destroy, hide) is the
  #1049 carve-out to #152/#158's destroy-forgets: it takes
  `stashSizeBoundOnGone`, never a bare forget — the believed
  ledger parks in a pid-checked tombstone the same window's
  re-add revives before its arrival retile, because a slow-AX
  app flaps (dropped and re-added under the SAME id seconds
  apart) and a plain forget re-ran the whole learn dance on
  every flap and unhide. `SizeBoundReviveTests` pins both gone
  arms and the stand-downs; a NEW gone path joins the stash
  deliberately, since nothing scans for a bare forget beside
  it. And only the layout loop
  **records asks** — a stash park or float restore is not a
  layout ask, and learning from one keys a bound to a frame no
  layout re-issues. The converse holds too: every frame the
  engine issues retires the open ask (`supersedeAsk`, from
  `applyFrame` and `setFrame`, and from `stash`'s already-parked
  return), and only the loop's `recordAsk` right after its own
  `applyFrame` re-opens one — otherwise a reading of a park, a
  float seed or a restore answers a question the window was
  never sent, the boot race that confirmed half-screen maxima on
  a parked monocle Space (#1694, `StashSupersedesAskTests`).
  Rendering may
  additionally trust an UNCONFIRMED candidate (the overlay pin's
  fallback — cosmetic, self-correcting); geometry never may.
  The ladder is `SizeBoundLearnerTests`; the
  overlay half is [borders.md](borders.md)'s pin row.
- **A layout frame reaches another app inside an
  `AXEnhancedUserInterface` hold, and an instant one owes its own
  settle (#2187).** Route a frame with no animation through the
  instant set, never `animate`'s no-animation write, which holds
  nothing — Reduce Motion is the instance
  (`ReduceMotionInstantWriteTests` ▸ `animatedFrameHoldsEUI`). A
  write path that lands a layout ask instantly takes the #677
  settle probe from `applyFrame`'s returned verdict, never a copy
  of its branch, through `onInstantLayoutAsk` after `recordAsk`;
  a re-issuing pass owes none, and neither does a pass inside
  `MotionGate.exemptingSwitch`, so a new caller of that scope
  forgoes the probe on purpose (`ReduceMotionInstantWriteTests` ▸
  `instantAskOwesTheProbe`, `SizeBoundGateNeedleTests` ▸
  `instantAskProbeIsWired`). An instant set onto another screen
  writes its frame again after `crossScreenResendDelay`, since an
  easing app clamps the first to the screen it left; a newer write
  cancels it, a park or an unpark owes none, and a new hold that
  must stop it joins `FrameApplier.resendStandsDown`, wired once in
  `TilingEngine`'s init (`ReduceMotionInstantWriteTests` ▸
  `newerWriteCancelsTheResend`, `unparkOwesNoResend`,
  `parkOwesNoResend`, `dragStandsTheResendDown`). A write the
  Space slide's hold stages owes none either: it lands once, at the
  slide's landing (#2524, `FrameApplierHeldTests` ▸
  `heldSetOwesNoResend`).
- **Route an applier write with a size through
  `EdgeBandWrite.write`, never `writer.setFrame` (#2894)**, or
  through `SizeLedWrite`'s `Lead.write` for a floating keyboard
  resize, which lifts through `EdgeBandWrite.lift` (#2981,
  `EdgeBandWriteSeamTests` ▸ `sizeLedTakesTheLift`). `EdgeBandWrite`
  moves a window ending near a screen's bottom or right edge
  clear of it before sizing it, which macOS would otherwise
  refuse; its docstring carries
  the measurement. Lift only an edge `EdgeBandWrite.bands` names
  (#2966, `EdgeBandGateTests`); its docstring carries where a band
  is measured and where it is not. A lift that runs where nothing
  refuses is a visible jump per press. A band answers for the frame
  it was asked with, at enqueue; anything read from the window's
  current frame is decided on its queue. The screens it reads come
  from `TilingEngine.allScreenFrames`, never a live read in the
  applier, and the setting through `FrameApplier.separateSpaces`.
  Whether a write shrinks the window is the window's own frame,
  read on its queue for every sized write ending near an edge
  with a band — never a record of what was asked or echoed, which an
  app's own resize or a spring's overshoot leaves behind. A merge
  over a waiting write keeps its band through the one
  `EdgeBandWrite.mergedBand`, held and queued alike
  (`EdgeBandWriteSeamTests` ▸ `mergesTakeTheOneRule`).
  `EdgeBandWriteTests` ▸ `applierWritesThroughTheBand` drives the
  three doors, `unaskedGrowIsLifted` the window's answer,
  `EdgeBandRightEdgeTests` ▸ `rightEdgeShrinkLands` the right
  edge, and
  `EdgeBandWriteSeamTests` ▸
  `appliersTakeTheBand` reds a `FrameApplier` file spelling the
  writer's frame call. The quit gather's direct
  `WindowControl.setFrame` is the one ruled exception: nothing
  learns from a frame written at quit.
- **A scrolling viewport offset travels with the slot it was
  measured against (#966).** One slot size serves the whole
  row, so anything that changes it — a resize, a window opening
  or closing ahead of the focus, a #677 re-pack — moves every
  slot underneath that offset, and `follow` is the one anchor
  that reads it. So `Space.scrollRest` carries the offset AND
  the focused slot it was measured against as ONE value: the
  same focus holds that slot's place on screen, a different
  focus holds the offset and pans minimally (#66). **A REORDER
  releases the slot in the model (#1353)** — every `Space`
  primitive that rewrites the order calls
  `Space.releaseScrollSlot`, so the next pass holds the viewport
  and the pair visibly trades places — because the layout cannot
  tell a swap from a neighbour closing ahead of the focus, and
  only the model knows which happened. So **write the window
  order through a `Space` primitive, never beside a call site**:
  `ScrollSlotReleaseSeamTests` scans `KiwiDeskCore` outside
  `Models/` for an order write and its `allowed` map is the one
  copy of the mode-bound exemptions; `ScrollSlotReleaseTests`
  holds each primitive and the arrival that keeps the slot;
  `ScrollingResizeAnchorEndToEndTests` holds the keyboard swap
  and the bar drop on screen, and skips on a headless host.
  "Place" is the slot's leading edge, except where it was
  resting flush against the TRAILING border, which is the edge
  it keeps instead — otherwise a shrink tears it off a border it
  was sitting on, and two situations nothing on screen
  distinguishes (flush-with-more-behind vs last-in-row, which
  the boundary clamp already holds) answer differently. Flush at
  both borders takes the leading edge. Which is why the recorded
  slot carries the VERDICT rather than the geometry behind it —
  the argument for that is three paragraphs down, and is stated
  once.
  Three obligations follow. **Never split the pair into two
  fields** beside each other, and never re-derive the verdict
  at a call site — `ScrollingLayout+Offset.heldBase` is its home — nothing scans for either, so each new author
  owes it deliberately. **A layout PASS never DESTROYS provenance
  it was handed**: a nil slot is the "no provenance to re-anchor
  from" verdict, so a pass that carries an offset through
  carries its measurement too, and one that drops it silently
  reverts to the pre-#966 behavior — the model's reorder release
  above is the one sanctioned drop, and it is not a pass. A new producer of a
  rest joins `ScrollingResizeAnchorEndToEndTests`, because a
  suite that injects the rest by hand cannot see a producer at
  all — which is most of them, and is why that end-to-end suite
  states a skipped host must read as a SKIP rather than a green.
  And a **new id-keyed home inside
  `Space` owes `Space.rekey`**: `scrollRest.slot.window` is a
  bare id in a struct, which `WindowRekeyParityTests`' count
  pin cannot see — only its `String(describing:)` scan can, and
  only because the fixture populates the field.
  And the verdict is reached at the PRODUCER, where the offset
  and the viewport it was measured in are both in hand: a
  consumer comparing a recorded extent against a later `along`
  is deciding flushness about a viewport the slot never sat in,
  which a bar toggle or a gap edit is enough to change.
  `ScrollingResizeAnchorTests` pins the discrimination itself —
  same focus, different focus, no slot, fixed anchor — and the
  row-end clamp that outranks it (a clamp that is `follow`'s
  ALONE since #1388: `center`, `start` and `end` rest the focus
  where they say whatever the row's extent, and under them the
  slot the anchor places is the one `ScrollingLayout.subject` —
  the tiled focus, or while a float holds focus the window the
  rest remembers — so a scrolling metrics consumer reads
  `subject` and never `context.focused`; a held rest is bounded
  only once that window has left the row —
  `ScrollingAbsoluteAnchorTests` ▸
  `floatFocusAnchorsTheRememberedWindow`), that last on a
  NON-last focus
  deliberately, since a last slot at a legal offset is
  flush-trailing by construction and would let the border arm
  answer in the clamp's place. `ScrollingBorderAnchorTests` is
  the border half: the arm that keeps an edge, the tolerance
  that decides flushness, and the producer's recording.
  `ScrollRestPlumbingTests` pins the carrier. The product
  ruling — including why a reorder is ruled OUT at the model
  rather than in the layout — is `docs/design-decisions.md`'s.
- **A scrolling share is a share of the PITCH, resolved in ONE
  place (#1382).** `ScrollSize.resolved` — and `editablePoints`,
  the press base — take the inner gap of the axis they resolve
  on as a REQUIRED argument, so `f·(along + gap) − gap` tiles n
  slots of 1/n exactly; a consumer hands the resolver that axis's
  inner gap and never `0`, which reinstates the bare-axis
  reading the compiler cannot see (`ScrollingPitchTests`, and
  `LayoutSchematicPitchTests` for the preview, which calls the
  resolver rather than copying it). A count↔fraction inverse
  or a "how many fit" door is Core's, homed beside `pitched`,
  never GUI arithmetic over a screen frame.
- **A Maximize length resolves against a screen, and back, only in
  `TilingEngine.maximizedBounds` (#3460)**, against the fill's own
  region — `visibleBounds`, since a Maximize hides the bars and
  takes no gaps, so `layoutBounds` is the wrong region. A reader
  outside the press — a Settings readout, an overflow line, a unit
  flip — takes `KiwiCore.maximizeRegion(on:)`, whose
  `MaximizeRegion` reads the screen through that hook and answers
  through that function, never arithmetic over a screen frame of
  its own (`MaximizeLengthResolutionSeamTests`,
  `MaximizeLengthFillTests`). A clamp of a typed or parsed value to
  its own range is not a resolution.
- **A resize store holding an absolute LENGTH owes a ceiling,
  and since #1057 the whole press DECISION lives in ONE pure
  type (#966/#1057).** `ScrollSlotDomain.decide` — reached only
  from the `writeCapped*` seam, which resolves the base input
  off the ENGINE's computed frame for the focused window
  (#1063, `ScrollingFreshLedgerPressTests`: a reconstruction
  beside the layout asked the ladder at a span no layout
  issued, so a fresh ledger ballooned the press; the consume
  of the layout-floored, viewport-capped store stays as the
  fallback for a focus the engine computes no frame for — a
  floating or native-fullscreen focus, mid-adoption) — owns
  every cap and refusal arm
  (`ScrollSlotDomainTests`); a new arm goes there, never inline
  in a writer. The obligations it holds: the press measures
  from the focused window's DRAWN span; a press the window's
  bound blocks outright refuses IN PLACE (pill, no write, no
  neighbor moved); never-reduce-a-configured-value is
  GROW-only — a shrink is the user's deliberate act and
  rewrites the store from the drawn span; the floor never
  raises the store and wins the narrow-display contradiction;
  the viewport truncation is a silent stop (no pill, no
  bounce). The #966 auto-store trim on the first press is
  RETIRED — the drawn-span base supersedes what it bought.
  The pre-#1057 clauses below stand where they still apply: A ratio or a share is bounded by
  construction; a length is not, so it can bank growth the
  layout never draws (`min(along, …)`) and then charge a press
  per invisible step on the way back. Three obligations for one.
  The ceiling clamps beside the floor at the interactive write
  site, never in the value type — `ScrollSize.minPoints` is a
  property of a slot and an ABSOLUTE-LENGTH maximum is a
  property of the screen (`maxFraction` is rightly in the type:
  a fraction is unitless). It is the area the layout DRAWS,
  taken from the same `LayoutContext.usable` carve
  `ScrollingLayout.metrics` caps against, never the layout
  region it is carved from — the difference is the outer gaps,
  the same defect in miniature.
  And it never reduces a CONFIGURED LENGTH: an explicit
  `scroll.set_slot_size` above the ceiling is a deliberate
  statement that survives undocking, so a grow refuses rather
  than rewrites. An `auto`/`%` store is deliberately NOT covered
  — it resolves against the region, so leaving it alone would
  re-bank the outer gaps on the first press; that trim is the rule
  working, not a defect to fix back.
  The focused window's learned app MAXIMUM joins the same
  write-site ceiling (#1055): believed only under the floor's
  own two-distinct-asks corroboration
  (`EffectiveSizeBound.maxWidth` / `maxHeight`, read through
  `effectiveMaxSize`), and it may only ever REFUSE a shared
  store, never trim it — one slot serves the whole row, so a
  trim to one window's limit visibly shrinks every neighbor on
  a grow press. A grow the app ceiling truncates cues
  `ownMaximum` on the focused window; one the viewport
  truncates stays wordless (`ScrollingAppCeilingTests` pins
  the refusal, the never-trim and the silence). A second
  absolute-length store, or a new `maxWidth` consumer, owes
  these obligations deliberately — nothing scans for a site
  that never wires the ceiling at all.

  **A press writes FORWARD, never across the store (#1083).**
  The layout draws a bound-pinned window at its learned limit
  and the press measures from that drawn span (#1057) — so
  where the drawn span sits on the far side of the store, that
  base wrote across it: a grow from a pinned 715pt window
  inside a 1160pt auto slot wrote 765 and trimmed the row, and
  the shrink mirror raised a 300pt store to 775. Take the base
  from whichever of the two lies forward of the press — `max`
  on a grow, `min` on a shrink — which keeps both #1057 cases
  and makes the crossing impossible by construction.
  `ScrollSlotDomainTests` holds both directions with the device
  numbers. Do NOT answer this with a guard on the write
  instead: that was tried and swallowed the press with no write
  AND no cue, and a press that does nothing must always say
  why.
  Scrolling is the only such store today, which is an
  observation rather than the rule.
  `ScrollingSlotCeilingTests` pins the drawn area rather than
  the region (on both axes — the vertical one is where the bar
  strip makes the difference visible), the configured-length
  rule, and the floor outranking the ceiling. That the ceiling
  is not in the value type is review's: no suite can see a
  maximum nobody wrote.
- **What counts as SIZING is stated where the store lives, and
  a resize never writes the authored override (#764).**
  `Space.resetSizing` clears the sizes the Space holds (its
  docstring and `SpaceSizingCensusTests` name them) and the
  session ratios' clearing doors
  in `KiwiCore+SessionRatioWrite` clear the per-Desktop layer
  (#2921); `reset_layout_sizing` is a loop over both — the active
  Space or one by id on the Desktop shown, or `all` on every
  Desktop (`ResetLayoutSizingScopeTests` the Space scope,
  `SessionRatioDesktopTests` ▸ `resetScopes` the Desktop scope) —
  names no size field itself, and a resize store kept outside
  `Space` is cleared through a `KiwiCore+SessionRatioWrite`
  clearing door, which the verb calls, since
  `SpaceSizingCensusTests` sees `Space`'s properties alone —
  and touches
  `TilingSettings` not at all. A resize path writes through
  `KiwiCore+SessionRatioWrite`'s `write*` and never an
  override's size field, and the overlay in
  `TilingSettings+Resolution` reads the layer AHEAD of the
  override — `SessionRatioOverrideTests` ▸
  `resizeLeavesTheOverrideAuthored` and
  `everyOverlayLineReadsSessionFirst` pin the precedence, the
  #933 bullet below the writers' route — so the override is the
  authored value the reset returns to by dropping the layer;
  the argument, and the rejected snapshot, are
  `docs/design-decisions.md` ▸ *A reset of layout sizing*. An
  explicit per-space `_override` setter clears that space's
  session field through the one `clearSessionRatios(for:)`
  door, or the write visibly does nothing (#383's trap one
  layer down): `SessionRatioOverrideTests` ▸
  `overrideSetterClearsShadow` and
  `allOverrideSettersClearTheirField` hold the four setters,
  and `SessionRatioSeamTests` holds the store and its writer to
  the seam file and every overlay read to the one
  `sessionRatios(of:)` door, which each resolver requires. A stored
  property added to `Space` is classified by
  `SpaceSizingCensusTests` — cleared by `resetSizing`, or named
  structure with its reason — or it reds; a new resize knob
  owes a `SessionRatios` field, its overlay line and its two
  setters' clears BY HAND, since `SessionRatioTests` ▸
  `fieldCountPinsTheMirrors` counts the fields alone. A
  cleared weight can change
  which windows overlap, so the verb records the track restore
  through `requestZOrderRestoreAfterDispatch` gated on the one
  `activeTrackOverflows` predicate — never `scheduleZOrderRestore`
  or the immediate arm, since its retile is the dispatcher's
  trailer and an arm ahead of it runs off the pre-reset frames
  (#153, `ResetLayoutSizingZOrderTests` the pending restore,
  `ResetLayoutSizingWiringTests` the absent immediate arm).
- **An interactive resize write goes through the shared capped
  writers (#933).** The keyboard `resize` verb and the mouse
  resize end call the one set of clamped writers — the
  `writeCapped*` family, named by that prefix rather than by a
  file, since it has already outgrown one
  (`KiwiCore+RatioWriters` and `KiwiCore+ResizeScrollSlot`) —
  and, for the WEIGHT stores, the one `resizeStackMember`
  and the one `resizeTrackMember`, which clamp through
  `StackLayout.weightStep` and which the keyboard verb and the
  mouse drop both take (#941, `StackWeightDragTests` ▸
  `dragMatchesTheKeyboardVerb`), and the one `resizeGridMember`,
  which moves a grid edge through `GridTracks.moveEdge` against
  the render's own solver and is the one caller of the raw
  `writeGridWeights` (#763, `GridWeightWriterSeamTests`) —
  never a raw `writeSlotSize`, `writeSplitRatio*`, `writeMasterRatio`, `stackWeights` or
  `trackWeights` write beside a resize call site, which is
  exactly how the mouse `.scrollSlot` drag crossed the floor
  the keyboard path refused. The writers clamp each side at its
  members'
  effective minimums (`min_window_size`, raised by a #677
  learned bound outside a layout that plates, #3808) and cue a
  truncated attempt — a pill on each end
  (the trier names the reason, the blocker marks itself), the
  bounce on the trier
  (`ResizeSizeLimitFeedbackTests`,
  `ResizeNeighborLimitTests`). A keyboard BSP press asks
  `bspPressMoves` before the capped writer and writes nothing where
  the press would not move the focused window the way asked; the
  mouse drop does not ask it (#2969,
  `HeldResizePressTests`). A press that moves nothing names the
  limit that stopped it, a floor (the window's own or a mate's)
  winning over a ratio's or a weight's own limit, and a weight
  writer's limit arm takes the one `cueWeightLimit` (#3643,
  `RunPushCommandTests` ▸ `stackFloorWinsOverTheLimit`). Along a run's scroll direction a
  grow pushes instead (#2709): what a press inside a zone laid by
  floor and weight writes is the one pure `RunZone.press`, which
  `resizeInRun` stores whole and a whole-zone weight step a
  neighbour's floor stopped asks through `pushOrCue` before any
  neighbour-minimum cue — a writer refuses no grow the run could
  take, and decides no length, side or pushed window of its own.
  A run's weight step goes through `RunZone.checkedWeight`, which
  judges it against the render's split, since a step that flips
  between the whole split and floor-and-share redraws every share
  (#2967, `RunZonePressPropertyTests`), and against the drawn
  move: a
  run press takes a false `StackLayout.weightSpent` as room to
  move only where the step's drawn change clears
  `RunZone.unchangedTolerance`, and answers a smaller one as the
  weight's limit (#3634, `RunZonePressPropertyTests`). A Track
  or whole-zone weight writer takes
  that verdict from `WeightStepOutcome.spent` and never the bare
  `StackLayout.weightSpent(_:by:)`: the outcome judges by the span's
  share, a run press by the render's redraw, and each caller takes
  one (#3661, `RunPushCommandTests` ▸ `trackNearTheLimitCues`); a
  new writer calling the bare compare is review's, since nothing
  scans for it. A whole-zone
  writer clamps its step at floors no lower than the ones `fitsWhole` plans —
  `KiwiCore.plannedMinSize`, the clamp twin of the floor
  `RunZone` plans at — so a floor input joins both, or a
  step crosses the split; a Grid's fixed cells are exempt, since a
  zone that fits whole draws them (`RunZone.drawsSlots`). The
  Stack writer is guarded (`ZoneWeightDoorTests`); the Track and
  BSP chain writers are review's.
  A press's lengths and the run's two ends are stored in one
  write, and whether a stored length plans is the run's alone
  (`RunZone.honouredSizes`): the render takes it and the persist
  step keeps exactly what it planned (`RunCover.Run.sized`), never
  a predicate of its own (`RunZonePushTests`,
  `RunPushCommandTests`, `RunPushMateTests`). A mouse caller hands
  the edge it moved (`MouseResize.movedSide`), the keyboard
  `.both`. A shrink of an outer edge reaches that writer only past
  the drop's filter, `MouseResize.keepingInnerEdgeChanges`, so the
  filter's required `shrinkTrades` and `press`'s pull both read
  `RunZone.shrinkTaker`: a new way for a zone to hand on a shrink
  answers in `shrinkTaker`, and an axis another door owns — a Stack
  master zone along the split, whose axis moves the ratio — says so
  in `MouseResize.stepsZone`. A test of an outer edge starts at
  `handleDragEnd`, since one from `handleResizeEnd` skips the filter
  (#2970, `RunDragEndTests`, `RunDragEndChainTests`).
  And a weight clamp divides the
  span the LAYOUT divides — the one
  `StackLayout.weightedSpan` copy, kept `minSizeMargin` above
  exact equality — never the raw region span, which crosses
  the layouts' cascade checks by exactly the gaps it ignored:
  that is how #925's clamp still collapsed a
  clamped-at-minimum track space into a pile
  (`WeightStepOutcomeTests`).
  And a write-time clamp is only half the guarantee (#944): it
  validates against the membership at PRESS time, so a track
  session store also rides the retile-time heal
  (`healTrackSessionWeights`, called from `KiwiCore.retile`;
  the math is `StackLayout.healedWeights`) — a NEW session
  weight store joins that heal in the same change, or a
  membership change after a legal write collapses the space
  into a pile the clamps cannot see coming. The one other
  answer is a store whose weights cannot pile its Space and
  whose floor the RENDER keeps through a pure solver that never
  writes the store: Grid's track weights (#763), whose cascade
  is judged on EQUAL cells (`GridLayout.shape`) and whose floors
  are `GridLayout.trackFloors` drawn by `GridTracks.lengths`,
  (`GridTracksTests`, `SplitOverflowTests` ▸
  `gridKeepsTheColumn`). Every reader of Grid's shape — the
  render, the overflow run, the resize — asks
  `GridLayout.shape(for:in:)`, whose cap fits `min_window_size`
  and no learned floor (#3808, above). A store taking
  that answer states both halves, and a press on it solves
  against the same render.
  `TrackWeightHealTests` pins the wiring, `WeightHealTests`
  the math; the ruling and the stack-zone residue are in
  `docs/design-decisions.md`. **No split store heals to an
  app's minimum (#3808)**: a BSP ratio and the Stack master ratio
  move only for a press, a drag or a sizing reset, and a window
  whose minimum its cell cannot hold is plated (above). A heal
  that writes a ratio, a count or a track size for a learned
  floor in a layout that plates is a new ruling, not a fix. The
  heal stands down on an apply's
  probe, so an explicit apply owes one ordinary pass once every
  window has answered its asks: `retile` arms it for every probing
  pass that runs through the one `oweApplySettlePass`, the body
  re-arms only through it until two looks a delay apart find no
  tracked window moving, and an apply door arms nothing of its
  own, or a Save keeps the reseeded weights until an unrelated
  event (#2785, `ApplySettlePassTests`). A
  per-Space session-store heal asks the one `healStandsDown`
  before it writes, so it never writes from a membership a
  Desktop switch mixed: inside the switch grace it stands down
  and owes that same pass, and while a member is a window no
  shown Desktop hosts — read through the one batch seam
  `DesktopMemory.readOffShown` — it stands down until the member
  goes; the gate never decides membership (#2907,
  `HealStandDownTests`). The scan holds only the heal files it
  names, so a new heal file asking the gate is review's
  (`HealStandDownSeamTests`). A refusal cue is a press's alone:
  a retile plates what does not fit and draws no pill. The
  residue and the plates land on the frames the retile ISSUES
  (`TilingEngine.placedFrames`, through `SplitOverflow.placed`
  and `CellPlates.resolve`), never inside the layout
  algorithms, which stay pure. **A pass produces
  TWO frame sets, and a new reader says which it takes**: a
  reader that CLASSIFIES slots — a side, a drop target, a
  neighbour, a cascade order — keeps `calculatedFrames`, and one
  that acts on where a window IS — a cue drawn on it, the
  unsolicited-resize check — takes `placedFrames`, because an
  inward or opened frame overlaps its neighbour by construction
  and a parked one sits at the hide corner, so a classifier
  handed either reads a pile (`BspSplit.sides` dropped both
  windows of an overlapping pair that way), while a cue handed
  the slot draws beside the window.
  `FrameSetReaderCensusTests`' `allowed` map is the one copy of
  who reads which and why. The issued set carries one float, a
  maximized one's fill (#3036), so a new issued-set reader rules on
  that entry rather than reading every key as a tile. The stack
  zone's own shares stay out (#944). `SplitOverflowTests` holds
  the post-pass and `CellPlatesTests` the plates; the ruling is
  `docs/design-decisions.md` ▸ *An app's minimum plates a cell,
  never moves a cut*.
  **A learned CEILING's slack is shared on the same issued
  frames, never in a store (#3217)**: `SplitCeiling`, called from
  inside `SplitOverflow.placed` ahead of the inward pass, lets a
  container whose every member is capped yield, down to its
  members' combined ceiling, to a neighbour that can grow — a
  Stack column and each window in it, a BSP split's two sides,
  a Grid column and row. A member with no ceiling keeps the
  container's share, a forced pass stands it down, and no ratio
  or weight is written, so a forgotten ceiling hands the slack
  back on the next pass; the ruling is in
  `docs/design-decisions.md`. An arm answers nil, leaving the
  slots, wherever a zone runs or piles and wherever no span
  moves, so a new layout or container joins it there and
  re-derives its structure from the layout's own doors, never a
  copy of their walk. This is a second way the two frame sets
  part: a receiver draws over part of the yielder's slot without
  any overlap, so a reader that aims the pointer at a window or
  hit-tests its drawn edge (the mouse warp, the resize-press
  test) takes `placedFrames`, while a drop target keeps
  classifying slots and a drop over that strip lands on the
  yielder — the accepted residue (`SplitCeilingTests`,
  `SplitCeilingLayoutTests`, `SplitCeilingShareTests` ▸
  `wiredIntoIssuedFrames`, `FrameSetReaderCensusTests`).
  And the track count — automatic or a FIXED limit — fits
  `min_window_size` on the cross axis alone, through the one
  `TrackLayout.geometricCap(for:of:)` (#3808, above) — while
  the count is only feasibility, so the heal's second pass
  re-shares the track weights until each track draws
  `min_window_size` and no wider
  than its members' corroborated ceiling, read through the one
  `trackCeiling(of:in:)` over `LayoutContext.learnedCeiling` —
  the pure twin of the clamps' `KiwiCore.effectiveMaxSize`, two
  homes until a pure static both can route through
  (`TrackLayout.flooredWeights`, `TrackFloorHealTests`,
  `TrackCeilingHealTests`, #1488) — and the resize clamp reads
  that ceiling too, refusing a grow AT it with the own-maximum
  pill rather than landing a write the heal un-writes
  (`TrackCeilingHealTests` ▸ `growAtCeilingIsRefused`). A
  consumer of the cap takes the render's own input
  through `layoutInput`, never a context built beside it, over
  the LOCAL list where it WRITES stored weights, since a
  traveler must not rewrite them (#944) — and a
  retile-time writer runs inside `KiwiCore.retile`'s
  `withForcedPass` scope, the one writer of the pass flag, so
  an apply's render and its heal fold alike, while a press-time
  READER (the resize clamp) takes the unforced verdict, which is
  what the next event pass draws
  (`TrackCapPlumbingNeedleTests`); the ruling is in
  `docs/design-decisions.md`.
  And a track fold consumer holding a `LayoutContext` — the
  render, the heal, the resize clamp, the `track.swap` gauge —
  takes `TrackLayout.renderPartition(of:in:)`, the one assembly
  of the cap and the fold over one list, so a refusal names a
  share the screen draws (#1488, `TrackResizeFoldTests`); a
  consumer with no context in hand at that moment (the swap's
  headless fall-through) takes `TrackLayout.foldedPartition`,
  never a hand assembly of `counts` → `overflowCap` beside it. The hand copy shipped at
  three sites and drifted before the #944 rounds extracted the
  one assembly, and a fourth grew before #1488 extracted the
  cap beside it; nothing scans for a new hand copy, so each new
  consumer owes the routing deliberately — a fold-rule change
  that updates the render and misses a hand copy re-opens the
  exact divergence the extraction closed.
  And **a refusal names a window the write could have MOVED**
  (#1259). The own-minimum wording is owed only to a focused
  window ON the side that could not shrink, so a writer STATES
  that (`focusedIsBinding`, the one discriminator
  `reportResizeRefusal` takes) from its own partition rather
  than inferring it from the gesture's direction — including
  the case where the focused window is in NO group of it, which
  every writer has: a stack zone and a track partition the
  TILED members, and no live focus is outside them — a
  construction net, since the #670 bullet's `resize` clause
  rules every droppable focus ahead of the writers (#1298,
  #1301) — while bsp's two sides are the split's own (#3672): its
  owner, and the rest behind it, the binding side read off the
  WRITE's own direction, and a tiled focus no split bounds on the
  axis is refused before any write (`refuseBspNoSplit`), so no
  cap counts a floor the split was not constraining.
  With no tiled focus the write still lands, on the shared ratio
  (`writeSharedBspRatio`): a ratio is a stored per-space value
  whose caps protect
  the REGION rather than the windows currently in it, so an
  empty or unsplit space still records what a later split opens
  at (#383/#44/#458, `SessionRatioTests`, whose cases drive
  exactly that: a change that refuses the write to silence an
  "invisible ratchet" reds them). Two obligations on
  the cue there, because the sentence it draws is a claim about
  the arrangement rather than a limit reached: it is owed on the
  FIRST press rather than whenever the clamp happens to bite,
  and `noAxisHere` says the OTHER axis divides, so a group with
  ONE member takes `nothingToDivide` instead (#1258) — the count
  is the reason there, not the arrangement, and the sentence
  says which of the two it is because the caller states whether
  the other axis divides. Grid's cell that already spans the
  pressed axis is the exception (#2707): a grow takes
  `ownMaximum(atBoundary: true)`, a shrink `gridNoOtherTrack`,
  since a Grid row or column is named where a zone is not
  (`GridSpanRefusalTests`).
  Two obligations on that judgement, both learned the same way.
  **Judge it on what the layout DREW, never on a member count**:
  a bsp region too small for one minimum-size window piles them
  and answers to no ratio at all, which a cardinality test
  cannot see, and the extent test cannot either — the pile's
  cascade offsets each copy, so the union outgrows every slot
  and the whole pile reads as a participant. And **a refusal
  that draws nothing is a claim that nobody needed telling**, so
  every `.fail` a resize path returns is either cued or named in
  `ResizeRefusalCensusTests`' register with the reason it stays
  wordless — derived from source, because a hand-listed set of
  arms is exactly what let a fifth silent site survive the
  change that went looking for it. That census reads
  `.fail`-SHAPED refusals only, and the residue is this rule's
  own subject: a path that refuses by returning `.ok()` after a
  write nothing renders is invisible to it, which is the shape
  two of #1258's own sites now have, so `NothingToDivideCueTests`'
  per-site arms are their only net.
  A new writer of this shape states which kind of partition it
  has; `ResizeRefusalTargetingTests` holds the verdicts, one
  per arm, bsp and stack alike.
- **A door running a user's resize retile names the windows it
  sized in `retile(userResized:)`, and the ask's provenance lives
  on `SizeBoundLearner.Ask` (#3809).** On an ask KiwiDesk makes
  itself the ring and the marks follow the window
  ([borders.md](borders.md) ▸ the tick row owns the render), while
  a resize the user drives keeps its leading ring, bounce and
  pill. The set rides `MotionGate.Owed` like `stateChange`, so a
  held CLI resize keeps it, and a later pass re-sending the same
  size keeps the ask the user's (`FollowWindowTests` ▸
  `askProvenance`, `heldPassesUnionUserResized`;
  `FollowWindowWiringTests` ▸ `userResizeLeads`,
  `heldResizeStaysUser`), and an explicit apply's re-send is an
  own ask (`applyAfterResizeFollows`). A held user resize merged
  with an own pass tags both passes' windows, so the ring leads:
  a union, deliberately, never an intersection. A cell plate's
  release pass is KiwiDesk's own motion and names no set. A field
  `Owed` gains reaches its ask, `merged`, the run and the gate's
  release (`OwedReleaseParityTests`). The `resize`
  verb and a drag's settle are the doors
  (`FollowWindowCensusTests` ▸ `doorsNameTheirWindows`); a door
  in another file is review's.
- **A minimum pill says WHOSE floor bound — the configured
  one or the app's — and derives that ONCE** (#1261). The
  remedy differs (a setting can be lowered, an app's own
  minimum cannot), so `.ownMinimum` and `.neighborMinimum`
  carry `appBound`, carried for the SENTENCE — a consumer that
  ACTS on it owes a ruling here first; the builders in
  `KiwiCore+SizeLimitPill` answer it through the one
  `minimumIsAppBound`, from the same `plannedMinSize` every
  clamp measured against — a floor a clamp adds beside the
  setting (the scrolling slot's `ScrollSize.minPoints`) rides
  `raisedBy`, never the verdict — and a call site never hands
  the verdict in, save macOS's statement that a size cannot be set
  (#2994), which `RefusalCueSeamTests` holds by spelling:
  every call site answering by hand is the #1258 shape one
  level down. The anchor's floor is the pair's verdict, since
  the anchor is the window whose floor bound; the learned
  maximum needs none, being only ever the app's. Accepted
  residue: the scrolling writer raises the verdict by the slot
  floor on BOTH domain arms, so a window drawn UNDER 100 pt
  (a `%` slot that small, `min_window_size` under 100) refused
  at an app floor under 100 reads the setting's sentence —
  wrong by name, right by remedy, and not worth a domain case.
  `ResizeRefusalAppBoundTests` builds the fixtures where the two
  terms disagree; the config-floor suites stamp the flag their
  fixtures earn. The trier's neighbour pill names the ANCHOR's
  app, never the trier's (#3067): a builder resolves it at cue time
  through the one `anchorAppName(of:)` and carries it on the
  case, and the renderer never reads state for it
  (`ResizeRefusalAppNameTests`, and the seam suites comparing
  whole refusals).
- **Whether a window is maximized is read through the one
  `StateCoordinator.maximizedWindow(of:)` (#2448)**, never the
  stored `Space.maximized`, which outlives the focus that ended it
  until `retireEndedMaximize` runs; a raw spelling outside the
  register reds `MaximizedReaderCensusTests`, whose `allowed` map
  is the one copy of who may. **KiwiVision's fill (#3064) is the
  verdict's second half, derived in `StateCoordinator+VisionFill`
  and never written to `Space`**: what it asks is
  `StateCoordinator.visionFill`, and a door that changes
  KiwiVision's look calls the one `KiwiCore.refillVision`, as
  `retile()` does at its head; a reader that means the hand
  toggle alone — its press, its retire, its follow — asks
  `handMaximizedWindow(of:)`, and every other reader takes the
  verdict (`KiwiVisionMaximizeTests`). The fill cannot end, so a
  door that ends a hand Maximize states its answer for the fill:
  `resize` and a press of the filled shape refuse through the one
  `refuseVisionFilled` and a mouse resize snaps back through it
  in `handleDragEnd`, while an order write, a mode write,
  `reset_layout_sizing` and a drag that moves proceed and the fill
  follows the focus. A new mouse or gesture path to the
  `writeCapped*` writers owes the same refusal. The fill stands on
  `workspaces.activeSpace` alone, its shape resolved for that
  Space's screen, so a path that changes the active Space and reads
  the shape before its own retile calls
  `refillVision(retiling: false)` first. A check that compares
  where windows land before and after a focus — hover focus's
  #1869 stand-down — judges the copy
  `StateCoordinator.droppingFocusFollowers(on:)` returns, so a
  maximize that follows focus (`maximizeFollowsFocus(on:)`, the
  predicate `focusRetiles` reads too) never stands it down, while
  a hand Maximize that ends on focus still does (#3177,
  `HoverFocusVisionFillTests`, which also holds the copy to the
  predicate); a new maximize kind that follows focus joins both. A float fill
  (#3036) widens both float stand-downs together —
  `maximizedTiled` and `visionFilledWindow` — and
  `retileEndingMaximize`'s spring promise with them. **What it fills is read through
  `StateCoordinator.maximizedShape(of:)`, and the window and its
  shape are ONE value, `Space.maximized: Maximize?` (#3062, #3063)**,
  so an ender's `maximized = nil` clears both and a re-point or a
  re-key moves `.window` alone; never a field of the Maximize kept
  beside it on `Space`. **A following Maximize (#3063) re-points
  in `retireEndedMaximize` alone**, onto the tiled rival the
  verdict names, and only while its window is still tiled; its
  `follows` is stamped at the make and never read from settings
  after, and `focusRetiles` answers true while one stands
  (`MaximizeFollowTests`). A full follow on Monocle is drawn whole
  in `layoutInput` alone (`StateCoordinator.monocleFollowFills`),
  not through `layoutBounds(on:for:)`, whose other readers either end
  the Maximize first (the resize writers) or stand down under it (the
  shelf, the App Bar); a new reader that neither does takes it. A
  whole share is a full Maximize (`MaximizeShape.init`), so "fills
  its screen" is `axis == nil` alone. A press reads the share and
  anchor table through the one `KiwiCore.maximizeShape(from:for:)`,
  for the shape of the screen the fill draws on
  (`maximizeScreenShape(of:)`, `TilingEngine.screen(for:in:)`'s rule),
  so a per-Space layer joins that body rather than a call site. Lay the fill over the ISSUED frames
  alone (`TilingEngine.fillingMaximized` inside
  `visibleFrames(placed: true)`), never the slots, so every slot
  reader keeps the row. **A float's Maximize (#3036) holds a
  return record, `maximizedFloatReturn`, and its frame comes back
  only through the one `payMaximizedFloatReturns`** — the tail of
  `retile()`, or a float verb ending it first through
  `endMaximizeBeforeFloatVerb` — save a pocket put-back, which
  files the frame for its take-out instead; both read it through
  the one `returnFrame(_:of:)` (#3385) — so an ender clears the flag and
  writes no frame of its own; a new verb moving a float's frame
  takes that door ahead of its base read and steps from the frame
  it returns, and an entry asking whether a return is owed asks
  `owedMaximizedFloatReturns()` — both review's, since nothing
  scans for them (`MaximizeFloatTests` drives the verbs that
  exist). The record's presence is part of the verdict: a float's
  Maximize stands only while it holds one and a tile's only while
  it holds none, so a new writer of the record changes what is
  maximized, and which plane one stands on is read through
  `maximizedFloat(of:)`, never re-derived beside it. A Height or
  Width press on a tiled member of a Monocle Space is refused at
  the press (#3090), and a further door writing an axis Maximize
  asks the same `monocleRefuses` (`MaximizeShareSpaceTests` ▸
  `monocleRefusesTiles`, `monocleKeepsFloats`).
  **A write that rearranges a Space ends its
  maximize AT the write** — every order write through the one
  `Space.endMaximize`, the mode write, `resize`,
  `reset_layout_sizing` — so a refused
  verb ends nothing (`MaximizeWindowEndTests` ▸ `refusedSwapKeeps`);
  a new rearranging write calls it the same way, which is review's.
  A Desktop departure keeps ONE copy: `Space.maximized` goes on
  naming the departed window, `retireEndedMaximize` spares it
  through `awaitsMaximizedReturn`, and a close or a minimize ends it
  in its own fold, so every ender reaches a departed maximize too
  (`MaximizeWindowEndTests` ▸ `desktopReturnKeeps`,
  `enderReachesDeparted`). **A traveler's flag sits on the Space it
  renders on, naming no member there (#3035)**: a new writer or
  ender of the flag reaches that Space rather than the window's
  home, the home-keyed close and minimize folds leaving it to the
  retire at the head of `retile()` (`MaximizeStickyWindowTests`).
  **Monocle's "Maximize windows" (#2976) never writes
  `Space.maximized`**: every member's full frame is settled in the
  layout input — gaps through the one `TilingSettings.layoutGaps(for:)`
  inside `context`, bounds from the bars' Hidden reading
  ([bars.md](bars.md)) — so no fill pass and no ender reach it, and a
  focus step stays a raise (#2099); whether chrome steps aside is
  [borders.md](borders.md)'s (`MonocleMaximizeLayoutTests`).

## Tiled or floating

- **A tracked window's "is it presenting" is asked through the
  one `KiwiCore.presents` door (#1788)**, which rules the float
  gate once — a tiled slot a gapless layout sizes to its screen
  is no show. A CANDIDATE frame whose float ruling its caller
  already made (the fit, the gather) takes `coversAsShow`, the
  one composition of the frame verdict with the subrole's
  `mayPresent`, and the raw `covers` / `coversAScreen` stays in
  the verdict's own home; `ScreenCoveringCallerCensusTests` reds
  a new raw caller, and a `mayPresent` or `coversAsShow` read
  outside its census, until it routes or names its reason. The
  subrole is the event loop's, refreshed change-only like the
  fullscreen flag on every recheck and re-read on a cover
  crossing (`PresentingSubroleWiringTests`). A reader of the verdict that
  draws refreshes on the cover CROSSING too, since a move or
  resize may retile nothing (`PresentingReaderTests` ▸
  `crossingRefreshesRingAndMark`); the readers ruled so far are
  the door's docstring. Which window a screen shows in FRONT is
  read through `shelfStandsDown` or its covered half,
  `overlaysStandDown` (#2348, #3061), never off
  the raw `KiwiCore.frontStack` seam, its live default or the
  CGWindowList read beneath it; a new z-order need reads that one
  seam's `FrontWindow` element rather than adding a second
  front-to-back read, and is ruled as a reader there — hover
  focus's hit test at the pointer is one (#1869)
  (`ScreenCoveringCallerCensusTests` ▸
  `frontWindowSeamReadersAreRuled`).
- **A window is tiled or floating, and detection's verdict is
  read through ONE door (#1810).** The float verbs and the bar
  menu's Float/Tile row ask `KiwiCore.tileRefusal(of:)`, never
  `detectionVerdict(for:)` or the detection beside it, and the
  verdict is composed only in `EventLoop.autoFloatVerdict` —
  `TileRefusalSeamTests` holds all three by census, so a new
  reader names itself there. `tileRefusal` lays one state verdict
  ahead of detection: the pocket window answers `.pocket` (#2446),
  a reason detection never composes, so a new STATE reason joins
  it there and never `autoFloatVerdict`. A user-float record never stands on
  a window detection floats, from any door (`userFloated`'s
  fold, the kept record and the reopen memory through the one
  `refloat`, the in-place restore; `TileReturnsToRulesTests`,
  `KeptIntentTests` ▸ `ruleFloatTakesNone`); the argument is
  `docs/design-decisions.md`'s.
  **A Tile over a float rule is a per-window record, never a user
  float (#2975).** Whether a reason refuses a Tile is the one
  `AutoFloatReason.refusesTile`, asked by the verb, the menu row
  (`tileRefused`), `explain_window` and the pocket's unmark, never
  a comparison with `.rule` beside them to decide a refusal; a
  `.rule` comparison decides only whether the record applies. The
  record is `StateCoordinator.tiledOverRule`, keyed by id with its
  pid, and never stands beside a user float: `setFloating` and the
  pocket's writes end it, `refloat` refuses beside it, and
  a new writer of `userFloated` joins `TileRefusalSeamTests`'
  census of them with its answer. A new ender of `floatFrames` ends it through
  `endWindowRecords`, which is review's, since nothing counts the
  enders; a re-key moves it with them. Its one applier is
  `KiwiCore.applyingTileOverRule`, at the head of `handle` ahead of
  the fold, which keeps a re-adoption or a rule's float tiled and
  ends the record on any reason that refuses a Tile — so the event
  loop emits a reason change leaving `.rule` over a record, and the
  #2572 latch keeps the rule's verdict over one, both through
  `EventLoop.tilesOverRule`. A record outlives a rule removed while
  the window stays tiled, so that rule re-added is not obeyed until
  the window closes (the ruling's residue). The in-place capture
  alone carries it, for windows tracked at the replay
  (`WindowSession.tiledOverRule`, key `tiled_over_rule`, a stored
  shape;
  `TileOverRuleCarryTests` ▸ `keyIsPinned`), so a crash re-floats; and
  `TileRefusalSeamTests` holds the predicate's callers and the
  reader's place ahead of the fold.
- **A hand float, a sticky scope and a reach pin are kept by window
  id until the window ENDS, and the app-and-title memory is written
  only there (#3846).** A destroy fold does not know the reason, so
  it parks the window's `KeptIntent` through the one `parkIntent`
  and writes no title memory (`KeptIntentTests` ▸
  `changedTitleKeeps`); the create fold pays it back through
  `restoreIntents`, on a matching pid (▸ `otherPidTakesNothing`).
  File it into `rememberedFloating` / `rememberedSticky` only from
  `fileIntent(of:)`, reached through the two `endWindowRecords`
  doors, which every gone-for-good ender takes: the `.closed`
  verdict, `forgetGoneForGood` and the app's exit (▸ `closeFiles`,
  `awayCloseFiles`, `exitFiles`). Those doors file, so never call
  one as a cleanup. Of namesakes the last to LEAVE wins the sticky
  scope, never the last to end, since an app's exit closes its live
  windows ahead of `.appTerminated` (▸ `exitKeepsTheLiveScope`,
  `leavingOrderDecides`). Keep the record on a returned window with
  nothing parked: it keeps a closed namesake's memory off it, at its
  arrival, at a retitle and at a Tile (▸ `namesakeKeepsItsMemory`,
  `tileLeavesTheNamesake`), so a new reader of the title memory goes
  through `restoreReopenMemory` and a new writer asks `returnedOnce`.
  A window re-shown after a `.closed` verdict is a NEW window here
  too (#1414): its record was filed. A question about an AWAY
  window's sticky scope reads `keepsSticky(_:pid:)`, never the title
  memory (▸ `awayReadsTheRecord`). A new per-window flag the user
  sets by hand that the destroy fold would drop joins
  `KeptIntent.Parked`, and says whether `fileIntent` files it; the
  reach pin is not filed. A test that means a close folds
  `StateCoordinator.close(_:)` or drives `KiwiCore.handle`; a bare
  `.windowDestroyed` is a departure. A window closed while hidden or
  minimized is the accepted residue in
  `docs/accepted-limitations.md`: a change that acts on that close
  ends the record through `endWindowRecords(of:)`. No scan counts
  the title memory's readers and writers or the enders, so a new one
  is review's.
- **A float safety NET asks `EffectiveFloat.applies`, never the
  flag alone** (#1178). `FloatingLayout` assigns no frames, so a
  `.floating` space's members are unmanaged in exactly the way a
  flag-floating window is — the bar clamp asked the flag, and
  those windows got neither a layout frame nor the correction,
  permanently. A net is a correction that places a window
  nothing else will (the clamp, the stash capture, the
  display-crossing re-anchor); a VERB is the user's own ask, and
  **a verb — or a reader that is no verb, a ring or a raise —
  the `EffectiveFloat` docstring does not name as ruled asks the
  flag until it is ruled the same way** — one at a time, that
  docstring being the one roster. The reason a verb
  crosses at all is that a
  floating-mode member has no layout answer to give and a frame
  of its own to change, so refusing it while resizing its
  flag-floating neighbour is a difference with nothing behind it
  (#1184, `FloatingResizeCommandTests`). A native-fullscreen
  focus never reaches the float route — that is the #670
  bullet's `resize` clause (#1298), and a guard inside the float
  branch alone leaves the tiled paths writing. #1286 swept the
  flag's readers (the census is the comment on the issue): the
  float-tier raise crossed — its focus guard and its FLOOR
  alike, since standing down the per-focus arm and leaving the
  switch-time arm a plane of floating-mode members is the
  one-arm trap — while the raise's TARGETS did not (no tiled
  plane to lift over); the unfocused ring asks NEITHER, reaching
  every float by owner ruling; and the Space Bar badge with its
  group-breaking stays on the flag by ruling — it marks the
  exception to a layout, and a floating-mode space has none
  (`FloatingModeRingTests`, `FloatingModeRaiseTests`,
  `SpaceBarBadgeTests`; the argument is
  `docs/design-decisions.md`'s). What the sweep leaves is a
  RULING per reader, and `FloatFlagReaderCensusTests` is the
  census that makes a new bare `.isFloating` read red until it
  is classified — identity, routed, a "tiled member" negation
  the docstring refuses, or ruled to stay, which is where
  `screenHome`'s float stand-down (#1010) went with #1362 (the
  bullet below). Nothing scans for a
  bare-flag NET beyond that count, so a new net still routes
  deliberately. **The mode arm
  names the
  space whose SCREEN the
  correction targets** — the TARGET for a move, the space a drop
  LANDED in, the RENDER space for the traveler re-home whose
  destination is that screen, the active space for a raise on a
  MEMBER, through the one `isEffectiveFloatOnActiveSpace` door
  the drop clamp shares — and a correction whose strips
  are the HOME space's passes nil for a window that is not a
  member there, or a tiled sticky traveler is clamped against a
  screen it is not on. The predicate must be the
  DECISION rather than a decoration beside a hand-spelled
  `.floating` check; `EffectiveFloatTests` holds the algebra and
  the consumer suites — `FloatingModeBarClampTests`,
  `TravelerRehomeConsumerTests`
  — hold the nets, each blind to the algebra by construction. The
  traveler re-home (#1217): `FloatingLayout` draws nothing, so a
  tiled sticky traveler rendering on a floating-mode space of
  ANOTHER display kept the frame its previous space gave it —
  `KiwiCore+TravelerRehome` moves it onto that display from the
  retile, through the one `FloatReanchor.target` and the one
  `GeometryUtils.rect(mostlyContaining:among:)` it shares with
  `screen(containing:)`, from the COMMANDED frame (never the
  in-flight echo), fitted and clamped through the render-space
  arm of the one float region (`floatBounds(on:)`, since the
  home-keyed nets never see a traveler); a
  same-display floating target moves nothing and a tiled target
  keeps the layout's placement (`TravelerRehomeTests`,
  `TravelerRehomeSeamTests`). The frame is transient by ruling:
  the next tiled space on that screen re-tiles the traveler.
- **A corner is never a float's original (#1352).** A parked
  float's capture can be lost while it still sits at the corner
  — a late echo, a relaunch, a profile switch — and the next
  stash then captured the corner as the place it belongs. So
  `stash` refuses to capture a frame that `looksStashed`, and
  `KiwiCore.recoverStrandedFloats` seeds a centred capture for
  an effective float on a shown space that has none, ahead of
  the retile whose restore delivers it — one delivery path, so
  a new way to lose the capture needs no new arm. A consumer
  asking "is this frame parked" takes the ONE instance
  `TilingEngine.looksStashed(_:)` over the `allScreenBounds`
  seam, never a screen enumeration of its own; its lift band
  is derived from `visibilityFloor` and argued in that
  docstring, the one home of the measurement. A window that
  left WITH ITS DESKTOP keeps its capture — the restore sweep
  spares every id the away ledger knows — so it comes back to
  its place, not the middle. And a `captureState` consumer
  takes `sessionSnapshot`, never `state.snapshot()`, which
  writes a parked float's corner into the session file. Held by
  `StashCornerLiftTests`, `FloatStrandRecoveryTests` (the
  decision) and `FloatStrandSeamTests` (every consumer above,
  the `captureState` wirings included). A float with NO
  original — stranded at a corner, or a tracked window replayed
  from a corner record wherever the boot pass or its app left
  it — takes the one `seedWithoutOriginal` door, never a
  placement of its own (#2130, `CrossSessionCornerRecordTests`).
- **A capture the restore has SENT is consumed at its origin;
  the size is never a delivery condition (#2129).** The app may
  refuse the size, and a capture held for it re-sends on every
  retile. A capture not yet sent is delivered only by the whole
  frame, through the one `stashSent` record
  (`StashRefusedSizeTests`). **A refused ORIGIN is sent twice,
  then consumed** where the window answered, with a log line
  naming the window and both origins (#2881): a new restore arm
  counts its answers in that record, never a re-send per retile,
  and a frame at a stash corner (`looksStashed`) is never an
  answer (`StashRefusedSizeTests` ▸ `lostSetRetries`,
  `cornerIsNoAnswer`). While the last send's instant lead (#881)
  stands, the restore neither re-sends nor counts: its answer
  may still be on the way (`StashRefusedSizeTests` ▸
  `lagIsNoAnswer`).
- **Let a float's move inside the echo grace past the drag's
  echo guard only as an answer to a press newer than our last
  write (#1798, #2087).** A move is `late` (after the release,
  or with its release still in flight) or `answersPress` (the
  button still held), each read in `KiwiCore+LateFlick` and each
  asking `pressFollowsOwnWrite`; a new reason for a move to pass
  the guard joins that file, never a flag at a call site. Floats
  only, per the #1798 ruling; the trailing press both late
  gestures share stays the one `recentSinglePress`
  (`FloatFlickHeldTests`, `FloatFlickDropTests`).
- **A space entering floating mode gathers by REACHABILITY
  (#1177), and an entry is a change in what was DRAWN.** A
  floating layout assigns nothing, so the switch inherits the
  last layout's frames — scrolled-out columns, a parked
  monocle pile. `KiwiCore.gatherIntoFloating` seeds EVERY
  member a `QuitGridLayout` target — the exit gather's own
  function and depth, never a second grid — through the stash
  seed once any member is partly or fully outside
  `floatBounds(on:)` OR piled — its frame contained by another
  member's, the monocle stack — and nothing otherwise (owner
  rulings 2026-09-14: the visible members staying put laid the
  gathered ones behind them, and a stack piles the same); the
  pile test is containment, never overlap or z-order, and no
  previous-mode list may enter the decision (`FloatGather` is
  pure and holds the algebra).
  The JUDGMENT takes that correctness bound — a float flush
  with a bare screen edge, where no clamp pushes, is inside —
  while the GRID is laid in `floatGrowBounds(on:)`, the ring
  reserved on every edge, so the clamp has no push left to
  make on a cell flush with a strip (`FloatGatherRegionTests`);
  an UNSHOWN space paints no strips, so its grid meets the bar
  at the activation's clamp, which is the stated residue.
  `SpaceForwardingSeamTests` holds forwarding to one home by
  the Space DROP's spelling, so a copy that moves windows and
  leaves the Space alive is review's. The seed lands AHEAD of
  `recoverStrandedFloats`, which defers to a pending capture,
  so a shown corner pile takes the grid and never a second
  centring (`FloatGatherEntryTests` ▸
  `shownCornerPileTakesTheGrid` holds the order). **Two
  entry seams now exist, and an entry-time effect picks by
  what it READS**: one that reads FRAMES judges
  `drawnSpaceModes`, the mode each space was last drawn in,
  since the frames on screen are that layout's; one that seeds
  STATE (#437's track partition) judges the write in
  `setSpaceMode`; and a replay that re-states modes with no
  pass between settles the drawn ledger rather than arming it
  (`restore` → `settleDrawnSpaceModes`). So a space no pass has
  drawn (the boot's) and a snapshot replay gather nothing, and
  a config reload's reset-and-redeclare gathers nothing for
  the reason that matters — the passes between (Lua's
  `set_mode` retiles per call) leave in-region frames or kept
  captures — while a RE-FILE into a floating space IS an
  entry: a profile switch's partitioning restore and a prune's
  forwarding (#1230) each record the WINDOW they moved at the
  primitive (`refiledWindows`, never at the apply, since the
  Settings-Save deletion prunes with no switch at all), and
  the pass gathers the floating space each one SITS in — never
  a space it merely passed through, which a prune's fallback
  is when the restore moves the window on — so a member's
  frame is the layout's of the Space it came from whatever the
  receiver's own drawn mode was. A forwarding out of a dropped
  Space goes through the ONE `forwardWindows(of:to:)`, which
  the prune and `delete_space` share and which carries the
  record — `SpaceForwardingSeamTests` holds the Space drop to
  that one home, since a hand copy of the step list is how the
  delete verb shipped without it; a re-file primitive of a NEW
  shape records into the same set, and `refiledWindows`' own
  docstring is where the doors ruled OUT (the move verb, the
  away re-file) are named (`FloatGatherRepartitionTests`
  drives the doors, the receiver-only scope and the transit; a
  float parked half-off by hand beside a re-filed window is
  gathered with it, the priced trade). The move verb's entry is
  the float PLACEMENT's instead (#1708): a tiled window a verb
  files into a floating Space is placed, cascaded, inside the one
  `fileMembership`, so a membership route filing beside it owes
  the same placement (`FloatMovePlacementTests`,
  `PendingSpaceSeamTests` ▸ `filingReanchors`). A member's frame
  is the one it WOULD show, `wouldBeFrame`'s four rungs, stated
  there once. And `clampFloatsClearOfBars` judges the frame the
  window WOULD show, through `wouldBeFrame`, never the state
  frame it is leaving: a pending capture, corrected WITH the
  window, or a frame sent and not yet echoed (#3157), since a
  push of the stale frame lands after the delivery and undoes it
  (`FloatClampPendingCaptureTests`, `FloatNeverResizedTests` ▸
  `sweepJudgesTheSentFrame`). A
  NEW writer of the seed states what it seeds, why it is no
  corner and where in the pass it lands, and joins
  `StashSeederCensusTests`' map, which reds an unclassified
  `seedStash(` in Core. Held by `FloatGatherTests` (the
  decision), `FloatGatherEntryTests` (the ledger, the seed, the
  order, the unshown arm), `FloatGatherRegionTests` (the two
  regions and the strip), `FloatGatherRepartitionTests` (the
  re-file arm), `FloatClampPendingCaptureTests` and
  `MaximizeFloatBarReturnTests`.

## Snapshots, restarts and restore

- **A new stored property of `Space`, of `ManagedWindow`, of
  the session value types inside them, or a new WindowID- or
  SpaceID-keyed store on `StateCoordinator`, `TilingEngine` or
  `KiwiCore` answers whether an in-place restart carries it
  (#930).** The in-place snapshot (`StateSnapshot+InPlace`)
  carries the session memory a relaunch otherwise starts fresh,
  because a restart that lays the desk out differently is
  visible after all; it is written by the in-place stop's
  capture ALONE, so a quit, a crash and a wake still start sizing
  fresh, and a boot more than `CrashRecovery.inPlaceSessionBound`
  after the capture drops it. A store that changes what a layout
  draws rides it, or is named with its reason in a register:
  `SnapshotCarryCensusTests` round-trips every field of `Space`
  and `ManagedWindow` — `ScrollRest` leaf by leaf — and
  `SessionRatioCarryTests` every Desktop's `SessionRatios`, the
  older one-entry record adopted on the Desktop shown included; `SnapshotStoreCensusTests` classifies every
  id-keyed store the shared `idContainers` walker reaches,
  `floatFrames` (#1675) and the size-bound learner's ledgers
  named as left behind. A Space's session is adopted AFTER its
  membership: re-filing a window drops its weight.
- **A change that widens the quit gather carries what it
  overwrites through `CrashRecovery.stopCarry` (#1864).** Session
  state the next launch owes back because the gather moved the
  window rides EVERY stop's capture — a quit's, an in-place
  restart's and the logout freeze's kept file — and never a plain
  autosave, so a crash, which moved nothing, still starts it
  fresh — save a debt owed to a window not yet arrived, which
  rides every capture, its float with it (#2008,
  `QuitFloatReturnTests` ▸ `owedFloatRidesACrash`); the stop
  captures BEFORE it gathers
  (`StopCaptureOrderTests`). The hand float is the one carried,
  since the gather places every float (`QuitFloatReturnTests` ▸
  `onlyAStopCarries`), and `SnapshotStoreCensusTests` names such
  a store's `.stop` tier.
- **The in-place payload is a stored cross-version shape
  (#930).** Build N writes the session file and build N+1 reads
  it, so `SpaceSession`, `WindowSession`, `SessionRatios`'
  coding, the per-Desktop `DesktopRatios` record with
  `SpaceSession`'s `desktop_ratios` (#2921,
  `SessionRatioCarryTests`), `ScrollRest`'s and `StickyScope`'s
  raw values are
  stored values in AGENTS.md §5's sense — and so are the held
  record's `StateSnapshot.HeldRecord`, `HeldOrigin` and
  `HeldOrigin.Arrangement` keys, the pocket's `PocketSlot` keys and
  `Phase` raw values (#2446, `PocketEdgeTests` ▸
  `storedKeysArePinned`) and the snapshot's `pockets` list, whose
  decode keeps reading a 4.0.0 file's single `pocket` slot while a
  4.0.0 capture can reach it and drops an unreadable slot alone
  (#2678, `PocketSnapshotCrossingTests`), and the snapshot's own
  `arrangement`, which every snapshot carries (#1646,
  profiles.md), each window record's `app` and `title` — the
  stable key a cross-session match reads (#1385) — and its
  `floating`, the stop-carried hand float (#1864) — and the
  snapshot's `frozenForLogout` mark, and its
  `arrangementRecords` — #1230's record
  per saved profile and per composed Standard, keyed by the
  arrangement and Space name (#1802, #1829,
  `ProfilePartitioningRestartTests` ▸
  `unreadableRecordIsIsolated`), and each Space record's
  `pending` key. Every Space record a capture builds carries
  the windows that Space filed and that have not arrived —
  `pending`, or a held Space's `held.remembered` — through the
  one `StateCoordinator.spaceRecord(of:session:)`, quit and
  in-place stop alike (#2008, `PendingFilingCarryTests`). The
  list's ORDER is the stored slot order, so every writer and
  reader of the `pending` and `held.remembered` shapes keeps it,
  the capture sorting through the one `slotOrder`; the start
  gives each window its place as its slot, and the boot census
  resumes a carried filing it finds up on an away Desktop as the
  departure it was, through the one `resumeCarriedDeparture`, so
  its return is ranked (#2907,
  `PendingSlotCarryTests`, `AwayBootSeedTests` ▸
  `carriedFilingResumes`). Each
  record decodes its
  payload on its own and a payload it cannot read costs only
  itself — sizing starts fresh, the arrangement restores
  (`SnapshotCarryCensusTests` ▸
  `unreadablePayloadKeepsTheArrangement`, and for the stamp
  `HeldSpaceRestartRecordTests` ▸
  `unreadableArrangementCostsOnlyItself`); so a change to these
  shapes may lose one restart's sizing and nothing else, and a
  change that must not owes the old spelling a decode.
- **Any path that makes KiwiDesk relaunch itself announces it
  through the one door, or it gathers (#930).** The in-place
  intent is SENT, never inferred — a stop and a restart reach
  the app as the same SIGTERM — through `announceUpdateRelaunch`
  (Sparkle's relaunch) or `prepare_restart` (`service restart`,
  identity-gated), and only `stop()` consumes it, within its
  bound (`InPlaceRestartTests`, `InPlaceRestartWiringTests`).
- **A snapshot write honours the logout freeze through
  `CrashRecovery.isFrozenForLogout` (#1385).** On the macOS 27.0
  restart measured on 2026-10-07, macOS closed the other apps'
  windows before KiwiDesk's own stop, so a write once
  `NSWorkspace.willPowerOffNotification` has posted saves an
  emptied desk over the last real arrangement; only an announced
  in-place restart outranks it (`LogoutAutosaveFreezeTests` ▸
  `frozenStopKeepsTheAutosave`, `InPlaceRestartTests` ▸
  `inPlaceOutranksLogoutFreeze`). The freeze's own write is the
  second sanctioned exception: macOS quits the apps about 14 s
  before the notice (2026-10-09), so the freeze writes back the
  autosave from before the burst of closes — or the last one
  when there was none — marked `frozenForLogout`
  (`LogoutRollbackTests` ▸ `closesRollBack`, `appExitsRollBack`,
  `onlyTheFreezeMarks`). The burst is read off the departures the
  gone handler classified, a quit app's among them, so a new path that
  removes windows from state reports each departure to
  `CrashRecovery.noteDeparture` with whether it was a close.
- **A snapshot is read only in the login session that wrote it
  (#1385).** A logout without a reboot passes the boot gate
  (#633) and reuses window ids, so a write stamps the session
  through `CrashRecovery`'s `write`, refusing when the session
  is unreadable, and a read goes through its `readGated`, which
  drops a file from another login beside the boot gate; an
  unstamped file is admitted only as an older build's announced
  relaunch (`LoginSessionGateTests` holds the two doors'
  verdicts). A new snapshot file, writer or reader owes the same
  two doors. That is review's, not a guard's: no suite can see a
  third door, and the structure is what keeps one rare —
  `fileURL` and `sessionURL` are private to `CrashRecovery`, so
  any new door is written inside that file, beside the two.
- **A file the id gates refuse never has its ids replayed
  (#1385).** It reaches boot only as `takeCrossSessionCandidate`,
  and only when a logout's freeze wrote it or a plain Quit's
  boot or login began inside `CrashRecovery.quitCrossingBound`
  (#1864, `QuitCrossingTests`) — consumed with the file, so
  once; and it
  is applied only through `CrossSessionMatch` and
  `StateSnapshot.rekeyed`, pairing by bundle id, then title once
  the title pass has run, then rank, its late arrivals paid
  through `remember` and `restoredFrames` like #1362's, its title
  pass re-filing through `fileMembership(restoring: true)`, whose
  callers `CrossSessionSeamTests` lists. A user filing while the
  match is open stamps it
  through the one seam, `addFocusedToSpace` — a drop's
  positional filing takes its `after:` form — so no late phase
  undoes it; a new `workspaces.add(` call site is classified in
  `CrossSessionSeamTests`. The match is pinned to the
  arrangement live at arming, never the snapshot's: a login
  under another arrangement than the logout's — docked, then
  undocked — would otherwise starve both late phases
  (`CrossSessionArrangementTests` ▸ `foreignBootFilesByName`). A
  late phase files exactly as the ordinary restore does:
  membership by name into a Space that exists, never a mode,
  never a new Space; any later arrangement change closes it
  (`CrossSessionRestoreTests` ▸
  `arrangementChangeClosesTheMatch`). An
  in-place file that passes the gates is replayed by id and the
  match never arms beside it (`CrossSessionRestoreTests` ▸
  `sameSessionIsNeverMatched`, `plainQuitCrossesInsideTheBound`,
  `secondLaunchMatchesNothing`, `oldIDNamesNothing`,
  `titlePassRespectsTheUser`). A new reader of a refused file
  owes the same, and a new field of the snapshot's records is
  classified for `rekeyed` (`CrossSessionRekeyParityTests`).
- **A restore pays an untracked window's frame at its arrival
  (#1362).** The replay sets frames on TRACKED windows only; a
  slow app's window adopted later kept the boot scan's tile on
  the main display while its Space, a floating one on the
  other display, assigned nothing. `restore` files
  `state.restoredFrames` for every untracked id `adopt`
  remembered (a corner record is no original there either);
  the create fold consumes it ONCE into
  `AppliedEffects.restoredFrame`, and `payRestoredFrame` seeds
  it — never sets it, since the park that follows would capture
  the tile as the original — so the arrival retile's restore
  delivers it on a shown Space and the park keeps it for the
  activation; a layout frame outranks it on a tiled Space. It
  is id-keyed like `rememberedSpaces` and shares its lifetime
  and its rekey (`WindowRekeyParityTests` counts it). Its second
  writer is `claimCrossSessionArrival`, which files a paired
  arrival's Space and frame the same way before the fold
  (`CrossSessionRestoreTests` ▸ `lateArrivalUntilTheClose`). The
  screen-home stand-down stays on the FLAG by ruling: a
  floating-mode member returning on another display follows
  the screen — the flag travels with the window and survives a
  re-file, while floating-mode membership is the space's and is
  exactly what a re-file changes (`FloatFlagReaderCensusTests`,
  whose `ruledToStay` class is the site's census entry). Held
  by `RestoredFrameDebtTests`.

## Float placement, applies and passes

- **Derive where a float may sit in ONE place** (#1091).
  `KiwiCore.floatBounds` is that derivation — the
  display's visible bounds with every PAINTED strip carved off
  its own edge — and a new consumer takes it rather than
  re-deriving a boundary beside a call site. It carves painted
  chrome rather than routing through `layoutBounds` for the
  reason `LayoutBoundsRoutingTests`' `allowed` map records
  against the float region: an empty bar is suppressed while
  `layoutBounds` still reserves its strip, so routing would bound
  a float out of a region no bar occupies. Fold both strip lists
  — a space shows one bar or two, on any edge — and rely on
  `AppBarGeometry.regionClear` being monotonic rather than on an
  ordering rule.
  Three obligations fall out. **Never resize a float to fit, and
  move one only off a TOP bar** (#3163, owner ruling 2026-11-10):
  a path that corrects a placed float's frame — a net, a drop, a
  re-home — never writes its size. Its one bar correction is
  `floatFrameClampedClearOfBars` (verdict `floatBarPush`), a push
  down clear of a reserved, painted top strip, and no other edge
  moves it; a stranded float with no original is re-centred at its
  own size (`FloatRecovery.centredAtSize`). A new correcting door
  takes one of those two. The region bounds `center_floating`,
  `make_floating`'s derived size and the gather, never a float the
  user placed; `move_floating` and the grow side of `resize`
  reach `floatReachBounds`, the screen less a top strip, as a drag
  does — a step to the bare edge, a grow with the ring held clear.
  A reader of the strips that stop or push a placed float takes
  `floatStoppingStrips`, so the push and the reach never part
  (`FloatVerbReachTests`, `FloatNeverResizedTests`,
  `FloatingModeBarClampTests`, `FloatStrandRecoveryTests` ▸
  `recentresAtOwnSize`). `FloatRegionSeamTests` ▸
  `noFloatFitInCore` bans only the retired names, so a new fit
  spelled otherwise is review's. The argument is
  `docs/design-decisions.md` ▸ *A float is never resized to fit*.
  **A float's aspect lock is
  judged apart from `SizeBoundLearner` (#2973)**, through the one
  `floatAspects` record, which a close, a gone-for-good retire and the
  app's exit end as they end `floatFrames`, so a new such ender takes
  both (`FloatAspectJudgementTests`). And
  **a resize that cannot
  deliver its whole ask owes a cue** — blocked or merely
  TRUNCATED, which is #933's own rule at the other end and was
  missing on the grow side; route it through `cueResizeRefusal`
  like every other (input-and-animation.md's funnel rule), which
  is also what ends a held glide at the wall instead of pilling
  per frame.
  The keyboard resize itself is symmetric with pinned edges, and
  **the pinning binds shrink as well as grow** — pin only on grow
  and grow/shrink stops being reversible at exactly the edge
  people park windows against. `FloatSymmetricResizeTests` holds
  the reversibility table, the both-pinned refusal and the
  accepted contact residue at half a step; the product argument
  is `docs/design-decisions.md`'s.
  **A floating keyboard resize's origin follows the app's answer to
  its size (#2981, `SizeLedWriteTests`, `SizeLedResizeWiringTests`)**:
  its frames reach `TilingEngine.applyFrame` with `sizeLedFrom`, and
  `SizeLedWrite` judges each one on the app's queue. Keep it per
  write: a stored verdict about a window is what that issue's rejected
  branch was (`docs/design-decisions.md` ▸ *A floating keyboard resize
  is symmetric*). A window macOS says cannot be sized is
  reported by that write and kept nowhere; only that statement ends a
  refused ask, never a short answer, which a cell grid or a late app
  also gives, and a report at or below `cuedThrough` draws nothing
  (#2994, `FixedSizeWindowWiringTests`). A report sounds through
  `soundRefusal`'s gate, never a second speaker
  (`RefusalCueSeamTests`).
  A new keyboard path takes `sizeLedFrom`, which is
  review's, since the parameter defaults to nil. A reader asking
  where a press left the window asks `SizeLedWrite.origin` too, as
  the #2973 judge does, not the press's base and target alone.
- An **explicit settings apply must `retile(pass: .apply)`**. The
  engine's "already there" tolerance (±2 pt per edge) absorbs
  AX-echo lag and app-side clamping; un-forced, it swallows a
  small config edit entirely (a 1 pt gap edit visibly did
  nothing). Every retile triggered by an explicit `set_*` from
  Lua/CLI applies — `applyProfileScopedState`, `set_gap_*`,
  `set_min_window_size`, `set_mode`, the whole `layoutCommand`
  dispatch — save that a `space_bar.*`, `app_bar.*` or `kiwishelf.*` write may
  skip the pass, running the one `repaintBarsAndFloatNet` tail
  (the bars, then every strip reader) instead, only while it leaves every layout's
  `TilingSettings.shelfReservation(in:on:pocketAtRest:)` on every
  connected screen — the whole input
  `layoutBounds(from:mode:on:pocketAtRest:)` reads — unchanged (#1524, #1948,
  `BarReserveCoreTests` ▸ `unchangedReservationSkipsTheRetile`).
  Event-driven retiles stay on the `.event` default so
  echo lag can't wobble windows. Profile applies classify
  themselves: see [profiles.md](profiles.md). **A Space or
  Desktop activation takes `retile(pass: .reissue)`, never
  `.apply`** (#1488): an apply is also the probe past
  corroborated bounds (#1055), under which every window is asked
  at its cell and nothing plates (#3808), so a switch that forced
  would flash every plated window open on every return. `.reissue`
  re-issues every LAYOUT frame and probes nothing; a new caller that
  activates a Space and is not an explicit apply takes it, and
  every site that spells either case is pinned with its reason
  in `RetilePassRoutingTests`' `allowed` map — the one copy of
  who chooses what (`SpaceSwitchReissueTests`,
  `RetileBoundSkipTests` ▸ `reissueIssuesTheBound`).
- **Window motion says whose it is (#804 ▸ Ruling).** An entry
  point a KiwiDesk control drives — a Settings action, the quick
  menu, the tour, a bar click, menu row or drop, a window drag, a
  scroll gesture — runs its work inside `withUserMotion`, and a
  new one joins `MotionScopeCensusTests`' map with its reason; a
  hotkey and a hold-glide step read as user motion through their
  own flags, and the CLI/IPC socket stays ambient by ruling. An
  app event the user's own press caused — a removal that lost
  the active Space's focus (a hide or minimize included, never a
  window that left with its Desktop), a window the frontmost app
  opened, inside `LaunchFollowIntent.recentPress()` — is user
  motion through the one `withAppActMotion` at the event retile
  (`MotionScopeCensusTests` ▸ `scopeHasOneHome`), never a
  keypress alone (#2187, `AppActMotionTests` ▸
  `unfocusedCloseWaits`, `backgroundOpenWaits`). A
  new `DeferredTasks.Key` states in `carriesCause` whether its
  body carries its scheduler's cause, late, or runs ambient —
  the switch is exhaustive, so the compiler asks. The scope is
  entered only in `KiwiCore+MotionCause` (the census's one-home
  clause). **Ambient motion and a late user tail wait for the
  hand to rest** — buttons up and the mouse quiet, past the
  patience bound buttons up alone — in the one `MotionGate`,
  asked by `KiwiCore.retile` alone: what waits is the PASS, owed
  and re-run against the state as it then is, never a stored
  frame, so a held pass sends, stamps and asks nothing, and a
  pass that runs carries the debt merged in (so a run may draw
  a stronger pass than its caller spelled; the meter files the
  caller's). A switch the user watches is never held, and every
  `spaceSwitchRetile` caller states `asSwitch`, boot, wake and a
  sweep stating false; a z-order restore waits for an owed pass
  as for an animation. State, bars and rings move at once; the
  pre-render heals ride the pass. An ambient frame written
  outside a layout pass waits by owing the WINDOW through the one
  `oweAmbientWrite`, a `MotionGate.OwedWrite` case carrying no
  frame, paid by `payOwedWrites` ahead of the pass's layout and
  re-derived there, and forgotten by a drag or by any frame written
  under user motion (`MotionGate.frameWritten`) (#2627,
  `DetectedFloatPlacementHoldTests`); a new ambient direct writer
  owes through that door, and one left ungated is a ruling. One is
  ruled: a write no pass can re-derive, the float aspect probe and what
  answers it (#2973), waits out `holdsNow` instead of owing, re-checks
  that the window has not moved before writing, save a read with no
  answer, which restores the probe's frame, and abandons a written
  probe on a button down (`FloatAspectJudgementTests`). The
  snapshot restore owes its tracked-window writes there too, paid
  from the replay's record only while the screens it was owed
  under (#633) and the Space it filed the window in still hold —
  a float's seed rides the held pass instead, so its owe files
  nothing to pay — and a newer replay, a rest, a stop or a discarded
  arrangement voids it (#2626, `RestoreWriteHoldTests`). A new `OwedWrite` case takes
  its place in the declaration order the payer ranks by, and its
  payment says
  whether it wrote, so a write no longer due falls through to the
  next (`MotionGateOwedWriteTests`, `MotionScopeCensusTests` ▸
  `directWritesOweThroughTheDoor`). The
  engine's pass is driven only from that door
  (`MotionScopeCensusTests` ▸ `passesAskTheGate`,
  `MotionGateTests`).
- **A re-issuing pass forces only the parks a departure owes
  (#1508)**, or every switch re-parks every hidden window — the
  per-switch cost `get_work_counters` measures as
  `parks_issued`. A new reason to force a park records it in
  `StashDepartures` rather than passing a Bool beside a call
  site; that ledger owes a departure the next two forcing
  passes, whichever they are, which is what keeps a settle
  re-sending a park a slow app dropped. Every other hidden
  window takes the "already parked" check, and that check asks
  the last frame SENT as well as the state frame, so a window
  whose unanswered ask is not the corner is never read as
  parked — the net for a departure the ledger cannot name (a
  verb's move into a hidden Space, a renumbered held Space). A
  reader of "the last frame we sent" takes
  `TilingEngine.commandedFrame(of:)`, never the instant ledger
  and the animation target spelled in its own order
  (`CommandedFrameSeamTests`), and "at the corner" is read
  through `parked(_:at:)`, which `looksStashed` asks per corner.
  Accepted residue: a self-echo clears the instant target
  whatever frame it carries, so a late echo of an earlier park
  can vouch for a corner the window has left until the next
  pass that moves it (`StashOutgoingOnlyTests`).
- **A resize nobody asked for is corrected on its own event
  (#1358)** — the `.windowResized` arm's outcomes are four and a
  new arm keeps them so: our ask's ECHO goes to the #677 answer
  channel, a LATE echo the ledger explains is left alone, a hand
  GESTURE goes to the drag pipeline, and what is none of those
  (a title-bar zoom, an edge double-click's expand, an app
  re-sizing itself) to `KiwiCore.correctUnsolicitedResize`. That
  door retiles only where the window is off the frame a SHOWN
  space gives it, and asks the owners rather than copying them:
  `calculatedFrames` for a tiled slot (every display's shown
  space, beyond `retileTolerance`), `floatBarPush` — the
  bar sweep's own per-window verdict, one copy for both — for a
  float. It stands down while `defersEventRetiles` holds (#672)
  and past `UnsolicitedResizeMemo`'s bound, since a correction
  wipes the #677 ledger and an app reverting past the echo grace
  would otherwise be corrected forever. The gesture reading
  refuses a press whose `clickCount` is 2 unless `drag.hasGesture`
  already holds that window — asked FIRST, so the verdict does
  not ride the release's main-actor hop — because an edge
  double-click is the one OS resize that looks like a fast
  drag's trailing event from inside; `recordDown` takes the
  count with no default and both monitor arms pass the event's
  (`OwnPressProvenanceSeamTests`). `UnsolicitedResizeTests`
  drives the arm; its echo control asserts on the log, since the
  #677 channel retiles on its own and a frame sink cannot tell
  the two apart; a secondary display's shown space is placed by
  the same frame set and is not pinned, since every fake display
  resolves to the one host screen.

- **A Config Issue derived from live state is re-derived, never
  handed in (#1681, #2544).** `setConfigIssues` owns every kind
  `ConfigIssue.Kind.isDerived` names and recomputes it on each
  publish, so a new live-derived kind joins `isDerived` and its
  source calls `syncDerivedIssues()` wherever it changes — the
  shelf's at `updateBars()`, the shortcut symbols' at every
  keybinding install (`ShortcutMetaCarryTests` ▸
  `issueSurvivesRepublish`, `ShortcutIssueSourceTests` ▸
  `installNamesItsOwnProfile`).

## Cross-layout logic must account for each layout's navigation model

Anything spanning all layouts — focus/swap navigation, overflow
handling, geometric neighbor search — must consider whether a
layout is *geometric* (a neighbor search over calculated slots) or
*array-order* (steps the flat array), and whether it can produce
an *overflow pile* (an `OverlapStack` cascade). The two models
need different handling (#172: exclude pile-mates from the
geometric candidate set vs skip their array indices; the shared
detector is `Navigation.pileMates`).

The authoritative map is the "Layout navigation & overflow models"
table in `docs/design-decisions.md` — a **new layout must add its
row** there.

A new navigation model, or a new caller of one, also threads a
KiwiVision lens's skip; the obligation is
[borders.md](borders.md)'s ▸ "A step KiwiDesk's own navigation
takes".

**A geometric step settles a tie through `navigationTie`
(#2619)**, the one home of "the last step for a focus, never for
a swap, then the first in order, nothing in a Floating Space": a
new caller of `Navigation.neighbor` or `Navigation.beside` hands
it that tie, or states `.none` with its reason as the float tier
does — the argument has no default, so the compiler asks
(`NavigationTieTests`, `NavigationTieCommandTests`,
`NavigationTieEdgeTests`).

**A focus key past its last window answers the focus-wrap setting
through `navigate` (#2493), never a layout's own reading of it.**
`navigate` resolves the mode once and hands an array-order step
only `wraps`, true under This screen alone, so a new array-order
layout wraps its own order on that flag and otherwise returns nil
at its end, a run's hidden windows included; a geometric layout
neither wraps nor crosses screens itself, leaving both to
`focusPastEdge`. A run's step stays `wrap: false`: its wrap is
decided after the geometric target, in `wrapThisScreen` through
`runWrapLanding`, which reaches the run's far end only where that
target lies in the run, so a wrap leaving the run keeps it (#2618,
`FocusWrapRunTests` ▸ `alongTheRunOutOfIt`). A geometric wrap and a hop's landing seed
`Navigation.neighbor` from `ScreenHop.entrySeed`, never a search of
their own, and the screens are tried in `ScreenHop.hopOrder`
(`FocusWrapTests`, `FocusWrapScreensTests`, `ScreenHopOrderTests`).
**A Space step past its screen's last Space answers the same
setting through `stepSpace` alone (#2592)**, read `withinScreen`,
never a reading of its own: it wraps round that screen's order,
never onto another screen, and under Off stops with the bump; a
new Space-step door calls `stepSpace` rather than spelling the
wrap (`SpaceWrapTests` ▸ `wrapsOnTheScreen`, `ScrollSpaceStepTests`
▸ `wrapsAtTheEnds`).
**A keyboard-made Space switch or follow that can move focus onto
another screen — `switchSpace`, `followSwitch`, `handFollowFocus`,
the AX focus follow's landing — hands the pointer over through
`warpForSwitch` (#2548)**, never `focusWindow`'s own warp, hover
focus excepted; a new such door joins them (`ScreenHandoffTests`,
`ScreenHandoffSeamTests` registers the known callers).

## macOS native tabs are one `NSWindow` per tab, coalesced temporally

Finder/Terminal/Ghostty native tabs are separate `NSWindow`s
sharing one on-screen frame, each with its own `CGWindowID`, and
**only the active tab is ever visible to AX** — background tabs
never appear in `kAXWindowsAttribute`, and a fresh id is minted
per switch (#308 probe).

So a tab switch surfaces to reconcile as one window vanishing
while another appears at the same frame; `TabReconciler` coalesces
that pair into a `.windowRekeyed` (id swapped in place — no tree,
one slot per group) instead of a destroy + create. The gate needs
an `AXTabGroup` on **either** side (Ghostty exposes one only at 2+
tabs, so the 1↔2 boundary window has none). Coalescing is
suppressed on the Desktop switch's batched sweep
(`coalesceTabs: false`) — same-app windows across spaces tile to
identical frames and would false-merge.

When editing tracking/reconcile, keep these facts in view: never
assume a window's `CGWindowID` is stable or that every tab is an
AX window.

---

`Commands/**` and `App/**` are in scope because they resolve the
same geometry the layout does (the resize spans, the float region
and the bar strips). The bounds, flat-array and space-id rules
apply there as written; the **pure-function** rule does not —
both are `@MainActor` and legitimately call AppKit. That rule
stays scoped to `Layouts/`.

A new key in the `gap` group owes a look ruling (#1739), as a
bar field does — the obligation is [bars.md](bars.md)'s, and
`LookKeysCensusTests` reds an unruled key.
