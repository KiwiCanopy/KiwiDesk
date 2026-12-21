---
paths:
  - "Sources/KiwiDeskCore/Profiles/Starter*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Starter*.swift"
  - "Sources/KiwiDeskCore/Profiles/StandardProfiles*.swift"
  - "Sources/KiwiDeskCore/Profiles/StandardLayout*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ApplyStandard.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Own.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+StarterSeed.swift"
  - "Sources/KiwiDesk/Settings/Components/Profiles/ProfilesFamilyRows.swift"
---

# Profiles: the starter setup and presets

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## The starter setup is derived, and its tuning is profile-wide

A fresh install's starter profile — identity
`StarterSetup.name`, saved under its `StarterTitle` — is
**chosen from the screens
that are connected** — `ScreenClass` (shape, in points) →
`StarterAllocation` (how many spaces, and which layouts) →
`StarterTuning` (the settings) → `StarterSetup` (assembles). The
argument, and why it superseded #466's five-per-display ladder,
is in `docs/design-decisions.md`. The obligations that fall on a
change here:

- **The tuning is ONE `TilingSettings`: each layout's facet is
  the screen `StarterSetup.hosts` names — its first slot, and for
  Scrolling `scrollingHost` (the widest screen that leads it) —
  the minimum window size the MAIN screen's, and the gaps the
  shipped default on every screen, which clears the default ring
  and keeps Glass a first run's look** (#1662, #1739,
  `StarterTuningTests`, `LookCatalogSeamTests`). The starter
  paints every `ColorPaletteKeys.bundledPaint` path through
  `TilingSettings.wearBundledPaint()`, as Glass does, never
  leaving one Automatic for Glass to change (#3377,
  `ShelfHandleColorTests` ▸ `starterWearsTheAccent`). The shelf depth
  steps down by the MAIN screen's full frame height in
  `StarterSetup.settings(sizes:)` alone, never in the shape
  tuning every preset shares (#1952, `StarterCompactShelfTests`
  ▸ `presetsKeepTheDefault`). `StarterSetup.settings(sizes:)`
  hands `StarterTuning.settings(mainShape:hosts:)` the hosts from
  `StarterSetup.hosts`, derived from the one walk; take that
  door, never a bare `StarterTuning` call with hand-made hosts.
  Do not grow it into a per-display config — the output is one
  value behind every setting the Settings window shows.
- **The starter's per-space overrides are Scrolling DIRECTION
  alone** (`StarterSetup.scrollingOverrides`, one orientation
  home in `StarterTuning.scrollingOrientation(for:)`); adding any
  other per-space override to the starter is a ruling, not a
  tweak (`StarterShapeTests` ▸ `onlyDirectionOverrides`).
- **The starter's identity is `StarterSetup.name`; its title is
  `StarterTitle`.** Held spaces, `currentStandard` and the
  monitor-change rescale key on the name, so a shape-derived
  string never replaces it: `applyStandard` saves the starter
  under its title and the profile carries `isStarterSetup`, and
  a reader asking what the live setup is titled takes
  `liveStarterTitle()`, one asking about the resolving Standard
  alone `currentStandardTitle` — adoption state, never the file
  (`StarterShapeTests`, `StarterRescaleTests`).
- **A user save never writes the Starter; a one-click live change
  does (#3644 ▸ newcomers ruling 5, as amended 2026-12-01).** The
  save doors refuse through the one `refuseStarterSave` —
  `persistProfile` (the Settings Save, KiwiHub's Save as New, and
  `save_profile` from the CLI, Lua and MCP) and `overwriteProfile`
  (the stored-profile Save, overwrite) — and the GUI turns the
  refusal into Save as New Profile…. Every one-click live change
  persists in the Starter's file like any profile's: Keep, Keep
  All and Keep in Profile (`keepLayouts`, `keep(paths:)`), a Space
  added or removed, the bar's Glyphs per Space and shelf rows, a
  wallpaper attach and the tour's Spaces step
  (`writeThroughLiveProfile`), keeping the `isStarterSetup` stamp
  (the Keep doors: `StarterKeepTests`). So do the writers that are
  no save: `applyStandard` (the seed and the tour), the restore
  (`restoreStarter`, #3754), a claim, a
  strip or a settle of its sets, the shared look's re-stamps, a
  checklist or `shortcut.*` reach through `saveRuleReach`, and
  `saveLookReach`. A door that commits a whole draft or the whole
  live desk under a profile's name is a save and calls
  `refuseStarterSave`; a door that writes the one change the user
  just made is a live change and writes. A new door that writes a
  profile joins one of the two lists in this bullet, which is the
  register; nothing scans for one. Never refuse or rewrite a hand
  edit of the Starter's file outside Reset All and Restore Starter
  (#3754), and count a profile file that fails to decode as the
  user's own (`ProfileManager.hasOwnProfile`). A Save as New while the
  Starter is loaded starts from `starterTemplate`, so the Starter's
  own rules go with it, and Settings re-pins its rule reach — the
  page's picks and a staged look switch with it — to the new
  profile before the rule half, over a snapshot that leaves the
  Starter out (`ruleReachSnapshot(leavingOut:)`), since a reach
  ties every profile holding the same rule.
  `buildProfile` takes `isStarterSetup` from its caller: true only
  where `materializeStandard` builds the Starter's layout — its
  apply (the seed, the tour) and its restore (#3754). A profile
  of the user's own
  is one with the flag false, read through
  `ProfileManager.hasOwnProfile`, which the
  newcomer gate reads — `boundAsk` directly, and a change no
  profile answers through the one `askedPreselection(count:)`,
  which `handleMonitorChange` and the Which profile loads verdict
  both take, never `hasOwnProfile` beside `preselectedProfile`
  (`StarterRowTests` ▸ `newcomerVerdict`, `suggestedVerdict`) —
  and Settings through `ProfileSummary.isBuiltIn`, set at its one
  construction point (`StarterSaveRefusalTests`, `StarterKeepTests`,
  `StarterNewcomerAskTests`, `StarterSaveAsNewTests`). Whether a
  Settings draft on the Starter is profile-owned asks Core's
  `RuleReachSnapshot.writesAnyProfile` for its rule reach, never
  the GUI's reach row count, since a new rule's row writes no
  profile when its reach lands in `gui.json` alone (#3785,
  `StarterSaveAsNewTests` ▸ `allProfilesRuleSavesPlainly`,
  `ruleReachingOtherSavesAsNew`). The argument
  is `docs/design-decisions.md`'s #485 entry and its #3644
  amendments.
- **The Starter's restore rewrites the one file it is handed in
  place, and loads it (#3754).** `restoreStarter(named:)` refuses
  any file not stamped `isStarterSetup`, and rebuilds through the
  apply-and-save body a preset's apply takes
  (`materializeStandard`), under the same name, so the write door
  keeps its id and Desktop bindings, this Mac's default and last
  used keep naming it; it is an explicit load, claiming the
  connected setup and recording last used. Forget in order: the
  Starter Standard's session before the apply, whose switch would
  put windows back by it; the old file's app-wide capture after the
  apply and before the save, whose adoption would end an owed
  crossing with it; the profile's own session after the save,
  since the apply files it — each session through the delete's
  `forgetArrangementSession`. A held Space of the old file keeps
  its windows and goes home into the restored Starter as for any
  return. Never rewrite every Starter file: each is its own id
  (`StarterRestoreTests`, `StarterRestoreWiringTests`). The argument is
  `docs/design-decisions.md`'s #485 entry and its #3754 amendment.
- **Only the Profiles page and KiwiHub's Profile line split the
  Starter from the user's own (#3644 ▸ Profiles page split
  ruling 4).** The page partitions through
  `ProfilesFamilyRows.ownProfiles` and `starterRow`, and KiwiHub
  through `ProfileManager.profileSplit` and `starterRow`, which
  picks the one Starter file that stands for every one: a reader
  of "the user's own" takes those, never a filter of its own,
  and the New Screen Setup window, New screens, the per-count
  default picker and the Desktop bindings keep listing every
  profile (`StarterRowTests`, `ProfilesPageSplitTests`).
- **Which entry point a call site takes is a rule, not a
  preference.** `StandardProfiles.workflows` is the
  hardware-agnostic list; `all(sizes:)` / `layouts(for:sizes:)`
  are the live catalog, and the ONE `Starter` they carry is
  derived from those screens; `standard(for:)` is the silent
  monitor-change fallback and reads `workflows` alone, so it
  needs no screens and stays answerable anywhere. A string
  lookup takes `workflows` — asking the live catalog builds a
  whole setup to read a name.
  (`StarterSetupSeedTests` pins which face carries the Starter.)
- **A preset's settings are merged ONCE (#1663).** A preset
  carries a sparse `PresetTuning` — the leaves it chose on
  purpose — and `StandardLayout.settings(sizes:)` lays it over
  the shape tuning `StarterSetup.presetSettings(slots:sizes:)`
  derives from the preset's OWN plan, each layout's host the
  screen its first space sits on, Scrolling included — the
  starter's widest-lead rule stays the starter's, and the host
  rule is chosen by that entry, never by its caller.
  Read a layout's settings through that one function, never its
  `tuning`, and reach `StarterTuning.settings` only through
  `StarterSetup` (`PresetShapeTuningSeamTests`,
  `PresetShapeTuningTests`). A leaf joins `PresetTuning` only
  when a preset sets it on purpose; a value equal to the
  tuning's base is not a choice.
- **A preset plans its screens widest first; the starter keeps
  its own walk (#3294).** A preset with `slotsByWidth` orders its
  slots through `StandardLayout.slotOrder(widths:)`, which takes
  the starter's `fillOrder` tie-break rather than a second one,
  and its settings stay the MAIN screen's for the minimum window
  size and main shape, however the slots fall. Whether a layout
  can be applied on a screen count is `plans(forScreens:)`, which
  the apply and the tour's picture both ask (`PresetFamilyTests`
  ▸ `widestTakesTheBigSlot`, `TourStartReplaceTests` ▸
  `fiveScreensStart`).
- **A Space with no pin follows the main screen (#3805, re-ruling
  #3294).** `SpacePlacement.resolve` is a pin, else main; give it no
  third rung, and no Main list beside the pins — "no pin" IS the
  Main role. A Space an act makes is pinned where it was made, a
  Space a load declares is not: create one through the one
  `placeNewSpace(_:origin:)`, which every act door — the bar's New
  Space, `create_space`, a focus or move to an undeclared id — calls
  with `.act`, and which reads `configLoading` to make a call from
  `init.lua`'s run a `.declaration` (`SpaceCreationOriginTests`). An
  act door reads its area before it files, and every other filing —
  gather, a drop, a rider, a restore, `set_mode` or a Desktop move
  naming a new id — declares. `actPlacement` is the rule's one home,
  which `landingDisplay` reads too, so a gate names the screen the
  Space lands on. The #1994 net in
  [profiles-screens.md](profiles-screens.md) keeps placing what no door
  pinned, on main.
- **An unlisted mode in a sparse preset follows the screen.**
  `StandardLayout.mode(of:on:)` answers a space the map does not
  declare with that screen's best layout, `ScreenClass.layouts`'
  first — the starter's order, Stack first on the ultrawides
  (#1663) — never a fixed `bsp`, the layout `ScreenClass` rules
  out on a laptop, which owns that threshold. Pass `nil` only
  where the hardware genuinely is not knowable, and the historic
  `bsp` stands there;
  a caller that CAN know and passes nil makes the preview and the
  apply disagree. `SparseModeFallbackTests` holds both arms.
- **Beside an ultrawide, Scrolling lives on the ultrawides
  alone** (#1662): with an ultrawide among several screens,
  `StarterAllocation.ultrawideModes` replaces the ladder's walk
  on the ladder's budget — every other screen of two or more
  Spaces leads Monocle and ends in its own Floating space, a
  third Space taking `ruledLayout(for:)`. From `wideDeskScreens`
  the two Spaces go to the widest ULTRAWIDE (`deskShares`'
  `widest`), and a one-Space non-ultrawide takes Monocle where
  its single-Space order reaches Scrolling (`fillSingleSpaces`'
  `besideUltrawide`, #3294). That walk owns its own lead and its
  Floating; the ladder's lead is `lead(_:of:)` below and its one
  Floating `floatingHost`. A change to either
  rule names the allocation it binds — a new lead or Floating
  rule in one is not in the other
  (`StarterUltrawideAllocationTests`).
- **A screen's FIRST space is the lead, and the lead may
  repeat.** On the ladder, `StarterAllocation.lead(_:of:)`
  decides it for every screen holding two or more Spaces before
  the screen's own list is read — Scrolling everywhere but the
  narrowest screen, which leads Monocle — so it is appended
  WITHOUT consulting `used` and joins it afterwards. A screen
  holding ONE Space is not led: both walks fill it last through
  `StarterAllocation.singleSpaceLayout(for:placed:)`, its shape's
  single-Space order against everything already placed (#3294,
  `StarterSingleSpaceTests`); route a one-Space screen anywhere
  else and a big desk opens three screens alike. A change
  that folds the lead back into the ordinary fill silently
  restores best-first opening, and a change that makes the
  no-repeat rule absolute breaks the lead; `StarterLeadTests`
  holds both, including the tie-break that keeps a main screen
  beside an identical twin on Scrolling. Read "smallest" off
  `fillOrder`'s far end rather than sorting again — a second
  ordering is a second tie-break to disagree with.
- **`StarterSetup.slots` is the one walk.** Space numbering, the
  mode map and the screen pins all derive from it; a second walk
  is how a space takes its mode from one screen and its pin from
  another (`StarterSetupSeedTests`).
- **The share arithmetic is proportional, not merely summing.**
  Both walks take their shares from
  `StarterAllocation.deskShares`: below `wideDeskScreens` it is
  `shares`, which must keep equal screens within one of each
  other and never let a narrower screen out-rank a wider one —
  both are invisible to a sum-and-clamp assertion, and both
  shipped; from `wideDeskScreens` it is one Space a screen and
  the remainder on the widest (#3294, `StarterAllocationTests`).
