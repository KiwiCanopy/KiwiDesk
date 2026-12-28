---
paths:
  - "Sources/KiwiDeskCore/Profiles/MonitorSet.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile+MonitorSets.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+MonitorSet*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+NewScreen*.swift"
  - "Sources/KiwiDeskCore/Profiles/NewScreenSetup.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DefaultSetup.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Claim.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+ScreenOrders.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Matching.swift"
  - "Sources/KiwiDeskCore/Profiles/PositionalDisplays.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Diagnostics.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenVisibilityArgs.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenPinCommands.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileFileCommands.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Default.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDesk/Settings/SettingsModel+Profiles.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SpaceRename.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SessionScreenOrder.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenOrder.swift"
---

# Profiles: monitor sets and screen numbers

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A monitor set has one owner (#1530)

A monitor set belongs to the profile most recently stored or
loaded with it. The obligations:

- **Claim only at the ruled doors.** A save or create of the live
  arrangement (through `saveProfile`'s tail), an explicit load
  (`loadProfile`) and the Profiles page's pick or its verb
  `claim_monitor_set` (`claimMonitorSet`, #4360)
  hand the set over and strip it from every other profile,
  whatever counts it knows (#3644), the
  load and the pick through the one `handOver`, which hands over
  the order the set's holder stored and none of its pins, as a
  create does (#3647, `MonitorSetHandOverTests` ▸
  `pickCarriesNoPins`, `NumberedPinsCreateTests` ▸
  `createTakesTheHeldOrder`); each strip goes through
  `ProfileManager.claim`. Boot, monitor-change matching and a
  Desktop binding's load never claim, because a claim there
  rewrites files the user did not touch — so a new caller of a
  claiming door registers in `MonitorSetClaimSeamTests`' census
  with its reason, and one on those paths is refused. The ruled
  monitor-change exception is `storeDefaultSetup` (#3648): a
  count's default loaded for a screen report
  (`handleScreenChange`: a settled change or a same-count report,
  never an in-between report or a re-choice after an edit) takes
  the
  setup no profile holds, stripping nothing, only at a count the
  profile knows, and stands down
  while `sync.adopting` is raised. The one-time exception is
  `settleSharedSets`, the one-time settle at the
  format crossing and after a restore, which keeps each set with
  the profile `match` already loads for it
  (`MonitorSetSettleTests`); it never runs per boot.
- **A door whose profile landed finishes before it says the claim
  failed (#4072, #4089).** Hold a `ProfileClaimFailed` through
  `KiwiCore.landing`, run the door's whole tail — the apply, last
  used, the pins, the default — and throw it last; name what it
  released (`ProfileLoadFailureTests`). Any other error of a load, a
  pick or a Settings Save
  leaves live, the session's renumber and the draft as they were.
  A GUI surface words the failed claim through `ProfileClaimText`,
  never inside a "… failed" frame (`ProfileActFailureTests`), and
  names only an act that claims the setup again: a Save of a profile
  that is not loaded never does (#4119).
- **Compare a monitor set through `MonitorSet.matches` or
  `sortedKey`, never `monitors ==`**: a set is an order since
  #3647, so a raw compare misses the same screens in another order
  (`MonitorSetMatchSeamTests`, whose header states what it cannot
  see).
- **Cross between a profile's number-keyed pins and the runtime's
  fingerprint-keyed `spacePins` only through the order of the set
  that profile holds for the connected screens** —
  `KiwiCore.screenOrder(for:)`, `liveScreenOrder` for the live one,
  `KiwiCore.runtimePins(of:)` — read a profile's pins on the
  connected screens only through `KiwiCore.arrangement(of:in:)`,
  which supplies the suggestion at a count the profile does not
  know and Later's session arrangement over either (#3644,
  `UnknownSetupSelectionTests`), and decide a base order only at
  `screenOrder(holding:)` (the set that covers the screens, else
  `ScreenOrder.continuing`, else left to right; #3647 ▸ lane 2,
  #3648, `ScreenOrderContinuingTests`), never an order of a
  reader's own,
  and write `Profile.spaceMonitorMap` only through its doors:
  `storePins`, which numbers through the order it is handed, and
  `takePins` and `pin`, whose caller hands numbers already in this
  profile's order — a Settings draft gets them only from
  `screenOrder(holding:)` over that profile's sets, never the live
  one's
  (`NumberedPinsSharedTests`, `StoredDraftScreenOrderTests`).
- **Read a screen number a user types or reads — a screen
  argument, `N#id`, `list_monitors`, `desktop_change` — through
  `KiwiCore.numberedScreens` or its `screen(numbered:)` /
  `screenNumber(of:)`, never `PositionalDisplays`**, which only
  assigns layouts and finds main (the heal leads,
  `ProfileComposition`, the tour, the starter), and never an index
  into the displays list (#3647, `NumberedScreenArgumentTests`).
- **A writer of a screen order hands one covering exactly the
  connected screens** (#3647 ▸ always-numbered ruling, owner
  2026-11-27): every connected screen holds a number, 1 through N,
  and no order leaves one out for a session. A reader may take a
  connected screen's number as present; a nil answer means a screen
  outside the order, never a hole.
- **A session renumber of the connected screens is one override,
  `KiwiCore+SessionScreenOrder`'s (#3647 ▸ lane 2b)**, read by
  `screenOrder(for:)` for the live profile and by `liveScreenOrder`,
  never by `screenOrder(holding:)`, so a stored draft keeps its own
  order. A load or pick whose own profile fails puts it back
  (`handOverConnected`, #4089). Clear it only at an explicit load
  (`.explicit`, ahead of `loadProfile`'s hand-over), a pick of the connected set, a composed
  apply, the #634 reset and a Save that stored it
  (`clearSessionScreenOrder(ifStoredIn:)`); a monitor-change, wake or
  edit re-apply keeps it. A Save stores it through
  `upsert(_:reordering:)` on a held profile and through
  `liveMonitorSet` on a new one, and it is keyed by its profile, so a
  switch to another profile on the same screens never reads it. A
  Save hands it to the profile it adopts (`settleSessionScreenOrder`),
  a rename carries it with its owner and a delete of its owner
  drops it (`SessionScreenOrderTests`). `renumber_screen` sets it
  live, reading the pins under the old order first, so they follow
  their numbers (`ScreenPinCommandTests`).
- **The fit's order sits under that override, chosen only where
  the setup is decided (#3647 ▸ lane 3b).** `fittedScreenOrder` is
  the session's for one profile on one set of screens, read under
  the override by `screenOrder(for:)` and `liveScreenOrder`; choose
  it at an explicit load, at an apply or screen change that holds
  none for its profile and screens, never at a re-apply, a Save, a
  floor or a split edit, and drop it at a composed apply. A Save
  stores the override or the base set, never the fit, and numbers
  its pins in the order they were live under, the fit included
  (`ScreenFitApplyTests` ▸ `reapplyKeepsTheFit`,
  `newProfileStoresFittedNumbers`). Whether a split fits a screen
  is `ScreenSplit.verdict`'s alone, which the placements, the
  Settings picture and greying, the fit search and the
  `set_display_areas` refusal all read, never `effective` beside
  it (`ScreenFitTests`, `ScreenNumberFitTests`).
- **Remove a set from a profile only through
  `ProfileManager.strip`** — a claim's release and
  `forgetMonitorSet` (#3324) — never `Profile.release` beside it
  (`MonitorSetForgetTests`, `MonitorSetDormantTests`). A forget
  that removes a count's last setup also forgets that count's
  arrangement through `Profile.forgetArrangement(count:)`, ahead
  of the edge scope it hands `forgetting:`, both taken per holder
  through the one `KiwiCore.forgetting(_:from:)`, which the forget
  confirm runs on a copy (`StarterRowTests` ▸
  `forgetTakesArrangement`); a claim keeps the
  count dormant with its pins (#3644 ▸ data-model ruling 7,
  `ForgetArrangementTests`).
- **Treat a profile with no set as dormant, never as invalid, and
  a count with no set as known (#3644).** A profile holds setups of
  any counts; a count whose last setup was claimed stays in
  `screen_counts`, written only for counts no setup holds. A
  reader judging "is this profile for these screens" asks
  `knows(count:)` or `screenCounts`, and `isDormant` only for "holds
  no setup at all", never a set's length: `monitorSets.first` and
  `monitorSets[0]` are refused in both trees
  (`ScreenCountReaderCensusTests`, `MonitorSetDormantTests`,
  `MonitorSetHandOverTests`). The argument is
  `docs/design-decisions.md` ▸ *A monitor set belongs to one
  profile*.
- **A stored screen number names its count: `C/N` or `C/N#id`
  (#3644).** Mint one through the order that numbers it
  (`ScreenOrder.key(number:areaID:)`), or `storedKey` for a number
  a user typed, never `ScreenSlotKey(count:…)` beside a reader with
  an order in hand; a typed `N` or `N#id` parses through
  `ScreenSlotKey.typed` alone. A profile's pins are one per count
  (`ScreenPins`), read as one count's view through
  `ScreenOrder.view(of:)` / `runtime(_:)` and written back through
  `storing(view:over:)` or `storing(runtime:over:)`, which keep
  every other count's; replacing them whole is the Space replace's
  `replacePins(with:)` alone (`SlotsOntoCountsMigrationTests`). A
  writer of a profile's Space list drops an unlisted Space's pins
  at every count through `Profile.unpinUnlisted`, or a draft
  holding one count's pins brings a deleted Space back by
  another's, and lists a Space it adds in `spaces`, never by its
  pin alone (`SaveUnpinsUnlistedTests`). A Settings door that
  renames a Space goes through `SettingsModel.renameSpace`, and
  both Save doors hand Core its log, which carries the other
  counts' pins before `unpinUnlisted` (`SpaceRenameCarryTests`,
  `RenameCarriesPinsTests`). A writer adds a setup or a count to a
  profile only behind `knows(count:)` or at one of the three doors
  that admit a count — the New Screen Setup window's Use, a Save
  (#3644) and the Profiles page's pick (#3768) — or where the
  Starter's restore re-admits the counts its file knew (#3754), and
  registers in `MonitorSetClaimSeamTests` ▸
  `upsertCallersAreCensused`, which counts `.admit(count:` beside
  `.upsert(`. A door that admits a count with its arrangement
  stores it through the one `Profile.upsert(_:arrangement:shownIn:)`,
  reading the suggestion before the set lands, and a pick admitting
  a count stores the set ahead of `handOver`, an unheld connected
  one in the order it is shown in, as Use does
  (`MonitorSetClaimNewCountTests`). On a count the profile already
  knows, route Use and Later through the one `admittedArrangement`,
  which takes the arrangement `arrangement(of:in:)` shows,
  renumbered, and refuses any other with `arrangementStored`; route
  Copy… through `storeForNewScreens`, past that refusal (#3644 ▸
  ruling 2026-12-03, `NewScreenSetupKnownCountTests`,
  `MonitorSetClaimSeamTests`). Refuse a Copy…'s arrangement before
  its file is written (`NewScreenSetupKnownCountTests` ▸
  `refusedCopyWritesNothing`), and re-read the pick through
  `restoreSuggestion()` on a refusal the profile's change under the
  open window caused, so a retry can succeed (#3992,
  `NewScreenSetupRefusalTests`). The window sends no arrangement on
  such a count and holds Copy…'s edits apart from Use's
  (`NewScreenSetupKnownCountModelTests`); that it asks
  `newScreenSetupStoresArrangement` rather than `knows(count:)`
  itself is review's.
- **A count's default and its last used are this Mac's, and only a
  deliberate act writes either (#3648).** Both live in
  `machine.json` keyed by `ProfileID`, read and written through
  `ProfileManager+Default` alone (`defaultProfile(count:)`,
  `lastProfile(count:)`), never a flag on a profile, never
  through `GuiConfig`. A default is set by `set_default_profile`,
  the make default control, the Screens page's Default profile row
  or the New Screen Setup window's checkbox;
  no save, delete, claim or settle sets or hands one on. Last used
  is recorded through `KiwiCore.recordLastUsed(named:)` at an
  explicit load, a Profiles page pick and a Save as New alone,
  never in `apply(profile:)`, a screen-change match or a Desktop
  binding's load; a Save, a copy and a stored-profile Save never
  record (owner, 2026-11-27; `PerMacDefaultTests`). Any profile
  may be a default, dormant or not, and a reader of the default
  filters by no `knows(count:)`: at a count its profile does not
  know it loads with the suggestion, so a default outlives its
  arrangement (#3644 ▸ previews ruling 6). A Settings control that
  names a count sets that one, through
  `SettingsModel.setDefaultProfile(_:count:)`, never the
  `set_default_profile` verb, which takes the connected count where
  none is passed and answers a refusal its caller can drop
  (#4088, `MakeDefaultCountTests` ▸ `setsTheNamedCount`). Use sets
  one only through its checkbox. A delete drops its id from both maps
  with no heir. A writer of `machine.json`'s other leaves loads the
  file and overlays them (`GuiConfigStore.save`), or it drops both
  maps.
