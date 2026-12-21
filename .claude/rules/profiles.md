---
paths:
  - "Sources/KiwiDeskCore/Profiles/**"
  - "Sources/KiwiDeskCore/Config/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppWide*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketVisibilityCrossing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookDrawing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookWallpaper*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPaint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TourWallpaper.swift"
  # Commands/ is listed by file, each under the clauses that bind
  # it (#3983); a new or changed verb reaches this file through
  # core-boundaries.md's command bullets.
  # Verb names: the ownership scan, retired verbs, stored calls.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Commands.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference+Retired.swift"
  # A sparse override of a global behavior setting.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusWrap.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ModeCycle.swift"
  # App-wide values: a verb passes `persisting: false`.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KiwiHub.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SettingsCommands.swift"
  - "Sources/KiwiDeskCore/Commands/ModeCycleCue.swift"
  - "Sources/KiwiDeskCore/Commands/SpaceSwitchCue.swift"
  # The change report, keep and revert, and the store latches.
  - "Sources/KiwiDeskCore/Commands/ChangeReport.swift"
  - "Sources/KiwiDeskCore/Commands/KeepJudge*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AppRuleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ChangeReport.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ConfigStatus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+GetSettings.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Keep*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Revert*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+UnsavedLive.swift"
  # Looks, shortcut rows and lineups.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Shortcut*.swift"
  - "Sources/KiwiDeskCore/Commands/SequenceKeyEdit.swift"
  - "Sources/KiwiDeskCore/Commands/ShortcutCall.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Lineup*.swift"
  - "Sources/KiwiDeskCore/Commands/LineupReading.swift"
  # Screen numbers, pins, area splits and calls held for a screen.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Diagnostics.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenVisibilityArgs.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands.swift"
  # Making, ending, placing and showing a Space.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveAway.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayFocus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+MoveWindow.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDeclaredIn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TrackedMoveVerdict.swift"
  # Desktop numbers, keys and the one snapshot.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRoute.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
---

# Profiles & config ownership

Canonical for this subsystem (AGENTS.md §5 indexes it).

Contents — one line per `##` section; a new section adds its line:

- Profiles own tiling, plus sparse behavior overrides
- The seeded keymap has two bases, plus one key
- A navigation action holds one chord per layer (#1797, #1807)
- The starter setup is derived, and its tuning is profile-wide
- A Desktop is keyed by its stamp, never by its number (#1147)
- A Desktop binding is a per-count, per-scope LIST, judged at the gate
  (#1436, #1609)
- A binding names its profile by id (#2324 ruling 11)
- The active Desktop is the MAIN display's (#888)
- API shape
- Whose arrangement is live (#1249)
- A file a newer build wrote is never overwritten (#2325)
- A corrupt file is overwritten after a copy (#2324 ruling 13)
- A new file in the config directory answers the backup question
- A screen is never left with zero spaces (#1175)
- A Space is never left without a screen (#1994)
- A hand move holds through a door that changes no screen (#3578)
- A screen-count change settles before it chooses (#1612)
- A switch holds what it does not name (#1507, #1790)
- A Space made on the fly is temporary (#1790)
- A change report reads one judgement (#1685)
- Resolve before layout, and merge per-field first
- A monitor set has one owner (#1530)
- The two profile writes mean different things (#1179)
- Applies force or don't, explicitly
- A merge or split of screen areas reaches every area key (#3517)
- Vocabulary

## Profiles own tiling, plus sparse behavior overrides

A profile serializes **tiling state** — that belongs *inside*
`TilingSettings` so it rides the config split for free (see
`gap.override`).

Beyond tiling, a profile may carry a **sparse override of a global
_behavior_ setting** — one that shapes how the workspace behaves
*while the profile is active*: keybindings (`Profile.layers`),
app→space rules (`Profile.appRules`), float rules
(`Profile.floatRules`) and ignore rules (`Profile.ignoreRules`).
`Profile`'s `…Override?`-typed properties are the register of
which families exist — the test for a new one is the *rule*
below, not membership of this list.
Global bases come from the active config owner (`gui.json` or
`init.lua`); the profile layer resolves over either owner.
Window-rule families resolve independently, with effective ignore
remaining the hard management gate.

It may **never** override a setting that *routes or selects* the
profile itself (`profile_bindings`, the native-Space→profile map)
or that lives outside config ownership (the GUI language pref,
which persists in `UserDefaults`) — a profile that could rewrite
what selects it is a self-reference hazard.

Every override is the base overlaid with a sparse diff (absent =
inherit; an explicit tombstone expresses removal), never a second
home for the setting. Add each one deliberately, guarded by a
round-trip + resolve parity test. App→space uses a value-map
override; float and ignore share the generic list-rule primitive
because two real clients now remove drift — see
[parity-tests.md](parity-tests.md).

## The seeded keymap has two bases, plus one key

- **Seed a HELD verb on `⌥⌘` and a PRESSED verb on the `⌃⌥`
  ladder — never the reverse (#1075/#1094) — save the ONE ruled
  exception, the Space history pair on `⌥⌘Tab` / `⌥⌘⇧Tab`
  (#1655), which stays pinned to `Tab`.** Size is the one verb a
  user holds, so it is the only held thing on `⌥⌘`, and no other
  pressed verb joins the history pair there — a second key is a
  ruling of its own, argued in `docs/design-decisions.md` ▸ "One
  pressed exception rides `⌥⌘`". Every other pressed verb off
  the ladder — the toggles, the layout cycle, app chrome — stays on
  the base tier as a mnemonic letter, save the Pocket's list on
  `⌃⌥⌘P` (#2974), the one letter on `⌃⌥⌘`, and the window
  switcher's last-app opener on `⌥⇥` (#3135, owner 2026-11-09),
  which no base moves, a further one being a ruling of its own.
  Setup's answer alone may move that row to ⌘⇥, in place, through
  `KiwiCore.moveSwitcher(to:)`, and ⌘⇥ is never seeded (#3952,
  `SwitcherChordTests`). Restore Defaults must keep that row on ⌘⇥
  while no other action holds the chord, and put it back on ⌥⇥
  otherwise (#4096): a reader of the restore's seed, another
  profile's own seed included, takes the page's one resolved chord
  (`SettingsModel.restoredSwitcherChord`), never ⌥⇥ beside it and
  never a stored copy of setup's answer
  (`RestoreSwitcherChordTests`)
  (`WindowSwitcherLastAppSeedTests`, `SizeLayerSeedTests` ▸
  `sizeLayerCarriesOnlySize`, `DefaultKeybindingsTests`,
  `LayoutCycleSeedTests`).
- **A default row seeds on a key-code POSITION, save the undo pair,
  which seeds on the key that types Z on the active layout (#3599,
  owner 2026-11-24).** Every writer of a default row and every
  reader comparing a layer with the seed passes
  `KiwiCore.layoutUndoKey` as `undoKey:` (`UndoKeySeedCensusTests`
  holds the calls), and the free check falls back to `z` through
  the one `freeUndoKey` (`LayoutUndoKeySeedTests`,
  `RestoreUndoKeyTests`). A further row placed by letter is a
  ruling of its own; the argument is `docs/design-decisions.md` ▸
  *Layout undo validates instead of hooking*.
- **App chrome is seeded from the ONE `appChromeRows`, and
  every site that authors a layer takes it (#602/#1381).** The
  base seed and a GUI-created layer are two authoring sites, and
  a hand-listed chrome row beside either is how the second
  chrome row landed in the base layer alone. A GUI site
  constructing a `KeyLayer(` either takes the seam or is ruled
  out with its reason in `LayerChromeSeedTests`' `allowed` map,
  which is the one copy of who may; the seed reaches an
  EXISTING install only through Shortcuts ▸ Restore Defaults…
  (#1096), and prose naming a chrome chord says so.
- **Never spend `⇧` on anything but "act on the window" — or,
  off a positional key, on a RELATED variant of its unshifted
  twin (#1655, #2675).** It qualifies a positional row; on a
  letter it never changes the subject or the scope: `⌃⌥⇧S` did, a
  broader sticky scope, and it was the one chord in the seed a
  user who had learned the ladder read wrong (#1094,
  `DefaultKeybindingLadderTests` ▸ `shiftNeverQualifiesALetter`).
  A related variant reverses the twin, as `⇧Tab` does everywhere
  on macOS — the layout cycle's `⌃⌥⇧C` (#453) — or is a closely
  related act on the twin's own subject — `⌃⌥⇧P` marks the window
  `⌃⌥P` pockets (owner, 2026-10-27). Each pair joins that suite's
  `relatedVariants` register with its reason, as a ruling. On the
  ladder `⇧` acts on the window on an arrow (swap) and on a digit
  (send it to a Space), and `⌘` steps the Spaces on an arrow and
  sends-and-follows on a digit, which is #1655's re-ruling of #1176; the tier an arrow
  may ride, and the twin a `⇧` variant needs, are derived per
  row rather than restated (`DefaultKeybindingLadderTests` ▸
  `arrowsRideTheirOwnTiers`, `shiftIsARelatedVariant`). The
  ergonomics rulings and the collision measure behind them are
  `docs/design-decisions.md`'s. Which letter each sticky scope
  takes, why the screen-scoped one is named for a mark rather
  than a label, and why `D` was refused, are argued in
  `docs/design-decisions.md` ▸ "Size is not a positional verb" —
  do not restate them here or in the seed's docstring.
- **The Desktop tier, `⌃⌥⇧⌘` + digit → Go to Desktop, is the one
  other sense of `⇧`, and it lifts the ladder to macOS's Desktops
  (owner ruling 2026-10-10).** A Desktop row the seed adds goes
  through `topUpDesktopShortcuts`, which advances the setup's
  offer only once its rows landed — a writer that adds them beside
  it re-offers a row the user deleted — and a writer that discards
  `gui.json` clears the session's copy and this Mac's pre-#2324
  marks with it (`DesktopShortcutTopUpTests`,
  `DesktopShortcutSeamTests`). The offer — the Desktop and the
  generation marks — is `GuiConfig.shortcutOffer`, so it travels
  with the setup and a Mac sharing it never re-adds a deleted row;
  `GuiConfigStore.save` merges it upward, so no writer lowers it
  (#2324, `ShortcutOfferTests`). Moving a window to a Desktop stays
  an offer (#1125), and a further `⇧`-lifted tier is a ruling of
  its own.
- **Every writer of a default row writes it on the stored
  `GuiConfig.shortcutBase` (#2460)**, through the one
  `ShortcutBase.rebased`: the first-run seed, the top-ups (Space
  digits, Desktop rows, generations), Restore Defaults, and a
  top-up row adopted into a draft that staged a base change. The
  producers take the base as a required argument
  (`DefaultKeybindings.bindings`, `desktopRow`, the top-ups), so a
  new writer cannot leave it out by default. Never a guess from the
  rows a layer holds — three sources deciding where a new row went
  is what split a moved ladder at the next Space. A writer of the
  base moves the rows in the same draft write, and a path that
  drops the draft's rows drops the base with them
  (`ShortcutBaseTests`, `ShortcutBaseSwitchTests`,
  `ShortcutBaseSwitchModelTests`, `ShortcutBaseDraftTests`). A
  writer that moves a row between the bases takes
  `ShortcutBase.moved`, never a mapping beside it, and a narration
  of the draft's layers while the base changed reads the switch's
  rows through `ShortcutBaseSwitch` — replayed on the old side, or
  `explains` for a reach row — so they stay its one change
  (`ShortcutBaseReachTests`). A draft that switches the base moves
  the shared rows and every profile's override after them through
  the one `RuleReachSnapshot.moveShortcutBase` the layer pass lays
  ahead of the row encode — the draft's rows and the shared ones
  through the one `ShortcutBaseSwitch.move` — or a row a profile
  left out comes back there; a writer of the base outside the draft
  owes the same pass
  (`ShortcutBaseReachTests` ▸ `leftOutRowMovesWithItsTombstone`,
  `KeyLayerOverrideFollowTests`). The Desktop tier's `✦⌥` + digit is
  argued in `docs/design-decisions.md` ▸ *One switch puts
  KiwiDesk's shortcuts on `⌃⌥` or on `✦`* (`ShortcutBaseTests` ▸
  `desktopTier`).
- **A Restore Defaults over a reach family stages its reach on the
  draft through `SettingsModel.stageRestore` (#3248)**, never
  leaving it to the encoder's default reach and its match-only
  `.everywhere` removal, which resets a profile that happens to
  match unasked. It asks only while `RuleReachTable.profilesAway`
  names another profile, and "every profile" shares only the seed
  rows every profile's own seed agrees on, so a row a profile's own
  Spaces or resize step spell stays its own (`RestoreReachTests`,
  `RestoreReachShortcutTests`).
- **A default row added after the first-run seed joins the next
  generation (#2211).** Bump `DefaultKeybindings.newestGeneration`
  and list the row in `rows(ofGeneration:)`, beside adding it to
  the seed, so an existing install gets it once through
  `topUpGenerationShortcuts` — added only where its action is
  unbound and its chord free, never moving a binding — while a
  fresh seed already carries it (`DefaultShortcutGenerationTests`
  ▸ `seedCarriesEveryGeneration`). A seed action outside the
  frozen 2.2.0 baseline and every generation reds
  `DefaultShortcutGenerationTests` ▸ `everySeedRowHasAGeneration`;
  move a row into that baseline only by ruling. The row lands on
  the shortcut base above, its chord judged free as registered
  (`ResetSizesSeedTests` ▸ `movedLayerGetsHyper`,
  `bareRHoldsHyperR`).
- **A gesture seed reaches every install that never touched its
  key (#1873, #3199)**: the stored `gesture` map is sparse over
  `GestureSeeds.seeds` in code, so a seed added later needs no
  generation, and CHANGING a shipped seed changes it for everyone
  who kept it — a ruling, never a tidy-up. The default rows and
  Restore Defaults read that one list, never a hand copy. A Lua
  seed runs the Shortcuts catalogue's own Lua, judged against the
  GUI's catalogue since a gesture-only verb has no keyboard default
  (`TrackpadSeedCatalogueTests` ▸ `seedsAreCatalogueRows`).
  **A reader of the seeds takes them on the stored shortcut base
  and the layer (#3444, #3535)**: `GestureSeeds.seeds(on:layer:)`
  or a `GestureSeedScope`, both required down every resolve, never
  the `⌃⌥` table read bare, so a seed lands on `✦` for a Hyper user
  as a keyboard default does and a layer other than `default` lies
  over none (`LayerGestureResolveTests`).
  The switch renames the stored gesture keys through the one
  `GestureBaseSwitch.move` — the draft's maps, layer by layer, in
  `ShortcutBaseSwitch.apply`, the shared maps and every profile's
  override (`GestureMap.following`) in
  `RuleReachSnapshot.moveGestureBase`, which the layer pass lays
  beside `moveShortcutBase` — and the rows it leaves on `⌃⌥` are
  `GestureBaseSwitch.kept`'s, never a GUI rule beside it
  (`GestureBaseSwitchTests`, `ShortcutBaseGestureTests`).
- **The gesture maps are per keybinding layer (#3535).** Mint and
  parse a gesture reach key through `LayerGestureKey` alone: a bare
  `GestureKey(spelling:` reads `default`'s rows and silently drops
  every other layer's. The parse is guarded
  (`GestureKeySpellingDoorTests`); a mint is review's. Every layer
  edit — rename, delete, revert, a profile leaving the layer —
  carries the layer's gesture maps in the draft
  (`LayerGestures.renaming` / `removing`) and in the layer pass
  (`RuleReachSnapshot.renameGestureLayers` / `dropGestureLayer`),
  never one half. A gesture pick on a layer other than `default`
  names only the layer's holders, as a key row's does
  (`LayerGesturePicks.keep` / `scoped`, beside `LayerRowPicks`'s)
  (`LayerPassGestureTests`, `ShortcutsLayerStripTests`).
- **Check a new `⌥⌘` default against `SystemShortcuts.map`, never
  against prose — and do not stop there.** That base is free only
  where the register says so: the first draft of this layer took
  `⌥⌘8`, which is macOS's Zoom toggle. But the register models
  macOS's OWN chords, so it is blind to app menus, which is where
  most real collisions live — `⌥⌘`+digit came back bound in
  Finder, Preview, Safari and PowerPoint against a register that
  stayed green (#1098). The check is necessary and not
  sufficient; enumerate the apps too. What the register must carry, and how to enumerate
  a base, is [input-and-animation.md](input-and-animation.md)'s;
  the product argument is `docs/design-decisions.md` ▸ "Size is
  not a positional verb" (`SizeLayerSeedTests`).

## A navigation action holds one chord per layer (#1797, #1807)

**A GUI writer of layer rows leaves no navigation action two
chords in a layer.** A writer that merges or rewrites rows takes the
one `NavigationChords.deduplicated`, whose "same action" is a
Space verb's `SpaceLuaArg.target` and any other action's Lua; a
writer that only adds, as the digit top-up does, refuses an action
already bound in the base or any profile's override; and a writer
that re-adds a seed, as Restore Defaults does, first removes every
row running a seeded action, through `NavigationChords.sameAction`. A new writer
classifies itself in `LayerRowWriterCensusTests`, which counts
every `.bindings` write and every writable `[KeyBinding]` holder in
both trees against its reason — a writer that
builds whole layers (`.layers =`, a `KeyLayer(` built with rows,
the adoption's seed among them) is outside its scan and is
review's — and a writer
that can merge joins `NavigationChordWriterTests`, which drives
each against a duplicate-counting oracle of its own
(`DigitTopUpOverrideTests` holds the top-up's cross-profile
reading). Lua itself is uncapped — the
argument is `docs/design-decisions.md` ▸ *Nothing KiwiDesk writes
may give an action a second chord in a layer*.

**A key sequence is one row, keyed by its leader (#1871).** A
reader of a layer's rows that registers or runs them takes
`KeyLayer.pressBindings`, and so does a one-chord-per-action
writer, since an end key is a separate trigger; one that asks what
an action does takes `actionBindings` (end keys included), and one
that rewrites an action's Lua or kind takes `mappingActions`, which
reaches the end keys; any other reader carries a sequence whole,
its `steps` with it. A new reader classifies itself in
`KeySequenceReaderCensusTests` (Core) or
`KeySequenceGuiReaderCensusTests` (the GUI tree). A profile holds
or overrides a whole sequence, never a key inside one
(`KeySequenceReaderTests`). A reader of the
key reach table asking what chord a key holds, or whether a key is a
sequence, goes through `RuleReach+KeySequences` (`chord(of:value:)`,
`leader(of:)`, `key(of:layer:)`, `clashes`) — a sequence is keyed
there by its layer and leader chord, its value the whole tree
(#3124) — never `keyParts(…).lua` read as an action or a value read
as a combo; a new `keyParts(` reader classifies itself in
`KeyPartsReaderCensusTests` (`RuleReachSequenceKeyTests` holds the
helpers). A Save of a page keeps a sequence the profile's own
override holds out of the shared base (`KeySequenceCardSaveTests` ▸
`ownSequenceStaysOwn`), and a stored page's sequence lands in that
profile (`KeySequenceReachSaveTests`). A tick where a sequence and a
row would share a chord is refused, never a takeover
(`KeySequenceReachSaveTests` ▸ `clashingTickIsRefused`); a writer
that changes a leader's chord carries its reach through
`carrySequenceReach` (`KeySequenceReachSaveTests` ▸
`reRecordCarriesTheReach`); a CLI or Lua removal of a sequence is
`shortcut.remove_sequence`, and `shortcut.remove` refuses a leader
by naming it (`ShortcutSequenceCommandsTests`). A door that adds a
key at a step asks Core's one sibling rule, `KeyBinding.stepKey`,
never a chord compare over `steps` of its own
(`KeySequenceCardTests` ▸ `siblingRuleIsCores`); a verb finds a
sequence by its leader through `RuleReachTable.sequenceKey(on:)`,
and the `shortcut.*` key verbs edit the tree the loaded page
resolves and write it whole at that key's `defaultReach`, never a
key inside a profile's override (#3174,
`ShortcutSequenceKeyCommandsTests`). The argument is
`docs/design-decisions.md`'s #1871 and #3124 amendments.

**A writer that compares or copies what a binding says of itself
goes through `KeyBinding.meta` (#2544)**, never `desc`, `group`
and `symbol` one by one, so a field added to `KeyBindingMeta`
reaches it (`ShortcutMetaCarryTests` ▸ `metaIsTheOneHome`,
`metaRoundTrips`, `eachFieldCounts`, `profileKeepsMetaOnlyRow`,
`reimportCarriesMeta`).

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
  Space lands on. The #1994 net below keeps placing what no door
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

## A Desktop is keyed by its stamp, never by its number (#1147)

Durable per-Desktop state — `profile_bindings` and the Space
memory today, with its split areas' twin `desktop_area_spaces`
(#3517), a whole Space set under #1230 — is filed under
`DesktopKey`: the identity KiwiDesk stamps into the Desktop's own
WindowServer record where it carries one, its Mission Control
number where it does not. **The number is a projection**, kept on
`DesktopBinding.desktop` so a row can be labelled and a dormant
record can say where it was last seen — and so is the screen name
beside it (`DesktopBinding.screen`, #1438), refreshed by the same
reconcile and never blanked by a reading that cannot name the
display (`DesktopBindingScreenTests` ▸
`reconcileRefreshesTheScreen`, ▸ `unnamedDisplayKeepsTheScreen`).
A remembered screen lives on the BINDING, never in a Desktop-keyed
map of its own: a dormant row exists only because a binding does,
and a map would remember screens for Desktops nothing lists and
owe its own re-key. **Never resolve a binding through it** — a lookup by number answers for whichever Desktop
holds that number now, which is the defect this section exists to
close (`DesktopBindingIdentityTests` ▸
`theNumberDoesNotCarryTheBinding`). Why the number cannot be the
key, and why `id64` cannot either, is `docs/design-decisions.md`
▸ Profiles; the persistence mechanism it rests on is
[os-private-apis.md](os-private-apis.md).

The obligations that fall on a change here:

- **Take the key from the snapshot in hand, never a second
  read** — `snapshot.key(of:)`, `space(for:)`, `currentKey(on:)`,
  or `mainCurrentKey` for the binding authority. That is #888's
  one-reading rule, and the reason a switch handler remembers the
  Desktop it LEFT as a key (`KiwiCore.lastDesktop`) rather than
  re-deriving a number in the topology it has already left.
- **Only the four ruled callers MINT** — the boot seed,
  `handleDesktopChange`, `handleMonitorChange` and
  `bind_profile_to_desktop`, all through
  `KiwiCore.stampedDesktopSnapshot()`; the list is here, so a
  fifth has the other four on screen. **Every other path READS**:
  do not reach `stampedDesktopSnapshot()` from a query, a
  refresh or the GUI, or a read starts writing to the
  WindowServer. Nothing scans for this — the seam guard
  (`DesktopStampSeamTests`) holds where the WRITE lives, not who
  calls it — so a new caller owes the choice deliberately.
- **The re-key rides `stampedDesktopSnapshot`**, not its callers:
  a binding must move to the stamp in the same reading that
  produced it, and a caller that forgot would leave an entry
  keyed by a number for the session with nothing to say so
  (`reconcileDesktopBindings`; `DesktopBindingIdentityTests` ▸
  `numberEntryRekeys`). It rewrites the sidecar's OWN map — never
  adopting the runtime one, which in a hybrid config also holds
  init.lua's bindings (`KiwiCore+ProfileRename`'s rule).
- **A record whose Desktop no reading can name is DORMANT, never
  pruned.** Absence is not proof: an unplugged screen's Desktops
  come back with their stamps, and one destroyed on the unplug is
  restored on the replug. Pruning on absence would delete a
  binding the user gets back in ten seconds
  (`DesktopBindingIdentityTests`).
- **A per-Desktop record here is a STORE, and which ones may
  exist is [state-and-layout-spaces.md](state-and-layout-spaces.md)'s
  ▸ "Never store which Space a window holds PER DESKTOP".** That
  rule governs `ProfilePartitioning`, the Space cursor and
  anything keyed by `DesktopKey`, all of which live in this
  directory — while its own `paths:` glob does not reach here, so
  it never loads at the seam it governs. Read it before adding a
  Desktop-keyed map; the argument is not restated here.
- **Never carry the `.number` fallback's collision into a
  PERSISTED map.** A number means nothing without saying whose
  numbering it is, so two arrangements collide on one entry;
  `virtualSpaces` accepted that while it was session-only, and
  #1230 answered it when the map became durable: the encoder
  writes `.identity` entries alone and drops the numbers, since a
  persisted wrong number never heals where an in-memory one does
  (`DesktopSpacePersistenceTests`). A further map that outlives
  the session owes the same answer — and the answer is not always
  "drop": `profileBindings` PERSISTS its `.number` entries on
  purpose, because there the number is one the USER declared and
  pins when that Desktop appears, where the Space memory's is one
  KiwiDesk inferred from a reading that had not landed yet.
- **The write is a seam** (`DesktopMemory.writeStamp`), live in
  production and pinned to a refusal by both `makeTestCore`
  twins: a fixture space id IS a real Desktop id on the host, and
  the write is one macOS persists
  (`DesktopStampSeamTests`, tests.md ▸ machine touch).

## A Desktop binding is a per-count, per-scope LIST, judged at the gate (#1436, #1609)

`DesktopBinding.entries` lists (profile, count, scope) entries — the
profile named by id, as *A binding names its profile by id* below
states — the scope the sorted screen fingerprints of one setup,
nil for all setups — and the screen count it binds for, a scoped
entry's being its setup's length (#3644). A nil count is an entry
not pinned yet — stored before counts, or bound before its profile
existed — which answers for every count its profile knows until it
is pinned. Pin one only in `DesktopBinding.promote`, run by
`promotePendingBindings`, to the counts its profile knows then; a
writer that files a NEW entry names its count in the construction
(the bind verb, one entry per count the profile knows; the
Desktops card, its slot's count), so a binding never follows a
count its profile learns later (`DesktopBindingWriterSeamTests` ▸
`pinHasOneHome`, `DesktopBindingCountPinTests`). A count slot of
the card names pinned entries alone; an unpinned one is its orphan
row's (`DesktopBindingSlotWriteTests` ▸ `slotSkipsTheUnpinned`).
It is read by
`boundProfile(of:)`, the one gate, in the one rank
`DesktopBinding.ranked(for:preferring:)` gives — entries of the
connected count, those scoped to
the connected setup, then those for all setups, each tier with the
LIVE profile first where listed and then binding order, an entry
scoped to another setup not ranked at all — picking the first
saved for the connected screens and standing the whole record
aside where none is, `.otherSetups` where every entry is scoped
elsewhere (`DesktopBindingPerCountTests` ▸ `gatePicksTheFit`,
`gatePrefersTheLiveProfile`, `noFitStandsAside`;
`DesktopBindingScopeModelTests` ▸ `rankedTiers`;
`DesktopBindingScopeGateTests` ▸ `specificOutranksAll`,
`otherSetupsStandAside`; `DesktopBindingSlotWriteTests` ▸
`pickerPrefersTheLiveEntry`) — a slot's picker reading one tier of
that rank through `ranked(count:scope:preferring:)`, never a hand copy
of the live-first rule. The gate outranks the setup's holder
(#1530, `DesktopBindingScopeGateTests` ▸ `readingNamesTheHolder`)
— ruled in `docs/design-decisions.md` ▸ Profiles, not restated
here. The obligations: a reader of a binding's
profile takes the PICKED profile off the gate's `.success` and
never a listed name (`readersFollowThePick`), and a reader that
must also say WHICH rung answered takes `KiwiCore.boundReading(of:)`,
which reads the entry the gate's `BoundPick` says fired, rather
than re-deriving the scope or the holder beside it
(`DesktopBindingScopeGateTests` ▸ `readingNamesTheHolder`) — and
the GUI keeps those readings for its DRAFT records at refresh time,
so a new writer of `config.profileBindings`, or a new change to
what the gate reads, re-reads them through
`refreshBindingReadings`; a scope names a setup of its profile's
known counts, the verb refusing any other since it could never
fire (`DesktopBindingScopeGateTests` ▸ `verbTakesScreens`); a
writer files through `DesktopBinding.bind(_:)` — the same count
AND scope replaces, anything else adds, an unpinned entry replaces
an unpinned one of the same scope
(`recordAlgebra`, `verbAddsAndReplaces`;
`DesktopBindingScopeModelTests` ▸ `overlapReplaces`,
`unbindIsScoped`, `renameKeepsScope`) — the entries are never
edited by hand beside a call site (`DesktopBindingWriterSeamTests`),
and the GUI's slot write files through that same algebra, one
slot per count and scope, so a pick replaces only its own scope's
entries and a record left empty is removed
(`DesktopBindingSlotWriteTests` ▸ `pickEditsOneSlot`,
`pickReplacesEveryEntryOfItsCount`; `DesktopBindingScopeCardTests`
▸ `pickIsScoped`), while the card draws a Desktop's slots from the
one `ProfilesFamilyRows.slots(of:count:resolver:)`, setups
first and all other setups last, which the census expands too
(`DesktopBindingScopeCardTests` ▸ `slotsReadAsTheLadder`,
`censusCarriesTheScope`); the binding door stands down for the
profile ALREADY live only where the gate's own rank would pick it,
asked through the read-free `bindingPicksLiveProfile(_:)` beside
the gate and never by re-checking the list or the count by hand,
nor by re-reading the live file on a swipe (#1245,
`ActiveProfile.screenCounts`, `DesktopBindingPerCountTests` ▸
`liveProfileIsNotReread`; `DesktopBindingScopeGateTests` ▸
`standDownAsksTheScope`); which profiles a count group OFFERS,
and which count LEADS, is the bind-fit question asked of
`DesktopBindingRefusal.of` against the group's count, never a hand
`==` (`DesktopBindingFitSeamTests` ▸ `judgementCallersAreCounted`);
and the stored `profile`→`profiles` crossing is
`migratingProfileBindingLists`, which bumped
`GuiConfig.currentFormat` and `SetupBundle.currentFormat`
(`ProfileBindingListMigrationTests`), while the scope owes no
step — a bare name still decodes as an all-setups entry and an
object carries `setup` — so its bump of both is the refusal an
older reader owes, with no `ConfigMigration` step beside it
(`DesktopBindingScopeModelTests` ▸ `storedShape`).
The card's shape is `docs/design-decisions.md` ▸ Profiles'
#1436 ruling and its amendments, not restated here.

## A binding names its profile by id (#2324 ruling 11)

A `DesktopBinding.Entry` names its profile by the `ProfileID` the
profile file keeps; its `name` is a LABEL a row reads while the
profile is away, and nothing resolves an entry with an id through
it (`DesktopBindingByIDTests` ▸ `nameDoesNotCarry`). The
obligations:

- **The write door owns the id.** `ProfileManager.write` keeps the
  id the file of that name carries and mints a fresh one for an id
  another file keeps, so every builder may hand it a fresh profile
  (`ProfileIDTests` ▸ `overwriteKeepsTheID`, `takenIDIsReminted`);
  a profile written before ids takes `ProfileID.legacy(name:)`
  through `migratingProfileIDs`, deterministic so two Macs stamp
  one id, its vectors pinned (`ProfileIDTests` ▸
  `legacyFixedVectors`).
- **Every reader of what an entry names takes the one
  `KiwiCore.bindingResolution(of:)`** — the gate, the promotion
  and, through the model's refresh, the Desktops card, which
  narrates its verdict through the one `BindingResolver` and never
  re-derives it (`DesktopBindingGroupTests` ▸ `orphansFollowCore`;
  a second map beside it is review's). An id resolves through
  `ProfileManager`'s index, whose doors update it in place, so a
  lookup reads no profile while the profile folder is unchanged; an
  id no file carries reads `.missing`, and one whose file exists
  and will not decode — corrupt, or a newer build's — reads
  `.unreadable` (`DesktopBindingByIDTests` ▸ `deletedReadsMissing`,
  `idFileUndecodableIsUnreadable`). The gate checks the id of the
  file it read, since a file rewritten in place moves no folder
  stamp (`inPlaceEditIsChecked`).
- **A PENDING entry — no id — resolves by its name**, else by a
  profile carrying the name's legacy id, until the one
  `promotePendingBindings` door gives it one; that door also sets
  an id entry's label to its profile's current name. It runs at a
  config load and after every profile write
  (`ProfileManager.onProfileWritten`), writes the stored map where
  the GUI manages it, and promotes and pins the runtime map in place,
  an entry `init.lua` declared included — which that file
  re-declares by name on every load, so nothing of it is stored
  (`DesktopBindingByIDTests` ▸ `pendingPromotes`).
- **`bindings.json` has one write door, `saveBindings`.** A
  `gui.json` write leaves it alone unless its writer authors
  bindings (`saveIncludingBindings`), so a stale copy never reverts
  a re-key or a promotion, and a stored file that will not decode
  is replaced only after its copy is kept, as every store's is
  (#2324 ruling 13, `DesktopBindingsFileTests` ▸ `unreadableIsKept`).

The argument is `docs/design-decisions.md` ▸ Profiles ▸ *A binding
names its profile, not the profile's name*.

## The active Desktop is the MAIN display's (#888)

A binding, profile-selection or Desktop-memory path reads the
active Desktop from **`NativeSpaces.activeDesktopNumber()`** —
or, when it is handling a switch and will ask more than one
question, from `NativeSpaces.desktopSnapshot()`, whose
`authority` is the same answer — never from the global
`activeSpaceNumber()`. `DesktopAuthorityRoutingTests`'
`allowed` map is the one copy of who may name the global read,
and it holds exactly the snapshot's public fallback: a main
display the topology cannot name (shared mode's synthetic
managed-display identifier, no SkyLight, no display-UUID
symbol), where the global number IS the main screen's.

The two functions are the same shape, the same type and the
same answer on every single-display machine — they diverge only
under "Displays have separate Spaces" with two screens, which is
the state the rule exists for and the state a dev machine
usually is not in. That is why this is a guard rather than a
convention.

**A Desktop VERB is the counterpart, and takes the wider
list.** `focus_desktop` / `move_to_desktop(_and_follow)`
resolve a Mission Control number globally and act on the
screen that Desktop lives on, so a surface OFFERING those
verbs offers every user Desktop — `DesktopSnapshot.userDesktops`,
never `mainDisplayDesktops`, which would put a second screen's
Desktops out of reach of every surface but hand-written Lua.
The rule above is about which Desktop is AUTHORITATIVE; this is
about which Desktops are REACHABLE, and reading the first as
settling the second is the mistake this clause exists to stop —
a single-screen machine cannot tell the two lists apart.
`DesktopAuthorityTests` ▸ `userDesktopsSpanEveryScreen` holds
them against one two-screen arrangement where they differ, and
`KiwiCore.bindableDesktops(in:)` is where the list meets the
capability, which is the SWITCH's: a surface offering a move also
asks `canMoveToDesktops` and draws a bound move it cannot make
`DesktopGap.noMoves` (#3931, `DesktopShortcutOfferTests` ▸
`movesUnavailableSaysWhy`).

**A Desktop has ONE number, and a label and a verb read it
through `DesktopSnapshot.number(of:)` (#3103).** Mission Control
counts every Desktop across screens under "Displays have
separate Spaces" (`docs/design-decisions.md`, the #2142 entry's
#3103 amendment), so a number KiwiDesk draws or speaks for a Desktop — KiwiHub's rows,
the switch plate, a Settings Desktop row — is the number a
command, a binding or a shortcut's title takes. A Desktop's place
on its own screen, `screenPlace(of:)`, is the plate's dot alone
and never a label (`DesktopNumberWiringTests` ▸
`placeIsNoLabel` holds its readers). `DesktopScreenNumberTests`
holds the labels to the Space order on one two-screen
arrangement.

The returning-focus memory that sits beside this one
(`KiwiCore+DesktopFocusMemory.swift`, #1207) is
[state-and-layout-away.md](state-and-layout-away.md)'s — keyed by the
WindowServer's own native Space id, never by a Desktop number
read here. `DesktopMemory` also carries the compositor seams the
away ledger, the heal and the shelf stand-down read through —
`readCensus` and `readWindowSpace` (#1146), `readWindowOwners`
(#4042), `readOffShown` (#2907)
and `liveSpaceIsUser` (#2937), [os-private-apis.md](os-private-apis.md)'s
— which `makeTestCore` pins to "no compositor"
(`DesktopCensusSeamTests` ▸ `testCorePinsEveryDoor`,
`HealStandDownSeamTests` ▸ `batchReadIsPinned`,
`ShownUserSpaceSeamTests`); a suite wanting a verdict states it on the instance.
Every Core read of a display's UUID and of whether the active Space
is a user Desktop goes through `readDisplayUUID` and
`readActiveSpaceIsUser`, which both twins pin — the UUID memoized
per process, the active Space a user Desktop unless a suite states
a topology (#3442, `SpaceReadSeamGuardTests` ▸
`displayUUIDHasOneHome`, `activeSpaceIsUserHasOneHome`). It also files each
screen's user-Space verdict for the shelf's stand-down, whose
filing obligations are [bars-visibility.md](bars-visibility.md)'s
(#2667).

Two obligations fall out for a **switch handler**. Take ONE
snapshot and answer every question from it — which Desktop is
authoritative, which displays changed, whether a display's
current Space is a user desktop, which key the Space memory
writes under — because two readings taken moments apart can
disagree about which display switched. That means **threading
the value, not re-reading the seam**: a helper the handler calls
takes the answer as a parameter (`applyDesktopBinding(desktop:)`,
`virtualSpaceTarget(for:in:)`, the emit's `mainUUID`), and the
no-argument conveniences beside them exist for callers that hold
no snapshot — a Lua/CLI verb, a config load. Nothing scans for
a helper that reads its own answer back, so each new one owes
this deliberately; three shipped without it inside the handler
this rule was written for (review round 2, 2026-08-18).

And never decide anything from a nil Desktop number: nil means a
fullscreen/system space AND "no SkyLight", the conflation
[state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)'s #670 row bans —
the fullscreen verdict is `isUser`, per display
(`DesktopSnapshot.currentSpaceIsUser(on:)`). `SecondarySwitchTests`
holds the secondary-switch decision including its nil case.

## API shape

- `ProfileManager` mutators are `internal` **by design** — mutate
  through a `KiwiCore` facade, never re-publicize them.
- `read(name:)` is the public load-for-edit primitive
  (path-traversal guarded, touches no in-memory state — it does
  rewrite the FILE when a migration applies, see below).
- `save()` **adopts** (sets `currentName`, clears dirty), so an
  edit-without-activating path must be a separate, non-adopting
  write — never overload `save()`.
- The GUI-vs-Lua ownership predicate is centralized in
  `KiwiCore.isGuiManaged` (`KiwiCore+GuiSpaces.swift`); refine
  that one predicate, never add a second.
- **A Lua verb that writes a stored family is seen by the
  ownership scan (#3297).** A binding verb joins
  `ManagedConfig.managedTokens`, as `KiwiDesk.bind` and
  `gesture.bind` do; a setting verb is spelled `set_*`, which
  `lineHasSettingVerb` reads, or joins that one definition by
  name, as `border.fit_gaps` and the lens verbs
  `kiwivision.define_lens` / `delete_lens` and `define_lineup` /
  `delete_lineup` do (#3317, #3821, a lens or a lineup being
  a setting, never an owner token; `ManagedConfigSettingsTests` ▸
  `lensVerbsDeclareSettings`, `FirstRunLensSeedTests`,
  `LineupLuaTests`). A verb
  neither sees is overwritten by
  `gui.json`'s base at the load's tail and seeded over on a fresh
  desk, with nothing to red (`GestureLuaLoadTests`,
  `ManagedConfigTests` ▸ `gestureBindIsForeign`).
- **A writer that renames, deletes or merges a Space or an area,
  or forgets a screen count, rewrites the lineups' cells in the same
  write (#3821 rulings 16, 17)**, so a Space keeps at most one cell,
  no cell names a gone Space or area, and a lineup's `focus` names
  one of its own cells or none — a merge moves it to the surviving
  area, a dropped cell clears it and never passes it on, and
  restoring that cell restores it (ruling 23): the live store through
  `LineupStore.rewrite`, which reaches the stored and the declared
  lineups alike, and the files through `GuiConfig`'s rename, remove,
  restore and `apply(_ remap:)`, `Profile.unpinUnlisted`,
  `LiveProfileEdit` and `Profile.forgetArrangement`. A new writer of
  a Space or area key joins one of those doors and earns a case in
  `LineupWriterTests` or `ScreenAreaRemapParityTests` ▸
  `lineupsTakeTheMerge`; nothing scans for one left out. Where both
  merged areas hold a cell, the first area's stays, which a remap
  says through `vanishedLeads` (`LineupWiringTests` ▸
  `runtimeMergeKeepsTheLead`). A Save writes the stored layer alone
  (`capturedLineups`, through `liveCapture`), never a
  `define_lineup`, and a GuiConfig built from live carries
  `lineups.stored`, since any apply of one installs it
  (`LineupWiringTests` ▸ `seedCarriesStored`). A Settings Save lays
  the draft's lineups over live's through `[Lineup].rebased`, part by
  part, so a merge or a deletion since the draft opened stands in
  every icon, cell and focus the draft left alone
  (`LineupRebaseTests`). What the draft's lineups diff, revert and
  save against is the baseline carried along the draft's logged Space
  renames, lineup renames and area merges (`GuiConfig.carrying`,
  `DraftLog`), never a pairing guessed from list positions
  (`LineupBaselineTests`); a Settings edit of a cell or a focus
  goes through `Lineup.setCell` / `setFocus`, and a rename through
  `GuiConfig.renameLineup`, which its shortcuts and gestures follow
  (`LineupCellWriterTests`, `LineupRenameTests`). A lineup's
  `known_count` marks a count and never refuses one or gates its
  showing (#3867 ruling): judge it against the profile whose
  lineups the surface lists — Settings' edit target, Core's live
  profile — and read no profile as nothing to mark
  (`LineupsCardTests`, `LineupCommandTests`).
- **Code renames freely; only a stored value needs a crossing
  (#42).** Command names, Lua/CLI verbs and event names take no
  compatibility aliases or deprecation layers — a retired verb
  joins `APIReference.retired` (`KiwiShelfRetiredVerbTests`) —
  save `kiwidesk mcp`'s verb and server name, which installed
  extensions store ([packaging-and-release.md](packaging-and-release.md),
  `MCPInvocationContractTests`).
- **A stored value that is renamed owes a one-shot migration**
  in `ConfigMigration`, applied at EVERY reader of that file
  shape. Add the step to `ConfigMigration.steps`, never to a
  reader: readers name the migration-agnostic seam, so a second
  migration touches one file. `ConfigMigrationRoutingTests` is
  the census of who reads and who is exempt — do not re-list
  them in prose here, which is what missed `KiwiCore.readBackup`
  the first time. That one matters most: a `SetupBundle` carries
  `[Profile]` inline, and unlike a profile file a backup is never
  rewritten, so a refusal there ("that file isn't a KiwiDesk
  backup", about a file this app wrote) is permanent.
  The older rule here — "pre-release, single user, re-saving is
  the migration" — was retired with its premise: it
  was true while the author was the only user, and v0.9.7 shipped
  to others. A lenient decoder is still banned; it never ends,
  where a rewrite does.
- **A verb the GUI writes into a stored binding is a stored
  value (#1511).** A Settings catalog row writes one exact call
  into `layers[].bindings[].lua`, so renaming a verb any row
  writes owes a one-shot step that renames that exact shape —
  matched by SPELLING, never by the row's `kind`, since a missing
  `kind` decodes as custom — whoever typed it, at every home of a
  stored layer: `gui.json`, a profile's override, a bundle's
  inline copies. Any other spelling is the user's script and
  stays loud through `APIReference.retired`. The instance is
  `FocusOrSpawnMigrationTests`, scoped by
  `FocusOrSpawnMigrationRoutingTests`.
  An app's Pocket key row (#2612) is written and read only
  through `PocketAppLuaArg` — `call` and `bundleID(of:)` — by Core
  and by every GUI reader, the Settings rows, the import
  classifier, the naming door and KiwiHub alike; no other file
  spells the call (`PocketAppMatcherSeamTests` ▸ `oneSpelling`).
- **A stored value's ABSENCE is a value too: a default flip on a
  sparsely-encoded leaf owes the same crossing.** Under the old
  build an absent key meant the old default, so a file below the
  floor gets the old meaning written explicitly — or derived from
  what it does carry, where the leaf had no surface a user could
  have set — never the new default by silence. The Liquid Glass
  leaves are the precedent (#1369, `GlassDefaultMigrationTests`);
  the step reaches the two shapes that carry `TilingSettings` by
  PATH, and `ConfigMigrationGlassRoutingTests` holds that
  `settings` stays the one top-level key it lands on.
- **A stored value whose MEANING changes — same key, same
  bytes, a re-scale — owes the same crossing, plus two things a
  rename does not.** The default moves with the meaning, so a
  fresh seed draws the picture the old default drew, and every
  entry point takes the new floor in the same change. And the
  step is NOT idempotent by construction — a lifted 3 is a typed
  3 — so it reads the file's `format` and stands down at the
  format it introduced, spelled as history beside its keys, or
  the next bump lifts every file again; a direct-call test on a
  root AT that format is the pin, since `migrated`'s own gate
  rescues a current file and proves nothing about the step. The
  track limit is the precedent (#1354, `TrackLimitMigrationTests`
  ▸ `stepIsIdempotent`). A textual edit that lifts by KEY while
  the walk lifts by PATH owes the key a declarer census, since a
  second declarer silently drops every migration to the
  re-serializing fallback (`ConfigMigrationGlassRoutingTests` ▸
  the `limit` declarers). What no crossing reaches is a Lua
  script spelling the old number: `ConfigMigration`'s charter
  keeps `init.lua` out, and a re-scale fails there SILENTLY where
  a rename fails loudly — record that trade in the design entry.
  **The one exemption is bounded, and the design entry states
  both bounds:** a re-scale whose every stored value moves by
  less than one inner gap AND whose old reading was the defect
  owes no step — the drawn shift is what a user cannot see and
  the old number was never what they meant. The scrolling pitch
  share is the precedent (#1382, `ScrollingPitchTests`); a
  re-scale that fails either bound takes the crossing above.
  **A crossing carries the user's value; dropping it instead is
  an owner ruling whose cost the design entry names.** The one
  such drop is `scroll_gesture.step_distance`, whose unit changed
  with its key: the step removes it from every `scroll_gesture`
  group, profiles included, and carries nothing, since the base
  encodes whole and a point value has no mm reading (#1873,
  `migratingStepDistanceOut`, `StepLengthMigrationTests`;
  `docs/design-decisions.md` ▸ *Amended (#1873, owner
  2026-11-16)*). Its replacement took a new key, so `init.lua`
  fails loudly through `APIReference.retired` instead of
  silently re-scaling. A further drop is a ruling, never a
  precedent this one sets. A `ScrollGestureBase` field no
  profile overrides, as `step_length` is, joins
  `ScrollGestureConfigParityTests`' `globalOnly`; it is never
  simply left out of `ScrollGestureOverride`. A path that rebuilds
  or drops the scroll base the reach table carries — the sidecar,
  the rule save, a held rule half's restore — carries such a field
  over it, since the table holds none (#3505,
  `StepLengthSaveTests`).
- **A default flip on a leaf the encoder writes WHOLE owes no
  step (#1359) — re-defaulting the stored old value is a ruling,
  bounded.** A step may turn a stored old default into the new
  one only where a stored signal tells a deliberate choice apart
  and that signal keeps it, the step reads the file's format as
  the meaning-change clause above requires, and the design entry
  states the cost to a user who chose the old value; #1931
  argued the bound (2.1.1's master-off write kept the `false`).
  A flip with no such signal keeps #1359's answer, save by an
  owner ruling that names its cost in the design entry: the one
  such exception is `scroll_gesture.long_swipes`, whose stored
  `false` turns on once with no stored signal (#1873,
  `migratingLongSwipesOn`, `LongSwipesMigrationTests`;
  `docs/design-decisions.md` ▸ *Amended (#1873, owner
  2026-11-15): long swipes are on by default*). It still reads
  the format and spares a profile's sparse override. A further
  exception is a ruling, never a precedent this one sets.
- **A per-profile value moving app-wide crosses by ADOPTION, a
  ruled shape beside `ConfigMigration` (#1741).** N profile
  files → one value is an election, and a byte-level step cannot
  hold it because it cannot know which profile is live (#1307) —
  so the crossing is reached at the first `apply(profile:)`,
  which does. The obligations:
  - Write `appWideLedger` only in `KiwiCore+AppWide.swift`
    (`AppWideSeamTests` ▸ `ledgerHasOneHome`).
  - Reach every consumer of a live app-wide change — KiwiVision's
    plate, the Hyper remap, the next one — from the one
    `appWideLiveChanged` (`KiwiCore+AppWideLive.swift`), which the
    ledger's `didSet` calls, never from a writer
    (`VisionAppearanceSeamTests` ▸ `transitionIsWired`).
  - Run the capture before anything that may rewrite a profile
    file — first in `loadConfig`, ahead of the #1530 settle —
    or the rewrite destroys the copy the election reads
    (`AppWideSeamTests` ▸ `captureBeforeSettle`,
    `AppWideCrossingEndTests` ▸ `captureBeforeRewrite`).
  - Read a key a `ConfigMigration` step rewrites from the bytes
    `ConfigMigration.migrated` returns, in the capture and in the
    strip alike, never raw: a raw capture adopts the old meaning,
    and a raw strip deletes the value before the step can cross
    it (#3236's stored 0 under #3237's adoption).
  - End the crossing in the FILES: the adoption strips the
    retired groups from every profile file, so no reader of them
    is left; never leave a lenient reader to drain them
    (`AppWideCrossingEndTests` ▸ `adoptionStripsEveryProfile`).
    Strip surgically, leaving the rest of each file as it was
    (`AppWideCrossingEndTests` ▸ `stripIsSurgical`), and only
    after the `gui.json` write has landed — a failed write keeps
    every profile's copy, the one the next launch crosses from
    (`AppWideCrossingEndTests` ▸ `failedWriteKeepsTheProfiles`).
  - Keep a verb's session value out of the file — a `set_*`
    verb changes the running value alone, and no `gui.json`
    write, related or not, may stamp it
    (`AppWideCrossingEndTests` ▸ `verbNeverPersists`). A row
    write or an adoption builds on the ledger's `settled` value,
    never on `live`, so a verb's change cannot ride in when
    nothing was stored yet (`AppWideCrossingEndTests` ▸
    `rowBeforeStoreSkipsTheVerb`). `setAppWide` takes no
    default for `persisting:`: a new verb passes `false`, a
    General row `true`. The one stamp of `live` is the Lua-to-GUI
    adoption, where the verbs `init.lua` executed ARE the stored
    config (`AppWideCrossingEndTests` ▸ `luaAdoptionCarries`).
  - Decide a re-default that spans files — the profile's captured
    values with `gui.json`'s — in `AppWideLedger.crossingValue(for:)`
    alone, a value a file left out reading what its absence meant
    there, never at a door; a restore keeps its own capture across
    exactly one reload (`paceFromRestore`), and every other reload
    re-captures from the files (#3254, `PaceMediumCrossingTests` ▸
    `noCaptureKeepsEveryValue`, `backupMovesToMedium`).
  - End the crossing through ONE door, `endCrossing`: the first
    apply and a General row written while it is owed both take
    it, so neither can end it without adopting and stripping
    (`AppWideCrossingEndTests` ▸ `rowWhileOwedEndsTheCrossing`).
    A backup's inline profile values are owed only for the
    bundle they were read from — pair them by the bundle's value,
    never by call order
    (`AppWideBackupTests` ▸ `oldBackupValuesCross`,
    `AppWideBackupTests` ▸ `otherBundleOwesNothing`).
  - Owe nothing to a Lua-owned config: `init.lua` is its store,
    so its load clears any crossing a GUI-managed load left
    owed, and the apply-time adoption stands down while it owns
    the setup (`AppWideAdoptionTests` ▸
    `luaOwnedBesideSidecarAdoptsNothing`).
  - Keep a capture with the FILE it was read from: a profile
    delete forgets it, a rename re-keys it and a restore that
    replaces the profiles without a `gui.json` drops them all, so
    a later profile under that name crosses on the settled values
    (#1975, `AppWideCaptureFollowsTests`); a new door calling
    `profiles.delete(` or `profiles.rename(` takes the same call
    (`AppWideSeamTests` ▸ `captureFollowsEveryDoor`).
  - Give a new member of `AppWideSettings` a crossing of its
    own where a per-profile value with the same meaning precedes
    it: the ledger's crossing is per group of settings, and on
    an install that has adopted it has already ended, so a
    member added later inherits nothing from it. A member with
    no such predecessor, or whose predecessor is owed none,
    states so in its design entry — the Space transition's is
    the worked case (#2524, `docs/design-decisions.md` ▸ *No
    crossing from 2.x's per-profile slide*). The member also
    joins the census
    (`SettingKeyModelParityTests` ▸ `appWideFieldsAreCensused`).

  The argument, and the trade (the first profile applied
  decides; a Lua-owned setup crosses nothing), is
  `docs/design-decisions.md` ▸ *A setting nobody varies per
  profile is app-wide*.
- **An app-wide value moving INTO each profile crosses by adoption
  too, the other way round (#2978, `crossPocketVisibility`).** A
  profile step cannot read `gui.json`, so the crossing reads the
  retired group raw and stamps every profile file that does not
  state the key. Run it ahead of every write that re-encodes
  `gui.json`, which drops the group: first in `loadConfig`, at the
  head of `saveGuiConfig` (a Settings Save), in
  `adoptConfigIntoGui` (the Lua-to-GUI adoption, #3792), and on a
  sync take's staged copy, whatever owns it,
  before its bundle is built. A writer reachable while
  `isGuiManaged` is false calls the static form, since the load
  crossed nothing for it. Decide the
  debt by the file's format as well as the group, an older file
  with no group crossing as its old default, which a `gui.json`
  step states so every reader's restamp keeps it
  (`migratingAbsentPocketCapacity`); migrate a profile before
  inserting into its bytes, insert surgically, leave a file that
  states the key and a newer build's file alone; and drop the group
  only once every other profile crossed, so one that failed to read
  or write crosses at the next load. A bundle carries both halves
  and crosses in one `ConfigMigration` step, by its format. A
  composed Standard has no file to stamp: its design entry states
  what it takes (`PocketVisibilityCrossingTests` ▸
  `adoptionStampsAndStrips`, `absentGroupCrossesAsOne`,
  `unrestampedGroupCrossesAsOne`, `insertIsSurgical`,
  `statedProfileKeeps`, `crossingRunsFirst`, `luaAdoptionStamps`;
  `PocketCrossingOrderTests` ▸ `crossesBeforeWrite`;
  `PocketVisibilityBundleTests` ▸ `bundleStep`,
  `bundleThroughMigration`; the newer-format skip and the
  failed-write path are review's).

## Whose arrangement is live (#1249)

The adoption state is the single authority for which
arrangement's partitioning the live Spaces represent: the saved
profile `ProfileManager.currentName` names, or the composed
Standard beside it, read together through
`KiwiCore.liveArrangement`, which the #1230 store files under
(#1829). **Give the store no field that answers the same
question** —
`ProfilePartitioning` carried one until #1249 (its own rule is
[state-and-layout-spaces.md](state-and-layout-spaces.md) ▸ "Never store which
Space a window holds PER DESKTOP"), and the pair shipped the same
defect three times in one lane: a mirror that has to be moved
beside a write was moved by two of three writes, then by none, and
each miss silently lost a profile's saved arrangement with nothing
to red. Nothing scans for a returning mirror, so it is refused
here rather than guarded.

The obligations below bind this directory:

- **File the outgoing arrangement before the name moves, and do
  it in one place.** An activating write goes through
  `KiwiCore.saveProfile`; `ProfileManager.save` makes its argument
  current, so a site that spells `profiles.save(` itself has
  already lost the name it needed.
- **An apply in flight names what it installs in one scope, never
  a mirror.** `DesktopMemory.installing` is set by the two apply
  doors alone, once their switch verdict is in, cleared on their
  exit, and read in `KiwiCore+SessionRatioWrite.swift` alone
  (`incomingArrangement` and the drop's switch check), so the apply's
  own pass draws the incoming arrangement's session sizes, and looks
  its wallpapers up in the incoming profile (#3954), while the name
  still moves last (#2921, `SessionRatioSeamTests` ▸
  `installingScopeHasItsHomes`). A new apply door that installs an
  arrangement sets it; a new reader is a ruling here.
- **Move the name only where the Spaces move with it.** The two
  apply doors do (`becameLive`, `standardIsLive`), each at the
  end of its own body. This is not a claim that nothing else
  writes the adoption state — `save`, `delete`, `rename` and
  `resetAdoption` all do, each for a reason that is not an
  apply. It is an obligation on a NEW writer of either half —
  the live profile or the live Standard: if it moves one while
  the Spaces stay put, the store starts filing one arrangement's
  windows under another's key.
- **Answer a question about the ACTIVE profile from adoption
  state, never by re-reading its file (#1245).**
  `handleDesktopChange` runs on the main actor mid-transition,
  and `ProfileManager.read` REWRITES the file whenever a
  migration applies — so a read there is a latency cost AND a
  silent disk write fired by a swipe. The active profile's
  declared Spaces therefore ride `ActiveProfile`, one value with
  the name, so no ender can drop the name and leave a stale Space
  set answering for it; a new fact the switch path needs about
  that profile joins the value rather than re-reading
  (`ProfileAuthoritySeamTests` ▸ `switchPathReadsNoFile` pins
  the one function, and `DesktopFirstVisitTests` proves the
  answer survives the file's deletion). The resolving Standard
  is the same shape one value over (#1509): `ActiveStandard`
  carries its name and the Spaces the last `apply(composed:)`
  composed, filed BY that apply through `standardIsLive` so no
  caller can forget them, and a reader never recomposes to learn
  them — a fact about the live Standard joins that value too
  (`DeleteSpaceDeclaredInTests` ▸
  `standardIsNamedFromAdoptionState`).

  This binds a question about the profile ALREADY live. Loading a
  DIFFERENT one is a read by definition — `applyDesktopBinding`
  reads the profile a Desktop binds to, on this same path, and
  must. The cost, stated: a hand edit to a profile's JSON reaches
  the switch path at the next apply — a reload, a monitor change,
  an in-effect save.
- **Let the apply judge the #36 fit.** `becameLive` takes it,
  read off the monitor set the apply already matched for the
  pins, so no caller pairs `isDirty` by hand. A caller whose
  verdict differs must say so with `markClean`/`markDirty` beside
  the apply AND state why it differs — the monitor-change
  matching arms do. The two BINDING doors may not: the binding
  door marked a misfit clean while the monitor-change bound arm
  let it stand dirty (#1332), and
  `DesktopBindingFitSeamTests` ▸ `bindingDoorMarksNothing` now
  refuses a mark in `applyDesktopBinding`'s body; the
  monitor-change bound arm shares a file with the matching arms
  that legitimately mark, so a mark there is review's to refuse.
- **A binding fires only where its profile is saved for the
  connected screen count (#1394).** `boundProfile(of:)` is the
  one gate, and every Core site that spells `mainDesktopBinding(`
  takes it before trusting the profile — including a QUERY such
  as `isProfileInEffect`, since a standing-aside binding is not
  on screen. Before the first display reading the binding waits
  too; the boot scan's first `.displaysChanged` fires it, through
  the core's event handler (`DesktopBindingFitTests` ▸
  `bootDisplayEventFiresIt` pushes that event rather than calling
  the ladder by hand). So does a screen `pin_space_to_display`
  names while no screen is reported (#3631): it is held, and the
  same arm stores it ahead of its settle/`handleMonitorChange`
  branch, so the one total resolve places it; a config load
  clears what is held (`BootSpacePinTests` ▸ `bootPinApplies`).
  A config load's split or bar per-screen value naming a screen by
  fingerprint, a name, a number or `N#id` waits the same way — a
  number for its count, which no screen yet names (#3644) — in
  call order with the pins in the one
  `heldScreenCalls`: held at its verb's own body (the split write,
  the bars' screen seams) through `holdsNumberedScreenArg`, an
  area's name while a held split stands, and replayed through that
  body, never a copy (#3640, `BootDisplayAreaTests`); a report of
  no screen keeps the list.
  The count
  judgement itself is `DesktopBindingRefusal.of`, public so the
  Desktops row narrates the verdict instead of re-deriving it.
  The argument is `docs/design-decisions.md` ▸ Profiles ▸ *A
  Desktop binding fires only for its profile's screen count*.
  `DesktopBindingFitTests` holds the behaviour on both doors, the
  verdict and the query; `DesktopBindingFitSeamTests` holds the
  one home, the resolver-anchored gate clause, the judgement's
  two callers by count, and the read-free bodies.

- **A restore leaves a member already in its remembered Space
  where it sits (#1387).** `restorePartitioning`'s record is a
  MEMBERSHIP; the live row is the order authority. On a
  bound-Desktop switch the restore runs while the departing
  Desktop's windows are still live in a same-named Space — the
  settle sweep folds them afterwards — and re-appending them
  re-ordered the row those folds then filed #1207's ranks
  against, `Space.remove` handing each track break away on the
  way (device, 2026-09-15: four own-track columns came back in
  re-track order and one column fewer).
  `ProfileRestoreOrderTests` ▸ `sameSpaceMemberIsLeftInPlace`
  holds it in track and in bsp, whose row takes the same door
  through the ranks alone; a cross-Space move keeps the append. The cost, stated:
  a same-Desktop profile round trip keeps the order the other
  profile left for members of a same-named Space — it used to put
  the recorded order back, scrambling the breaks as it did — and
  the #1230 promise is the MEMBERSHIP (`ProfileRestoreOrderTests`
  ▸ `reorderUnderBIsKept`), argued in `docs/design-decisions.md`
  ▸ *A profile switch restores that profile's partitioning*.

`ProfileAuthoritySeamTests` holds the first two as one-home
clauses, scoped to the doors' own bodies rather than to their
file.

## A file a newer build wrote is never overwritten (#2325)

**Write a format-stamped config file through its store's door,
which refuses a file a newer build wrote.** `GuiConfigStore.save`
(which asks `machine.json` and `bindings.json` too),
`ProfileManager.write` / `save` / `delete` and `MachineFileStore.save`
throw `NewerFormatOnDisk` over a `format` this build does not know,
and the palette and look libraries' save, delete and rename refuse
through the decode they start with (a restore's replace writes
only after discarding the file): the decoder refuses that file, so a
write would replace a setup it never read — on a synced config
folder, another Mac's. A sequence that writes something else first
refuses before it (the Lua adoption's ledger). A raw rewrite
beside the doors asks the one predicate,
`NewerFormatOnDisk.newerFormat(of:knows:)`, first, as the app-wide
strip does, unless it rewrites only below the current format by
construction, as `MigrationBackup` does. Every raw `.write(to:)` in
Core is filed with its reason — a config writer's with its
behavioural suite — in `ConfigWriterCensusTests`, so a new writer
reds until it is classified (`NewerFormatWriteRefusalTests`,
`NewerFormatWriteRefusalCallerTests`,
`NewerFormatLibraryWriteTests`).

**A newer file LATCHES its store read-only, and says so up front
(#2324 ruling 2).** The refusal is structure — the
`ConfigArtifact` and a profile's name — and the GUI narrates it
(`NewerFormatText`, #96). An error a user can cause gets an arm in
`NewerFormatText.detail`, whose fallback names no reason, and every
caller of it logs the raw error (#3992; the logging is review's).
Each store's newer file raises
`ConfigIssue.Kind.newerFormat`, a newer `gui.json` never reading as
unreadable; a newer profile is `ProfileBrokenCause.newerFormat`,
whose row greys Delete; and Settings greys every structured
Save on `KiwiCore.guiConfigWriteLatch()` — greyed from the
refresh's reading, refused from a fresh one at each commit door
through `staleDraftReason` and `writeLatchReason`, before any of
its writes (`NewerFormatLatchTests`, `NewerFormatSaveLatchTests`).
A Save into the page's profile asks that profile's
`KiwiCore.profileWriteLatch(_:)` at the same two places, while a
checklist's other profiles are refused at their own write doors
(#3993, `NewerProfileSaveLatchTests`). A new store with a format joins
`storeNewerFormats` and the census in the same change.

## A corrupt file is overwritten after a copy (#2324 ruling 13)

**A corrupt file — neither readable nor a newer build's — is
overwritten by its store's next write, after one copy lands in
this Mac's `migration-backups/` as `<path>.corrupt` (#2324 ruling
13).** Every door takes `CorruptFile` after its newer-format
refusal: `GuiConfigStore.save`, `MachineFileStore.save`,
`ProfileManager.clearForWrite` and each library's `keepCorrupt`
in its write; a new door takes the same call
(`CorruptFilePolicyTests`). The ruling's cost is
`docs/accepted-limitations.md`'s.

## A new file in the config directory answers the backup question

A backup carries an **allow-list, never a directory sweep**, and
the register is `ConfigArtifact` — one case per file, answering
where it lives, whether it travels, and why not when it does not.
`SetupBundle`'s doc comment argues the reasoning; the enum is what
the code reads. So **adding a file to `~/.config/KiwiDesk` owes a
case there and an answer to "does this travel?" in the same change
set** — a prose line alone leaves the code unchanged, and a case
alone leaves the reason unrecorded.

**`init.lua` travels and is replaced only on an explicit opt-in at
each end, never by default** — `SetupBundle.initLua` on export, a
restore's choice on the way back — and so takes no `ConfigArtifact`
case, which would pull it into `syncs` and into reset's discard. A
restore taking it is judged on the incoming file, and writes it
through the one `IncomingInitLua` writer and failure policy a sync
take shares (#2517, `BackupInitLuaTests`). A further file that
travels on request takes a case instead.

`travelsInABackup` is load-bearing rather than documentation:
`exportSetup` and the restore's discard both read it, so flipping
a case to `false` changes behaviour rather than only a test.

**A change that breaks the decoded shape of anything the bundle
carries bumps `SetupBundle.currentFormat` in the same change set,
and a breaking schema change to `Profile` or `GuiConfig` bumps
`Profile.currentFormat` or `GuiConfig.currentFormat`.** A
breaking `ColorPalette` (or `PaletteDocument`) schema change
owes TWO bumps — `PaletteDocument.currentFormat` for the
standing `palettes.json` AND `SetupBundle.currentFormat`,
because the bundle carries `[ColorPalette]` inline — and it
must also rule the exported-palette SIDECAR deliberately: a
bare `ColorPalette` file has no shape marker, sits outside the
migration census by ruling (#945), and like a backup is never
rewritten. #1517 was the first such change and is the worked
ruling: `palettes.json` and a bundle's inline palettes cross
through a `ConfigMigration` step that asks `stampBelow` for its
floor, while an imported sidecar is shelved IN MEMORY by the same
pure step (`ConfigMigration.shelvedPaletteColors`, called from
`PaletteStore.importPalette`), since there is no file stamp to
end on, and the import's filter to `ColorPaletteKeys.all` would
drop an unshelved file's bar colours whole (`KiwiShelfPaletteMigrationTests`
▸ `libraryCrossesOnce`, ▸ `bundlePalettesCross`, ▸
`sidecarImportShelves`). The next breaking palette change takes
the same three answers or argues a different one — and since
#1752 three more, because a look stores every colour path inline
(`ShelfLook.colors`): `looks.json`, a bundle's `looks` and the
`LookExport` sidecar.

**The look library is the palette library's twin (#1684) and owes
the same answers.** A breaking `ShelfLook` or `LookDocument`
change bumps `LookDocument.currentFormat` for `looks.json` AND
`SetupBundle.currentFormat`, which carries `[ShelfLook]` inline,
and rules the `LookExport` sidecar deliberately, as the palette
sidecar above was. Since #1740 that file states its `format`
(`LookDocument.currentFormat` when written) and carries its credit
beside the body: `LookStore.importLook(data:)` is its one reader,
refusing a newer file and crossing an older one in memory through
`ConfigMigration.lookExportSteps`, since the file is never
rewritten — so a `LookDocument.currentFormat` bump owes an entry
there lifting to the new format (`LookExportStepsCensusTests`), and
moves the site's copy with it (`site.md` ▸ the gallery's look
format). An
older build that saves the library drops each look's `author`,
`based_on` and `gallery_id`, which its decoder does not know:
accepted, since a
bump would make that build read the whole library as unreadable.
A look has a fourth home since #1740: the origin a pick records,
a whole `ShelfLook` in the settings (`TilingSettings.lookOrigin`,
`look_origin`) and in the shared look (`LookBody.origin`), so a
breaking `ShelfLook` change reaches profiles and `gui.json` too,
and an older build's save drops it, the same accepted trade. The
worn look's picture rides beside it, never in it (#3478):
`TilingSettings.lookWallpaper` (`look_wallpaper`) and
`LookBody.wallpaper`, never a `LookKeys` path, so it never changes
whether a look reads applied (`LookWallpaperWearTests` ▸
`appliedIgnoresIt`). A new place that names a picture in the config
folder's `wallpapers/` joins the one `namedWallpapers()` walk, or
cleanup trashes a picture something still wears; nothing scans for
a home left out, so that is review's. A picture worn with no saved
look naming it — the look picker's own-wallpaper wear (#3977) and the
tour's wallpaper button (#4115) — is
kept by the screens the sweep also reads (`shownWallpapers()`,
never the `namedWallpapers()` walk, which a Remove trashes past), and
by its grace from the last press, which `lookWithOwnWallpaper`
restarts because a hash-named file is never rewritten, so a new such
door draws through it; a door that clears or replaces the live
`lookWallpaper` leaves its old picture to the sweep and never
trashes it eagerly, since another Desktop may still show it
(`OwnWallpaperWearTests`). A picture KiwiDesk drew is
told apart by its stored mark alone (`LookWallpaper.drawn`, #3925):
a path that draws or extends one matches that case, never a user's
picture (`LookDrawingConnectTests`). A drawing is drawn in the
colours of the shipped look its mark names, whichever look holds it,
an edited copy or an own look included, and draws nothing where no
shipped look has that name; never in the holder's or the live colours
(owner, 2026-12-18, #4048, `UseCurrentDrawingTests` ▸
`editedCopyTakesTheShippedColours`, `UseCurrentDrawingTests` ▸
`unknownMarkDrawsNothing`). The mark stores a shipped
look's name, so renaming a shipped look owes a `ConfigMigration`
step reaching it in every home of the wallpaper, or its copies stop
drawing in silence. A binding whose `lua` is exactly
`look.apply("…")` stores one too, and a saved look may already hold a
name that becomes bundled, by a rename or a new look: it takes a free
one, and its shortcuts follow (`LookNamesMigrationTests`, #3927). Read a screen's picture through
`KiwiCore.wallpaperName(_:on:)`, and hand its `DisplayID` form an
`asWorn(_:)` value, never the stored one: a drawing's keys are
slots, and a user's pictures are numbered for the screen count they
were stored at (#3954, `LookWallpaperNumberTests`). That count is the
highest number held, so a writer that may drop the last entry keeps it
through `LookWallpaper.filled(_:upTo:)`. A Settings tile alone shows
entry 1, as a thumbnail that says nothing about a screen. A
user's pick goes through `ShelfLook.pick`, never `apply` beside
it, or the credit Share and Save read goes stale
(`LookOriginTests`, `LookOriginSaveTests`); a new pick door is
review's, since nothing scans for one.
**A look's `gallery_id` is this Mac's record of a gallery
install (#1740)**: `KiwiCore.installGalleryLook` is its one
setter, every other door that brings a look in reads files
through `LookStore.importLook(data:)`, whose `LookExport.credited`
drops one, and an exported file leaves it behind (`uncredited`),
so a forged id never reaches Share's `based_on`
(`LookLinkInstallTests`). A new door that brings a look in takes
that reader or clears the id itself.
**And a look stores setting PATHS
and their wire spellings as data** (`LookKeys`): renaming a key
or value a look carries — any path in `LookKeys.all`, since
#1752 any colour path in `ColorPaletteKeys.all`, and a field
inside a stored value such as `gap.global`'s `{outer, inner}`
(#1739) — owes the `ConfigMigration` crossing a stored value
owes (§5), reaching every home of a stored look named above — since
`ShelfLook.apply` and `ShelfLook.admitted` skip a path they do
not know, an unmigrated rename drops the user's styling
silently. `LookKeysCensusTests` reds the rename — the motion paths
through its frozen wire list (`LookKeysCensusTests` ▸
`motionWirePathsAreFrozen`), since `LookKeys.motion` is derived
from `AnimationSettings`' keys; the migration crossing is review's.
**The KiwiDesk-Looks gallery refuses a look file its own
`schema/keys.json` does not describe** (KiwiDesk-Looks#27). Its
sync merges `kiwidesk look-schema` into that file on each
published release (#3892), so a new path, case or wider range
needs nothing here. A change the sync cannot make moves that
repository in step before the release ships: the look format, the
exported file's keys, and a path, case or Automatic colour that
leaves, which owes a retirement there (`retired_style`, a
`lookcheck.py` format gate) (`LookGalleryContractTests`). The sync
reports a narrowed range or a gone case on its pull request, which
review reads.
**A stored `AnimationSettings` field joins every look and the
shared look by that derivation (#2176)**, so adding one is a look
change too, and a shared look missing it owes
`settleSharedMotion` its value; **a bundled look, the tour's paint
and its Revert carry `LookKeys.styling` alone**, never motion
(`LookMotionTests`, `LookCatalogSeamTests` ▸ `glassReadsTheStarter`).
**A further input to the bundled looks joins
`BundledLooksMemo`'s key**, which holds their answer per screen
sizes (#2993, `BundledLooksMemoTests`), and a file newly under the
catalog joins `LookCatalogSeamTests` ▸ `catalogReadsNoHost`.

The format bumps above are the obligation the format integers
rest on: `<=` is decoder tolerance rather than a compatibility
shim, so an older config or backup is accepted — which is right,
and which silently becomes a lie the first time a `GuiConfig`,
`Profile` or `ColorPalette` field is renamed. §5 actively
encourages that rename, so the bump is the reader's
responsibility here. **Every shape a step reaches owes one test
through `ConfigMigration.migrated` from the format the last
release shipped, floor or no floor, never a direct call alone**:
a direct call runs the step whatever the stamp says, and proves
nothing about the bump (`ScrollDurationMigrationTests` ▸
`bundleProfilesMigrate`). `ConfigMigrationFloorCensusTests` is
the backstop for one spelling of a dropped bump — a floor past
its shape's `currentFormat` — and is blind to a floor equal to
an un-bumped one. It reads a floor's shape from its name, so a
`static let` floor in a `ConfigMigration+` file ends in
`BundleFormat`, `GuiFormat`,
`LookFormat`, `PaletteFormat` or `ProfileFormat`
and is an integer literal; a floor kept in a table owes that
census a reader of the table, as `MachineConfig.moves` has.

**A long-lived release branch keeps every `currentFormat` above
`main`'s (#2265).** `needsMigration` stops at the stamp, and a
step with no floor of its own runs only below it — so a 2.x patch
on `main` that takes a number the release branch already spent
stamps its files past the release branch's step, which then never
runs there. At each `main` → release sync, a bump on either side
moves the release branch's `GuiConfig`, `Profile`, `SetupBundle`,
`PaletteDocument` and `LookDocument` formats above `main`'s, and
the merge re-numbers the release branch's steps rather than
reusing a number `main` stamped. Nothing guards it: the two
branches are never in one tree.

When removing an old migration from `ConfigMigration`, the removal
advances the supported format floor: files below the floor are
refused explicitly rather than silently failing (#902).

`SetupBundleTests.theAllowListIsPinned` guards the bundle's own
shape in both directions, by reflection over its stored
properties: a property ADDED has to argue for itself, and one the
hand-written composer OMITS reds too. Weaker forms of that guard
were tried and proven blind — asserting the written file's keys
alone misses the omission, and re-encoding the struct misses it as
well, `JSONEncoder` omitting a nil Optional.

What no guard can see is the step before: a **new store** whose
file never became a `ConfigArtifact` at all. `SetupBundleArtifactTests`
narrows it — the register is checked against what an export
carries, and against a live config directory — but nothing can
enumerate the files a future store will write, and the symptom is
a user moving Macs and silently losing whatever it held. `palettes.json` is the worked case, and it
nearly was that symptom: applying a palette writes its colours
into `gui.json`, so the current *look* travelled while the saved
*library* would have been left behind.


**A file that means something on this Mac alone lives in
`MachineLocation`'s folder, never in the config folder, which a
user may sync to another Mac (#2324, `CoreInitPathTests`).** The
socket, the lock and the arrangement snapshots are runtime and
take no case; any other file KiwiDesk keeps there answers the
backup question in `ConfigArtifact`, `livesOnThisMac` and never
travelling, as the migration copies do (`SetupBundleArtifactTests`
▸ `liveMachineDirectoryIsAccountedFor`) — save one that travels as
the bundle's OWN field, as `bindings.json` does (#2324 ruling 12),
so a restore replaces that file whole and never one beside it
(`DesktopBindingsFileTests` ▸ `restoreWritesBindings`).

**A `GuiConfig` leaf that means something on this Mac alone moves
into a `MachineFile` — `machine.json`, or `bindings.json` for a
leaf that travels — by one `MachineConfig.moves` entry, and is
composed and split in `GuiConfigStore` alone (#2324).** The
in-memory `GuiConfig` keeps the field, so the draft, the diff and
the census stay as they were; the leaf joins
`GuiConfig.machineLocalFields`, which the `gui.json` coder skips
(`MachineConfigTests` ▸ `registerMatchesTheFile`,
`guiEncodingSkipsTheLeaves`). The move entry is what both the
carry ahead of the migration and `migratingMachineLeavesOut` read,
so a strip never removes a leaf the carry did not take first —
append an entry with its format bumps, never edit one that shipped
(`MachineConfigTests` ▸ `legacyMemoryIsCarried`,
`failedCarryKeepsTheCopy`). The carry reads values every OTHER
step has rewritten, or a leaf of an older shape is stripped
before it can decode (`DesktopBindingsFileTests` ▸
`oldShapeIsCarried`). A write of this Mac's leaves alone
writes no `gui.json`; a live leaf is stamped into ANY write only
once the session adopted the stored one, through the one stamp
read every writer takes (`persistedDesktopSpaces`,
`DesktopSpacePersistenceWiringTests` ▸
`unadoptedMemorySurvivesTheQuit`, `unadoptedSaveKeepsTheMemory`);
`machine.json` never answers `isGuiManaged`. A leaf born in
`machine.json` has no `moves` entry and no `ConfigMigration`
route, so a change of its shape gates on `MachineConfig`'s format
inside its decoder, dropping the old leaf whole, never reading a
bad value: `desktop_area_spaces`, keyed `C/N#id` since format 4
(#3647, #3644, `AreaDesktopMemoryPersistenceTests` ▸
`olderAreaMemoryIsDropped`).

**A followed sync folder is a mirror, and a change it brings is
answered with no write (#2324 slice 3).** What crosses is decided
by `SyncPlan` over content hashes against `SyncLedger`, never by
date, and a pass where both sides changed one file copies nothing
(`SyncPlanTests`, `SyncFollowTests`). A file follows the folder
when its `ConfigArtifact` answers `syncs`, read off the register,
so a new travelling store syncs with no second list. A change
that came in enters through the one `adoptSyncedChange`; while
`sync.adopting` is raised no machine event writes a synced file. A
new Core writer of `gui.json` or a profile is ruled in
`SyncWriterCensusTests` — a machine event stands down on the
door and joins `SyncDoorTests` — in the same change. A path that
rewrites a whole side runs inside `pausingSync`, so no pass copies
it half-done, and one that is no Compare and Copy (a reset, a
restore) forgets the agreement, so the next pass copies nothing
until the user picks a side.

**State about THIS MAC that is no file stays out of the register,
in the app's defaults.** What a Mac has run and read — the "What's
new" record (`WhatsNewRecord`, #1542), the tour's progress, the
appearance choice — describes the machine, not the setup, and a backup
restored on another Mac must neither replay nor swallow it. Such
state never moves into the config folder "for consistency" and
never joins `ConfigArtifact`.

## A screen is never left with zero spaces (#1175)

A connected screen the space→display resolution leaves empty
gets one numbered space seeded — in `StarterAllocation`'s first
layout for that screen, pinned to it so the next resolve keeps
it — by `healEmptyDisplays`. Heal, never refuse; the argument is
`docs/design-decisions.md` ▸ Profiles ▸ *A screen left with no
space is healed*. The obligations:

- **A relocation ends in the heal.** The resolve, total or
  scoped (#3578), carries it at its tail, before relocation is
  judged for the float re-anchor, so a reused seed the precedence sent to main and
  the heal sent back has not moved (`EmptyDisplayHealSeamTests`
  ▸ `healPrecedesTheReanchor` holds the order, since no unit
  fixture can observe the re-anchor); `move_space_to_display`,
  the one verb that relocates beside the resolve on purpose,
  calls it itself. A new relocation path routes through the
  resolve or calls the heal — `EmptyDisplayHealSeamTests` ▸
  `healHasTwoCallers` is the census of who may spell it.
- **The ledger names the heal's seed, and a declaration retires
  it.** `healedSpaces` is keyed by monitor fingerprint, written
  by the heal file and cleared by the #634 reset
  (`EmptyDisplayHealSeamTests` ▸ `ledgerHasTwoWriterFiles`); the
  one Space drop, `forwardWindows(of:to:)`, forgets an ended
  seed's entry through `forgetHealSeed` (`HealSeedSaveTests` ▸
  `endedSeedLeavesTheLedger`), and a reader asking whether a live Space is still the heal's takes
  the one `isStandingHealSeed` — unpinned, or pinned to its key
  and laid out there — never the ledger's values bare, which name
  a seed long gone or one the user has made theirs
  (`HealSeedSaveTests` ▸ `repinnedSeedIsSaved`,
  `movedSeedIsSaved`). A pin
  reset — a re-dock onto the live profile's own set, a config
  reload — keeps the seed's pin, since it is temporary (below),
  so the seed stays on its screen in its own layout
  (`EmptyDisplayHealTests` ▸ `reapplyReusesTheSeed`); the ledger's
  reuse re-pins a seed that lost its pin, a held one's included,
  rather than minting another. A Load of the live profile keeps
  it (`EmptyDisplayHealTests` ▸ `profileDoorSeeds`); a profile
  CHANGE holds it with windows and drops an empty one, and the
  heal seeds afresh (`TemporarySpaceTests` ▸ `switchHoldsIt`). And every door
  that declares it — the three apply doors (the profile, the
  composed Standard, the GUI draft) with the set they make
  authoritative, and `addToProfile`, the live-write door's add —
  calls `retireHealedSpaces(declared:)`
  (`EmptyDisplayHealSeamTests` ▸ `retireHasItsDoors` is the
  census): once declared it is the user's, and the heal seeds
  BESIDE it rather than pulling it back over their placement
  (`EmptyDisplayHealTests` ▸ `declaredSeedRetires`).
- **The seed is a temporary Space from birth (#3802).**
  `isTemporary` does not exempt it, so every #1790 obligation
  below reaches it: no arrangement write takes it, a pin reset
  keeps its pin, a switch or an unplug holds it while it has
  windows, and an empty one deletes itself
  (`HealSeedTemporaryTests`). It joins a profile only by a
  deliberate act: a `save_profile` that creates the profile
  (#3807, below), Settings ▸ Spaces' add, or the New Screen
  Setup window's Use and Copy…, which add the seed the
  window drew (`NewScreenSetupScreen.seed`, read through the one
  `newScreenSetupScreens`) — into the file ahead of a load,
  through `addToProfile` where the profile is live. The window
  draws a seed only where the picked profile neither puts a Space
  nor declares the seed's number, so the Standard draws none.
  Later and Dismiss leave it temporary, and a profile Space the
  window's arrangement puts on its screen replaces it
  (`HealSeedNewScreenSetupTests`). Never give the seed a state of
  its own beside temporary.
- **Twins stand down.** Two screens with one fingerprint — a pair
  macOS left unnumbered (#3496) — are ones a pin cannot tell apart; the
  heal mints once for the pair and refuses to mint again for the
  twin the pin cannot reach (`EmptyDisplayHealTests` ▸
  `twinsMintOnce`) — while a seed that keeps its screen's pin
  but was moved off by hand is the user's, and that screen owes
  a fresh one (`EmptyDisplayHealTests` ▸ `movedSeedIsTheUsers`).
- **A fixture that connects two screens and gives one no space
  is asserting on a state the heal removes** — a whole-map
  emptiness assertion downstream of the resolve reads the seed
  as a phantom, so assert per key instead, as
  `SecondarySwitchTests` ▸ `secondaryNeverSelects` does since
  #1175.

## A Space is never left without a screen (#1994)

The mirror of #1175: a Space some door creates by an id nothing
declares — `focus_space`, `move_to_space`, `set_mode`, an app
rule, the restart's temporary replay — never reached the total
resolve, so it had no `spaceDisplay` entry, no chip, no
`activeSpace(on:)` and no slide. The obligations:

- **Place only the unplaced.** `placeUnplacedSpaces` assigns
  each Space with no screen through the resolve's own
  `SpacePlacement` precedence and touches no other Space — the
  scoped door the #3578 section below requires
  (`UndeclaredSpaceDisplayTests` ▸ `placementKeepsAHandMove`).
  Adding a Space empties no screen and relocates none, so it
  owes neither the heal nor the float re-anchor.
- **The net is the head of `retile()`**, beside the held and
  temporary retire, since every membership change retiles
  (`UndeclaredSpaceDisplayTests` ▸ `setModeTargetHasAChip`). A
  path that reads a new Space's screen BEFORE its own retile
  places it first: the switch ahead of `spaceSlideIntent`
  (`UndeclaredSpaceDisplayTests` ▸ `firstVisitSlides`), the one
  `followSwitch` likewise, a launch follow's rule Space included
  (`UndeclaredSpaceDisplayTests` ▸ `launchFollowSlides`), the one
  `fileMembership` ahead of the float re-anchor, and boot ahead
  of its activation — those two read `NSScreen` and the
  frontmost app, which no fixture pins, so they have no test;
  `TemporarySpaceRestartTests` ▸ `restartPlacesUnpinned` holds
  only that the replayed Space comes back placed.
- **A gate asked before the Space exists is told where it WILL
  lay out**, through `landingDisplay(of:)` — the sticky gate on
  a move to an undeclared id (`UndeclaredSpaceDisplayTests` ▸
  `stickyGateKnowsTheLanding`), so a refused move still creates
  nothing.

## A hand move holds through a door that changes no screen (#3578)

**A door that changes no screen places only the Spaces it
touched**, through `resolveSpaceDisplays(of:)` — a pin its pinned
Space, a delete or a retire none, the heal and the float
re-anchor still running — or `placeUnplacedSpaces` for a Space it
created. The total `resolveSpaceDisplays()` re-places every Space
from the pins, which reverts `move_space_to_display`, so it is
for a screen change, a profile apply, a config or Settings apply,
a screen setup's claim, boot and the #634 reset; a new caller is
one of those or takes the scoped door, and joins
`SpaceResolveCallerSeamTests`' census with its reason
(`PinKeepsMovedSpaceTests` ▸ `pinOfAnotherSpaceKeepsTheMove`,
`deleteKeepsTheMove`, `retireKeepsTheMove`;
`PinKeepsMovedSpaceTests` ▸ `screenChangeReresolves` is the
control).

## A screen-count change settles before it chooses (#1612)

macOS reports an in-between screen layout on some transitions
(the Vision Pro disconnect measured on the issue), so a report
that changes the screen COUNT resolves the Spaces onto the
reported screens at once and OWES the profile choice to
`settleMonitorChange`, re-armed per report. The obligations:

- **Resolve now, decide later — and move windows once.** The
  report's own step is the resolve and the bars (the #1175 heal
  and the re-home never wait); the profile choice, the
  `monitor_change` event and the one retile belong to the settle,
  and the event's trailing retile stands down while it is owed
  (`MonitorChangeSettleTests`). A Space the in-between report
  seeded for a screen that never settled is retired there when
  empty (`retireOrphanedHealSeeds`, in the heal file per the
  ledger rule above); one with windows is temporary, so the
  settle's choice holds it.
- **Every profile apply supersedes a pending settle.**
  `apply(profile:)`, `apply(composed:)` and `handleMonitorChange`
  call `supersedeMonitorSettle()` first, which drops the owed
  choice and still fires the owed `monitor_change`, so a
  `load_profile` inside the wait is never undone when it fires
  (`MonitorChangeSettleTests` ▸ `loadInsideTheWaitStands`). A
  profile door that reaches none of the three owes the call.
- **The focus a vanished screen owes is read with the settling
  screens and paid at the settle (#3644).** The first report keeps
  the focused window and its screen in the one
  `StateCoordinator.settling` value (`noteSettling`), written and
  cleared whole; the settle asks `unplugFocusStanding` before its
  profile choice, a #3191 restore follow the choice paid outranks
  it (`SettlingReading.restoreFollowed`), and it pays through `followSwitch` in place
  of the settle's own retile (`UnplugFocusTests`). Only a
  screen-count change owes it, since a same-count swap hands the
  screen's number to a stand-in, and a twin's screen reads as
  connected while its twin is (#3496).
- **Pick no Space from a Desktop reading while a returning screen is
  unsettled (#3860).** macOS sends that reading about half a second
  ahead of the display report (traced 2026-12-11, macOS 27.2),
  while every Space still lays out on the old screens, so a pick
  there avoids the Space the user is in. Ask the one
  `desktopsRearranged(in:)` before an arm of `handleDesktopChange`
  picks, files a departure or loads a profile, and show what a
  returned screen remembers only once the Spaces are placed
  (`showReturnedScreens`, after the profile choice). Read a gone
  screen's UUID from `DesktopMemory.connectedScreens`, never from
  macOS, which names none, and have a fixture answer nil for it too.
  File the Desktops on screen only where a change is observed: boot,
  a display report that changes the screens (`noteScreens`, since an
  unplug sent no Desktop change in that trace), a Desktop switch, and
  the settle, ahead of its profile choice (`settlingReturns`). A
  profile apply never files them: a Lua hook can load a profile
  inside the switch handler, which files its own reading
  (`ScreenChangeBaselineTests`, `ReplugFocusTests`,
  `ReplugAreaTests`).
- **Ask `monitorSettlePending`, never the scheduler slot.**
- **A fixture settles inline, never skips the step.**
  `makeTestCore` pins `timings.monitorSettleDelay` to nil, which
  runs both steps with only the wait removed; a seam that
  decided at once would test a sequence production no longer
  takes.

## A switch holds what it does not name (#1507, #1790)

A switch — any apply that changes the live arrangement — carries
each live Space the incoming arrangement does not declare by name,
and that still holds windows, as a **held** Space rather than
letting the prune forward it; the argument is
`docs/design-decisions.md` ▸ Profiles ▸ *An unplugged screen's
Spaces are held, not forwarded* and *Every switch holds what the
incoming arrangement does not name*. The obligations:

- **The hold's machinery has one home.** Holding, reclaiming,
  re-filing, retiring and ending live in the `KiwiCore+HeldSpace*`
  files — `KiwiCore+HeldSpaceOrder.swift` holds the naming walk
  and the batch's placement, `KiwiCore+HeldSpaceReads.swift` the
  read-only predicates and captured views, and
  `KiwiCore+HeldSpaceBoot.swift` the restart's plan (#1646),
  `KiwiCore+HeldSpaceFocus.swift` the focus trackers a move keeps,
  `KiwiCore+HeldSpaceDoors.swift` the apply doors' and the
  no-apply arms' calls into the hold, and
  none of them writes a hold; write
  `StateCoordinator.heldSpaces` in `KiwiCore+HeldSpaces.swift`
  alone, and add a new way into or out of a hold there — a caller
  elsewhere calls it, as the #634 reset
  (`forgetHeldSpaces`) and `delete_space` (`endHold`) do
  (`HeldSpaceTests` ▸ `deleteEndsHold`). Nothing scans for a
  second writer; review is the check.
- **End a hold by going home, by emptying, or by the reset —
  never by a Load.** A Load is the user trying an arrangement,
  the case the hold exists for, so no apply door forgets holds;
  its prune keeps every held Space and drops the empty undeclared
  ones (`SwitchHoldTests` ▸ `loadEndsOnlyEmptyHolds`).
  `delete_space` ends one because it forwards its windows first,
  and the bar's Delete never reaches one: `spaceIsDeletable`
  refuses a held Space.
- **Hold on every SWITCHING apply, whatever its cause, for the
  screen a Space LIVED on.** Both apply doors hold through
  `holdDepartingSpaces` when the arrangement changes — a Load, a
  Desktop binding, a monitor change, a composed Standard — through
  the one `holdAndPrune`, and never on a re-apply. A Space on a
  connected screen is held only through the one `holdsUnnamed`:
  the incoming arrangement does not name it, and it is temporary
  or the outgoing arrangement declared it — a heal seed is
  temporary and held (#3802); an `init.lua` Space is forwarded
  instead, since the next load re-creates it empty from `init.lua`
  (`SwitchHoldTests` ▸ `loadHoldsAndReturns`, `SwitchHoldTests` ▸
  `emptyUnnamedDrops`, `SwitchHoldTests` ▸ `standardHoldsLeftovers`,
  `SwitchHoldTests` ▸ `undeclaredSpaceIsForwarded`). The screen is its
  pin, else `StateCoordinator.settlingScreens` — recorded by the
  event arm at the first report of a screen-count change, before
  that report's resolve moves an unpinned Space, and cleared by
  the settle and by `supersedeMonitorSettle` — else the screen it
  lays out on now, so an unpinned Space is held too
  (`HeldSpaceTests` ▸ `unpinnedSpaceIsHeld`). The hold runs ahead
  of the prune and of any pin adoption, while `spacePins`, the
  icons and `liveArrangement` are still the departing
  arrangement's (`HeldSpaceTests` ▸ `unplugHolds`,
  `HeldSpaceTests` ▸ `heldIconIsTheDepartingOne`,
  `SwitchHoldTests` ▸ `standardHoldsTheGoneScreen`); a door tops
  up the digit rows only for a hold it renumbered, since the
  top-up writes `gui.json` (`SwitchHoldTests` ▸
  `unrenumberedHoldWritesNoRow`). Which apply switches is
  `recordOutgoingPartitioning`'s answer, which both doors read,
  and a new apply door owes the same hold on it.
- **A held id is never a declared one.** Every door that makes a
  Space set authoritative — `apply(profile:)`,
  `apply(composed:)`, `returnHeldSpacesWithoutApply` — calls
  `reclaimHeldNames` FIRST, which moves a held Space the set
  declares to a fresh number unless it is about to go home under
  that very name (`HeldSpaceTests` ▸
  `claimedHeldNumberIsReclaimed`); a new such door owes the call.
- **A hold and a reclaim keep the held Spaces' order (#1664).**
  Both walk in bar order — never over the `heldSpaces`
  dictionary, whose order is the hash's — the hold naming through
  the one `KiwiCore.orderedHeldNames`, and both place the batch
  with
  `placeHeldBatchLast`, which a named Space kept behind a
  renumbered one needs (`HeldSpaceOrderTests` ▸
  `holdKeepsTheOrder`, `HeldSpaceOrderTests` ▸
  `reclaimKeepsTheOrder`, `HeldSpaceOrderTests` ▸
  `namedSpaceFollowsTheBatch`). Only the hold renumbers for the
  order, where the prune drops the old numbers; a reclaim
  renumbers a declared id alone, since nothing there would drop
  an undeclared one — and the Space drop has one home
  (`SpaceForwardingSeamTests` ▸ `removeSpaceHasOneHome`), so a
  reclaim that renumbers more routes through
  `forwardWindows(of:to:)`, never a retire beside it.
- **A renumber takes `SpaceID.nextNumber(past:)` over every live
  id, never `smallestFreeNumber(among:)` and never the declared
  set alone.** A Space the prune is about to drop still exists,
  and numbering into it merges. `HeldSpaceTests` ▸ `unplugHolds`
  and `HeldSpaceTests` ▸ `claimedHeldNumberIsReclaimed` pin
  renumbers, but on fixtures whose live set has no gap, where the
  rules agree — a swap between them is review's to refuse.
- **A minted Space avoids every name (#1790).** A new Space's
  number — the empty-display heal's seed, a Space chip's New
  Space — comes from the one `KiwiCore.mintedSpaceNumber`, whose
  taken set is every live id, every Space a remembered window
  will come back to, every declaration a later apply re-creates
  and every number the heal's ledger names; a minting path beside
  it would file a returning window into its new Space, be
  re-declared over or read as a seed
  (`SpaceChipLifecycleRowsTests` ▸ `newSpace`,
  `HealSeedSaveTests` ▸ `mintSkipsTheLedger`). And "this Space
  holds nothing" is the one `spaceHoldsNothing`, which the held
  retire and the chip's Delete both ask (`SpaceChipLifecycleRowsTests`
  ▸ `hiddenWindowHolds`).
- **A held Space goes home only into the arrangement it left.**
  `returnsHome` asks for its screen back, the incoming
  arrangement equal to `HeldOrigin.arrangement` (#1230:
  arrangements never merge by name) and that arrangement
  declaring the origin name; otherwise it stays held, pinned to
  its screen (`HeldSpaceTests` ▸ `replugRefiles`,
  `HeldSpaceTests` ▸ `refileOnlyIntoTheOrigin`). One back under
  its own name takes the returning profile's mode. Both apply
  doors call `refileHeldSpaces` after their pins, and the
  monitor-change arms that keep the live profile (`.exact`,
  `.countDefault`) run no apply and call
  `returnHeldSpacesWithoutApply` instead; the Lua-owned `.none`
  arm only places Spaces and returns nothing, by ruling. A new
  door owes the call. The composed door and the no-apply arms
  have no clause.
- **A switching apply's #1230 restore places a remembered window
  even out of a held Space (#1790, reversing #1728).** The hold
  keeps only what the incoming arrangement never saw, and a held
  Space the restore empties retires at the next retile
  (`HeldSpaceRestoreTests` ▸ `memoryPlacesRememberedWindows`,
  `HeldSpaceRestoreTests` ▸ `replugRestoresFromMemory`). A path a
  switching apply runs that moves windows across Spaces takes no
  exemption for a held Space's members.
- **A restore that empties the active Space of its focus is
  followed (#3191).** `restorePartitioning` returns the
  `RestoreFollow` it owes, and each apply door hands it to the
  one `retileFollowing` IN PLACE of its own retile: the landing
  Space is activated ahead of the door's pass, never after it,
  which would park the moved window for a switch to bring back
  (the launch follow's #1599 rule) — re-judged there, since the
  mode loop, the pins and `refileHeldSpaces` ran since the
  restore — and pays it through `followSwitch`, never a copy of
  its steps. A bound Desktop switch's apply (`.event`) follows
  nothing, its handler activating the arriving Space itself
  (`RestoreFollowTests`). A new apply door that restores owes the
  same hand-off, and the result is never discarded.
- **Retire at the head of `retile()`.** `retireEmptiedHeldSpaces`
  runs there because a membership change retiles; a path that
  empties a held Space without a retile owes the call
  (`HeldSpaceTests` ▸ `emptiedRetires`, which empties it of a
  live member; `HeldSpaceMemoryTests` ▸
  `holdCarriesTheHiddenWindow` keeps one held by a hidden window
  alone — the away clause has no test). The retire's remembered
  clause only KEEPS a hold: begin a hold only for a Space with live
  or up-away members, since a remembered-only Space may hold
  nothing but a stale `.restored` filing and would sit empty in
  the bar (`HeldSpaceMemoryTests` ▸ `rememberedOnlySpaceIsNotHeld`).
- **A renumber carries every remembered window (#1669).**
  `moveMembers` re-points each `rememberedSpaces` entry naming the
  old id through `renameRememberedSpace` — up or not, a hidden
  app's included — keeping the kind and the #1207 rank and
  resetting the break provenance, never through `refileAway`,
  which spends the rank on a one-window move; and both renumbers
  count remembered ids as taken, so the new number names no
  remembered row (`HeldSpaceMemoryTests` ▸
  `holdCarriesTheHiddenWindow`, `HeldSpaceMemoryTests` ▸
  `reclaimCarriesTheHiddenWindow`, `HeldSpaceMemoryTests` ▸
  `upAwayWindowKeepsItsRank`, `HeldSpaceMemoryTests` ▸
  `renumberSkipsARememberedNumber`, `HeldSpaceMemoryTests` ▸
  `reclaimSkipsARememberedNumber`).
- **A hold crosses a restart in every snapshot, and boot holds
  it again ahead of the replay (#1646).** The record rides its own
  `SpaceRecord.held` — the origin and the windows it holds that
  are not members — which `StateCoordinator.snapshot()` and the
  in-place capture write, so a quit, the crash autosave and an
  in-place restart all carry it (`HeldSpaceRestartTests` ▸
  `everyCaptureCarriesHolds`); a capture that rebuilds a record
  passes it on. Its keys are a stored cross-version shape
  (state-and-layout-snapshots.md; `HeldSpaceRestartRecordTests` ▸
  `storedKeysArePinned`), decoded on its own
  (`HeldSpaceRestartRecordTests` ▸
  `unreadableRecordCostsOnlyItself`). `arrangeBootDesk` runs
  `restoreHeldSpaces` BEFORE `restore` — the one Space a restore
  creates, through `restoreHolds` — and `settleHeldSpacesAtBoot`
  after it, which re-files through `refileHeldSpaces` like a
  reconnect and, with no arrangement live, pins nothing, as the
  `.none` arm (`HeldSpaceRestartTests` ▸ `plainRestartKeepsHolds`,
  `HeldSpaceRestartTests` ▸ `bootDockedRefiles`,
  `HeldSpaceRestartRecordTests` ▸ `noArrangementKeepsTheHold`,
  `HeldSpaceRestartRecordTests` ▸ `standardBootPinsTheHold`,
  `InPlaceRestartNoMotionTests` ▸ `heldSpace`,
  `HeldSpaceBootWiringTests`). The boot renumber is the reclaim's
  rule on a record, spared by the one `goesHomeInPlace`: a held id
  a declared, live or RECORDED Space takes moves past all of them,
  since a recorded one would merge two records' windows
  (`HeldSpaceRestartTests` ▸ `declaredHeldIDIsRenumbered`,
  `HeldSpaceRestartTests` ▸ `renumberSkipsRecordedNumbers`,
  `HeldSpaceRestartTests` ▸ `ownNameGoesHome`). Nothing drops a
  hold at the replay: its unscanned windows are remembered there,
  and `retireGoneRestoredFilings`, AFTER the away seed, drops only
  the filings — in any Space, held or not, since a stale one
  greys a Space's Delete for good (#1790,
  `HeldSpaceRestartJudgeTests` ▸ `goneFilingFreesAPlainSpace`) —
  the per-window `readWindowSpace` reads as `.gone`,
  leaving the end to the retire — never the Desktop census,
  which lists user Desktops alone. Measured 2026-09-28 on macOS
  27.0 (`SLSCopySpacesForWindows`, selector 0x7): a hidden app's
  window and a minimized one read hosted, a closed one reads no
  Space; that away, fullscreen and still-launching windows read
  hosted is reasoned, not measured (`HeldSpaceRestartJudgeTests` ▸
  `hiddenMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `awayMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `lateMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `fullscreenMemberKeepsTheHold`, `HeldSpaceRestartJudgeTests` ▸
  `goneWindowsRetireAfterBoot`). An unanswered read marks that
  filing in `unjudgedFilings`, and the snapshot does not carry a
  marked filing again, so a closed window holds a Space across
  one restart at most — a filing the judge never read, a later
  hold's included, still rides (`HeldSpaceRestartJudgeTests` ▸
  `unjudgedFilingIsNotCarriedAgain`). A return that is not in
  place re-points EVERY window remembered in the held Space —
  not only the away ledger's — at the origin, or an arrival
  re-creates the retired id as an ordinary Space a save captures
  (`HeldSpaceRestartJudgeTests` ▸
  `homeReturnRepointsTheHiddenWindow`; a live replug into a saved
  profile is re-filed by #1230's record as well, and one into a
  Standard has no clause). Those re-pointed windows return
  UNORDERED: `refileAway` drops the slot rank, since a rank means
  something only in the Space it was taken in and two Spaces'
  rank families must not merge (`renameRememberedSpace`, #1669).
  A snapshot records the arrangement it was captured under
  (`StateSnapshot.arrangement`), and a replay under ANOTHER leaves
  the modes of the Spaces the live one declares: a record's mode
  was the other arrangement's Space of that name, the #1230 merge
  in a single field (`HeldSpaceRestartTests` ▸
  `foreignSnapshotKeepsDeclaredModes`); under the same one a
  runtime mode still survives (#633, `HeldSpaceRestartTests` ▸
  `sameArrangementReplaysModes`).
  `livingRememberedSpace` keeps not gating a `.restored` target
  by ruling (#1010): the replay files before Spaces exist. The
  #634 discard deletes the files and keeps the live holds
  (`HeldSpaceRestartRecordTests` ▸ `tierOneKeepsLiveHolds`).
- **A reload leaves a held Space's mode alone.**
  `resetDeclarativeState` skips it, since no config redeclares it
  (`HeldSpaceTests` ▸ `reloadKeepsHeldMode`); the same holds for
  any other mode reset that walks the live Spaces.
- **An arrangement WRITE reads `capturedSpaces` and
  `capturedPins`, never `state.workspaces.allSpaces` or
  `spacePins`.** A write recording which Spaces exist, what they
  hold, their modes or their pins — `save_profile` through
  `liveCapture` (which also drops a caller's modes for a
  Space it did not capture), the #1230 record, the sidecar
  mirror, the Settings draft (`overlayLiveProfileState`),
  `guiConfigSeed`, a Settings Save's live net and its modes —
  must not capture a held Space, and a new capture site owes the
  same routing (`HeldSpaceTests` ▸ `captureExcludesHeld`,
  `HeldSpaceTests` ▸ `draftExcludesHeld`, `HeldSpaceTests` ▸
  `keepDropsHeldPins`). The Settings Save's own prune keeps held
  Spaces it never listed (`HeldSpaceTests` ▸
  `settingsSaveKeepsHeld`). `CapturedSpacesCensusTests` is the
  census: it counts every `workspaces.allSpaces` read in Core's
  `Profiles/`, the `App/KiwiCore+Gui*` files and
  `Sources/KiwiDesk/Settings` against a reasoned register, so a
  new reader there reds until it is classified — and it cannot
  see a capture site outside those roots, nor one that reads
  `spacePins` raw. `topUpDigitShortcuts` reads `allSpaces` by
  ruling: it writes a chord, not an arrangement, and a held
  Space's chord is how it stays reachable.

## A Space made on the fly is temporary (#1790)

A live Space that no source declares is **temporary** until it is
added to the profile; the argument is `docs/design-decisions.md` ▸
Profiles ▸ *A Space made on the fly is temporary until you put it
in the profile*. The obligations:

- **Derive it; never store it.** `isTemporary` is the one answer:
  an arrangement is live, and the Space is live, declared by no
  profile, Standard or `init.lua`, not held, and not the
  placeholder — a heal seed is one (#3802). A stored mark let a Space be
  declared AND temporary, and missed every way of making a Space
  it was not hooked into; a derived answer has no third state to
  fall into. What a temporary Space owns beside it is the
  `temporaryArmed` ledger, whose writers
  `TemporaryLedgerSeamTests` counts (`TemporarySpaceTests` ▸
  `commandsMakeTemporary`, `declarationEndsIt`).
- **No arrangement write takes it.** `capturedSpaces` and
  `capturedPins(alsoOf:)` leave it out beside held Spaces; the
  whole-live snapshot takes every one through the one
  `declaredTemporaries(modes:name:)`, and a draft commit the ones
  its draft lists, which it is about to declare, through
  `draftCapture`; the first alone decides that
  a whole-live save over a file `ProfileManager.hasFile(named:)`
  finds, readable or not, leaves the standing heal seeds out
  (#3807, `HealSeedSaveTests`); a pin reset an apply or a Save
  makes keeps its pin through
  `keepingPins` (`TemporarySpaceTests` ▸
  `invisibleToArrangementWrites`, `draftCommitWritesItsSpace`).
- **A switch holds it; a config load never touches it.** Each
  apply door reads the live temporary Spaces and whether the
  arrangement changes BEFORE it makes anything live; on a switch
  the hold takes one with windows and the prune drops an empty
  one, and otherwise the prune keeps them all. A number the
  incoming arrangement declares is that arrangement's. A new
  apply door owes the same pair (`TemporarySpaceTests` ▸
  `switchHoldsIt`, `TemporarySpaceTests` ▸
  `standardSwitchHolds`, `TemporarySpaceTests` ▸
  `incomingDeclarationSurvives`).
- **An unplug holds it even where nothing switches (#3802).**
  The monitor-change arms that keep the live profile run no
  apply, so `returnHeldSpacesWithoutApply` first holds each
  temporary Space with windows whose screen is gone, through
  `holdDepartingSpaces`' `goneOnly`, never one on a connected
  screen (`HealSeedTemporaryTests` ▸
  `unplugHoldsAndReplugReturns`).
- **A hold carries it home temporary.** `HeldOrigin.temporary`
  rides the hold and `returnsHome` sends it home without a
  declaration (`TemporarySpaceRestartTests` ▸
  `unplugHoldsAndReturns`).
- **Every snapshot carries it with its pin, and boot re-creates
  it ahead of the replay only under the arrangement it was taken
  in** — the other Space a restore creates (#633), through
  `restoreTemporarySpaces`; `sessionSnapshot` fills the record,
  since only Core can say what is temporary
  (`TemporarySpaceRestartTests`).
- **It deletes itself at the head of `retile()`**, armed once it
  has held anything or a screen has shown it, while no screen
  shows it and never a screen's last Space
  (`TemporarySpaceTests` ▸ `autoDelete`). A visit arms it so an
  empty Space `focus_space` made goes once left, and a New Space
  nobody has visited waits for its first (#1994,
  `TemporarySpaceTests` ▸ `visitedEmptyGoes`).
- **It sorts by number among its own slots** at the head of
  `retile()`, through `WorkspaceManager.sortInPlace`: made on the
  fly, its place carries no choice, while a declared or held
  Space keeps the order it was given (#1994,
  `TemporarySpaceTests` ▸ `sortByNumber`).
- **The live-write door keeps the adoption record with its write,
  and no other write does.** `ProfileManager.redeclare`, called by
  `writeThroughLiveProfile` alone, re-adopts the file the door
  wrote, so a Space added stops being temporary in the same step;
  every other write of the live profile leaves the declared Spaces
  to the next apply, which judges a Space the file dropped against
  what was declared — re-adopting there turned a removed Space
  temporary instead of deleting it. The door announces only after
  live has settled (`TemporarySpaceScopeTests`).
- **Its shortcuts go with it, and a held Space's with its hold
  (#1827).** Owe the drop where the Space ENDS, never by diffing
  Space ids between passes — a hold outlives its workspace, and a
  freed number is minted again: the one Space drop,
  `forwardWindows(of:to:)`, owes a temporary or held Space's
  through `oweShortcutDropIfLiveOnly`, and a held go-home arm that
  clears the hold first owes it by hand (`SpaceDropHookNeedleTests`
  pins both). `payOwedShortcutDrops`, after the retires at the
  head of `retile()`, takes every binding naming an owed Space out
  of the base layers and every profile override, unless an
  arrangement declares it — that binding is #92's to keep — and an
  owed number stays taken until then (`mintedSpaceNumber`, the
  hold's renumbers). It writes through `dropShortcuts(naming:)`,
  which re-registers the keys and tells an open draft of ANY target
  through `onShortcutsDropped`, never the live-profile door
  (`SpaceShortcutDropTests`, `SpaceShortcutDropOwedTests`,
  `LiveOnlyShortcutRowsTests`, `LayerRowWriterCensusTests`). A
  binding is a shortcut row or a gesture run alike: owe, drop and
  draft adoption each take both, the gesture through
  `LayerGestures.removingRuns`, which leaves it dead rather than
  letting a seed or the base answer (#3870,
  `SpaceGestureDropTests`).

## A change report reads one judgement (#1685)

`kiwidesk mcp` learns what a command changed, and whether it is
still unkept, from Core's change report alone. The argument is
`docs/design-decisions.md` ▸ *Whether a setting lasts is not a
fact about its command*. The obligations:

- **Answer where a leaf would be kept, why it cannot be, and
  whether it already is through the one `KeepJudge`** — the
  report and `keep_settings` both read it, so a keep and the
  report it follows never disagree (`ChangeReportTests`,
  `KeepSettingsEdgeTests`).
- **A store latch that refuses a keep is judged in `KeepJudge`
  from a reading taken before the write, never re-derived after
  it (#2490)** — `KeepJudge.latch(of:)` maps each owner to the
  files its write lands in, so the report says `newer_format`
  before the keep runs and `not_written` stays a write that truly
  failed (`ConfigStatusTests` ▸ `sharedLookLeafNamesTheLatch`). A
  new refusal reason joins the judge the same way.
- **A value a verb changes live is reported only where the keep
  document carries it** (`KiwiCore.keepDocument`'s roots). A new
  live store a verb writes joins one of those roots, or its verb
  reports nothing and the AI app is never told the change is
  unkept; nothing scans for a store left out, so that is
  review's. Every root is also user-readable through
  `get_settings` (#2782, `GetSettingsCommandTests` ▸
  `wholeDocument`), so a new root carries a stored or Lua-named
  shape, never an internal one.
- **A keep moves nothing live.** Its edit lands the shared look
  without repainting the live one (`LiveProfileEdit.repaintsLiveLook`),
  so a look leaf the keep did not name stays pending rather than
  taking the stored value (`KeepSettingsEdgeTests` ▸
  `partialKeepKeepsOthersLive`), and its rule write passes
  `saveRuleReach` the `.outside` origin, which leaves the rules as
  live holds them and registers only the shortcuts — which have no
  live layer — from the files (`AppRuleKeepTests` ▸
  `partialKeepMovesNothingLive`).
- **Judge a leaf against the stored profile, read once per
  judgement and only where a caller holds leaves, and against the
  rule snapshot only where a rule leaf is judged — built over that
  same read (`ruleReachSnapshot(reading:)`).** A rule leaf's owner is read off the reach the
  keep's write takes (`RuleReachTable.keepIsShared`), never off
  the file's raw keys, so the report and the keep agree
  (`AppRuleKeepTests` ▸ `leftOutRuleIsShared`). The stored
  values are no adoption state — #1245's rule answers a question
  about the live profile from `ActiveProfile` because the switch
  path asks it; a change report asks only for an MCP session or
  a CLI call, which asks for every command to carry a setter's
  note (#3066), so `keepJudge` reads the file once — only where
  the call touched a leaf — and every verdict of that answer
  takes that one read. `look.current` is the second such
  MCP-time reader, through `liveWearsSharedLook`; a new reader on
  the switch path answers from adoption state instead.
  Settings' **Live, not saved** rows (#2262) and `revert_settings`
  (the bullet below) are the ruled readers that diff the settings
  root itself. A reader that diffs live against what an install
  starts from says nothing about saved or stored, feeds no keep
  or revert, and is no reader of that shape: the exported log's
  header (#3214, `ProblemReportRootsTests`). The rows:
  `unsavedLiveSettings`
  judges each leaf through the same `KeepJudge` and hands Settings
  its leaves by keep id (`UnsavedLiveSettings.leaves`); a row's
  Keep takes its ids from there alone, never derived in the GUI,
  and writes through `keepUnsavedLive`, the verb's own typed
  `keep(paths:)` (#2368, `SettingsLiveKeepTests`). Settings asks it
  again wherever the live settings or the draft's baseline can have
  moved — which is review's, the rows' freshness alone riding on it
  — never per render (`UnsavedLiveSettingsTests`,
  `SettingsLiveRowsTests` ▸ `wiringReadsTheVerdict`). A further
  reader of that shape, beyond these two, is a ruling here.
  The config load's Lua-override rows (#3615) are a ruled third
  reader: they take `keepJudge` once per load, only where a leaf
  qualifies, and read from it the owner alone, to send a shared
  look or shared rules leaf to `gui.json`; every other row names
  the store the load re-applied, read off
  `reapplyActiveProfileState`'s answer, never where a keep would
  land, which differs on a Lua-owned load
  (`LuaOverrideIssueTests`, `LuaOverrideGuiManagedTests`).
- **A revert puts back only what that reading names (#2411).**
  `revert_settings` reads the same `unsavedLiveLeaves` judgement,
  and Settings hands it the reading's own keep ids, never ids
  derived in the GUI. It applies the named leaves alone, the way
  their setters do — the settings, each reverted sizing leaf's
  session shadow through `clearSessionShadows`, an explicit retile,
  the sticky carry — and never through `applyProfileScopedState`
  or a profile re-apply, which would end a standing temporary
  layout (#1179); it answers what landed from a fresh judgement
  after the apply. An open draft takes it as a session-only write,
  through `adoptLiveWrite`'s policy (`RevertSettingsTests` ▸
  `otherLeavesStay`,
  `RevertSettingsApplyTests` ▸ `sizingShadowDrops`,
  `SettingsLiveRevertTests` ▸ `revertIsWired`). A new
  `SessionRatios` field joins `sizingShadows`
  (`RevertSettingsApplyTests` ▸ `everyFieldHasAnEntry`).
- **A look verb paints live only (#1685).** `look.apply` writes no
  file; a wear that must also WRITE takes `writeThroughLiveProfile`
  as the tour's paint does, never a grown `wearLook`, and a verb
  that changes `looks.json` tells an open Settings through
  `onLookLibraryChanged` (`LookCommandsTests`).
- **The look announces itself through one settle (#3924).** Never
  emit `look_change` from a setter or a wear door: the write to
  `tiler.settings` schedules `settleLook`, which alone emits, and a
  boot holds it until `finishBoot` (`LookChangeEventTests`,
  `LookChangeBootWiringTests`).

## Resolve before layout, and merge per-field first

Settings that layer (global → layout → space) merge field by
field, and any cross-field clamp applies *last*, on the
already-merged values. The per-layout App Bar is the per-field
merge (it clamps nothing): `LayoutAppBar.resolved(with:)` lays a
layout's overrides onto the global style,
`LayoutAppBar.look(on:)` pairs that with the shelf, and a reader
of "this layout's App Bar" takes one of the two, never a merge of
its own. Resolution runs before layout math so the layout
functions stay pure over the flat array.

## A monitor set has one owner (#1530)

A monitor set belongs to the profile most recently stored or
loaded with it. The obligations:

- **Claim only at the ruled doors.** A save or create of the live
  arrangement (through `saveProfile`'s tail), an explicit load
  (`loadProfile`) and the Profiles page's pick (`claimMonitorSet`)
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
  drops it (`SessionScreenOrderTests`).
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

## The two profile writes mean different things (#1179)

A layout can be changed in two places, and the writes they lead
to are not the same verb. Keep them apart, in both directions:

- **Keep = the layouts on screen (#1790).** Both Keep rows take
  the one `KiwiCore.keepLayouts`, which writes the mode of each
  Space the live profile declares and nothing else — never the
  Space list, order, pins or settings, never a temporary or held
  Space — and claims no monitor set. `save_profile` is the
  whole-live snapshot: `persistProfile(named:modes:)` with a nil
  `modes`, which takes `snapshotSpaces` (temporary Spaces in,
  held out) and ends their temporariness, a heal seed's only
  where it creates the profile (#3807). **The debt either
  owes an open draft hangs off the WRITE, not the caller** —
  `ProfileManager.onCapturedLive`, told which `CapturedWrite` it
  was so the baseline moves for exactly what was written
  (`SpaceChipLifecycleRowsTests` ▸ `keepKeepsLayouts`). A forget
  of a screen setup is the third such write, owed once per holder
  whether or not it is live (`ForgetSetupDraftTests`).
- **An AI app's keep keeps the leaves one session changed
  (#1685).** A layout write that keeps every declared Space takes
  `keepLayouts`; one that keeps the Spaces a change report named
  takes `keep_settings`, which writes the settings leaves and only
  Spaces the profile declares through `writeThroughLiveProfile`,
  so their draft debt is that door's (`adoptLiveWrite`, the edit on
  both sides of a dirty draft) and never `onCapturedLive`
  (`KeepSettingsTests` ▸ `ownProfileKeeps`) — and its rule leaves
  through `saveRuleReach`, below.
- **A Settings Save against the LIVE target = a draft commit.**
  "Save what I edited." It applies and persists the modes of the
  spaces the draft actually edited and nothing else, through the
  one `KiwiCore.commitDraft`. Keep its order: build the profile
  from the draft (`draftCapture`), write the file, and only then
  apply the draft live. Put every live change in the step that runs
  after the write, a renumber's area splits included, so a write that
  throws leaves the draft unsaved and live alone (#4072,
  `FailedSaveKeepsDraftTests`, `FailedDraftCommitTests`); never apply
  first and undo, since the apply has no inverse. What a
  Save's apply makes live and what the draft's capture says it will
  must stay equal (`DraftCaptureTests`). Let `commitDraft` mirror
  the Space list into `gui.json` itself, so no later refusal leaves a
  deleted Space to the next boot (#4071, `DraftSpaceMirrorTests`).

**The stored-profile Save is the third verb, and it is NOT a
draft commit.** Editing a stored profile seeds the draft from
THAT profile's JSON, so its Save is "update this profile", and
`saveEditedProfile` re-applies it wholesale through
`reapplyIfInEffect` when it is in effect — every mode
re-asserted. **Keep the loaded profile off this verb** (#1393):
a pick of the loaded profile maps to the LIVE target through
the one `SettingsModel.editTarget(_:loaded:)` (`EditTargetTests`
▸ `loadedProfileIsLive`), which `reload` re-runs so a Load that
makes the stored target the loaded one moves the target with
it. The running profile is then edited as a
draft and committed as one, and a wholesale re-apply never
reaches a standing temporary layout from Settings. A second
door into the loaded profile as a stored target reopens that.

**A reach family whose base is app-wide writes that base only
through the Save's `settleTilingToggle` (#3089)** — the tiling-off
families, whose base is `gui.json`'s `tiling` group: it stores a
touched base with `setAppWide(persisting: true)`, after the files,
and the live profile's own values follow the file it wrote there,
never a GUI commit, which keeps live's values while a checklist
reads (`keepingLiveTilingToggle`). The draft decides nothing of its
own: the sidecar reads the encoded tables' entries
(`TilingOffRowsTests`, `TilingOffReachTests`). A further such
family takes the same door.

**A Settings Save may write OTHER profiles' files and the shared
base (#1393).** An App Rules row's "Applies to" checklist
reaches every profile it names, so a Save on any target writes
each profile a change reached and `gui.json`'s shared rules.
Route those writes through the one `KiwiCore.saveRuleReach`,
which rewrites only the rules a change reached — an untouched
rule is written back as stored, and a profile no change reached
is not rewritten (`RuleReachTableTests` ▸
`untouchedStaysAsStored`, `RuleReachSaveTests` ▸
`uneditedWritesNothing`) — and call it BEFORE any `gui.json`
write in the same Save that reloads the config, which re-reads the
loaded profile's rules (`commitDraft`'s Space mirror reloads
nothing). Its profile writes
stay non-adopting (`ProfileManager.write`), so reaching another
profile never moves `currentName` (#1249). **A rule write from
outside Settings takes the same door with the `.outside` origin
(#1685)**, never `writeThroughLiveProfile`, whose one
`LiveProfileEdit` cannot reach another profile or the shared base:
`keep_settings` and the `shortcut.*` verbs write at the encoder's
own `RuleReachTable.defaultReach` on the loaded profile — a
shortcut write re-registering the keys from the saved files through
`reregisterStoredKeys` (`ShortcutCommandsTests`) — snapshot
the files after any `gui.json` write it follows, and the door —
not the caller — tells an open draft of ANY target through
`onRulesKept`, whose policy is `SettingsModel.adoptRuleKeep`: a
clean draft re-reads, a dirty one takes each rule the keep changed
on its page on both sides of its diff (`AppRuleKeepTests`,
`RuleKeepDraftTests`). A base row's chord changed in place
outside Settings fires that same hook from its Core door (#3952,
`SwitcherChordTests` ▸ `tellsTheDraft`).

**The look switch is that door's sibling, with the same
obligations (#1752, #2820).** The page's Shared or own switch
writes at once through the one `KiwiCore.saveLookReach`, and only
while nothing is unsaved — no draft edit and no live change left
unkept (`SettingsModel.lookSwitchHeld`, `LookReachModelTests`):
only a switch that changed is written, a profile going own freezes
the look it wears into its file, a profile made the shared look's
source lands the look the page shows through `landSharedLook` (its
`sharing` argument), and the writes are non-adopting. A switch
staged in the draft is written by the Save doors before any
`gui.json` write of that Save (`LookReachTests`). A follower's look itself is
the shared one, so a write of it lands in `gui.json` through the
one `recordLookWrite` door (`SharedLookWriteTests`), and a
reader of a stored profile's settings for use takes
`resolvedSettings(of:)` rather than `profile.settings`
(`SharedLookSeamTests`). Every change of the shared look after
the crossing lands through the one `landSharedLook` — the
crossing (`crossWith`) and a restore (`takeRestoredSharedLook`)
being its only other writers — — `gui.json` first, then each
follower's file copy re-stamped, then the live look re-resolved,
never the whole profile re-applied (#1179) — so a write beside it
leaves a copy or the screen stale (`SharedLookLandTests`). A
restore takes the bundle's shared look through
`takeRestoredSharedLook` ahead of its `gui.json` write, as #1741's
app-wide values do.
A built-in has no file to keep its own look in, so it always
wears the shared one: a reader of `StandardLayout.settings(sizes:)`
for use — the apply, or a picture of what it would apply — paints
the shared look over it through the one `LookBody.worn(over:)` —
the apply held by `SharedLookWriteTests` ▸
`builtInWearsTheSharedLook`, the GUI by `BuiltInLookWearTests`,
whose `allowed` map is the register of its readers.

**The tour's shelf paint is a further write, and it is not Keep
(#1720).** `KiwiCore.paintShelf` / `restoreShelf` write through
to live AND the live profile's file; the file half reads the
stored profile, paints the pick and writes it back through the
non-adopting `ProfileManager.write` — never `persistProfile`'s
live capture (`ShelfPaintTests` ▸ `fileKeepsItsOwnSettings`) — and
a restore returns only what a paint can reach
(`ShelfPaintRoundTripTests` ▸ `revertRoundTripsEveryLook`,
`ShelfPaintTests` ▸ `restoreTouchesOnlyTheLook`). A restore is
refused once `currentName` moved (`ShelfPaintTests` ▸
`restoreSkipsAnotherProfile`). Keep the tour's wallpaper button
(#4115) on `setTourWallpaper`, never `paintShelf`: it writes
`lookWallpaper` alone (`TourWallpaperTests` ▸ `pictureAlone`), as an
edit that never repaints live (`TourWallpaperTests` ▸
`unkeptColoursSurvive`), reaches
the file only where that look is worn there too
(`TourWallpaperTests` ▸ `fileOfAnotherLookIsKept`), and owes no
retile. A restore that brings a picture back must set it again after a
set still pending (`TourWallpaperTests` ▸ `revertDuringAPendingSet`).
The argument is
`docs/design-decisions.md` ▸ *The tour's look is written through,
and the tour owns its undo*.

**A write of the live profile from outside Settings takes the one
`KiwiCore.writeThroughLiveProfile` door** — the tour's look, a
bar menu's row (#1518), a Space added to or removed from the
profile (#1790: the bar's confirmed Delete, `create_space` /
`delete_space` with `profile`, Settings ▸ Spaces' add button,
which is the one in-Settings caller), and `keep_settings`'s
settings and layout leaves (#1685; its rule leaves take
`saveRuleReach`, above), and the tour's replace of the Spaces and
its Revert (#3294, `TourStartReplaceTests`) — carrying one
`LiveProfileEdit` that the file and the draft each apply — which
writes the file non-adopting and
then hands the SAME edit to an open draft through
`onLiveProfileWritten`, told whether a file took it — never a
caller's own announcement
(`ShelfPaintTests` ▸ `paintsAreAnnounced`, `BarMenuRowsTests` ▸
`discSetsTheSpan`). A follower's look is the shared one, so a
look the door writes for one lands there through
`recordLookWrite`, which re-stamps the other followers' files too
(#1752). The draft policy is ruled here, once
(`SettingsModel.adoptLiveWrite`): a clean live draft re-reads; a
dirty one takes the edit on BOTH sides of its diff, so its next
Save neither writes the old value back nor counts the change as
the user's, and on a leaf the draft had itself staged the write,
the newer act, wins (`BarMenuLandingTests`); a stored profile's
draft is another file and takes nothing. An edit NO file took —
no profile live, or the write failed — lasts the session, as the
tour's click does, which means until a Save writes the draft: a
clean draft still re-reads, the tour's shipped behaviour, while a
dirty draft takes it as any live change, on its unedited leaves
through `SettingsModel.liveSettingsMoved` (#3098) — the pill's
live row narrates it, so it never counts as the user's
(`BarMenuLandingTests` ▸ `sessionOnlyWriteFollowsUnedited`,
`BarMenuRowsTests` ▸ `spanWithoutProfileIsSession`). Its Save
still keeps the value: a Settings Save lays only the draft's own
edits over live as it is at the Save (#2262,
`SettingsLiveSaveTests`). A writer that paints
more than the leaves it names — the tour's whole look — refuses
while a live-profile draft is dirty instead
(`OnboardingLooksTests` ▸ `draftBlocks`).

**The tour deletes a profile only as the preset copy it saved
(#3294).** A pick on the Spaces step deletes the copy an earlier
pick of the same presentation saved, and only while its file
still reads as that pick wrote it (`KiwiCore.TourCopy`); a copy
the user edited, or one from before the tour, is their desk, which
a pick replaces in place and never deletes
(`TourStartReplaceTests` ▸ `editedCopyIsChanged`,
`earlierCopyIsChanged`). A later tour step that writes the live
profile — the look, the bars, their Reverts — goes through
`OnboardingStartModel.writingProfile`, which re-reads the copy only
while it was intact before the write (`TourProfileWriteSeamTests`,
`OnboardingStartModelTests` ▸ `laterWriteRereadsOnlyIntact`). The
apply, the replace and the tour's picture compose a layout onto the
live screens through the one `composedOnLive`.

**One draft, one identity, one encoder (#1393).** The page a
draft resolves and encodes against is `SettingsModel.reachPage`,
pinned by `reload()` once the target settles, and never
`currentName` read live: a Save as New makes its profile current
mid-save and a Desktop binding loads another under an open
window, and encoding against the new name bakes the page's own
rules into the shared base (`RuleReachIdentityTests` ▸
`reachFilesReadThePin`). When the loaded profile moves under a
live page, a clean draft repins by reloading and a dirty one
refuses its Save rather than splitting it
(`RuleReachIdentityTests` ▸ `pageMovedRefuses`,
`cleanPageRepins`). The same holds when `init.lua` changes owner
under a live structured page (#2183): a clean draft re-draws as
the Lua editor, and a dirty one refuses its WHOLE Save, the
profile half included, since the page it was drawn on is gone
(`ConfigOwnerMovedTests`). Every gui.json door refuses first
through the one `staleDraftReason`
(`SidecarConfigSeamTests` ▸ `writersCheckThePage`). On a
checklist Save the rule families are
written by `saveRuleReach` alone — `overwriteProfile` keeps the
stored ones (`writingRules: false`, `OverwriteProfileRulesTests`
▸ `keepsStoredRules`).

A Save that partly fails keeps what it could not write as unsaved
edits, from the live, the globals-only and the stored page alike:

- A rule write that fails stops the Save before the globals write
  (`RuleReachIdentityTests` ▸ `failedReachKeepsBase`), whose config
  load can switch the profile under the page. The rule edits go back
  over the baseline, the stored table and the page they were drawn
  on, never over a fresh read, which lacks the refused profile
  (`FailedRuleSaveKeepsEditsTests`). Re-read the tables under a
  standing draft through `rereadRuleReach`, which carries a profile
  that stopped decoding.
- A `gui.json` or `bindings.json` write that fails puts its edits
  back over the reloaded page; where a landed binding loaded another
  profile, that page keeps its own rules
  (`FailedGlobalsSaveKeepsEditsTests`).
- A rule half that landed before a failed tiling write is adopted
  as clean (`storedTilingFailureAdoptsRules`).

**A layer edit enters the snapshot through the one layer pass
(#2022).** Lay a layer's delete, rename or membership over the
stored shortcut files through `RuleReachSnapshot.rewriteLayers`,
and over the stored gesture maps through `renameGestureLayers` /
`dropGestureLayer` beside it (#3535, `LayerPassGestureTests`),
called from `SettingsModel.layeredReach` alone and AHEAD of the
row encode — a pass after a row edit is refused rather than
dropping it (`LayerReachSnapshotTests` ▸
`passAfterRowEncodeThrows`) — and apply every rename of a draft
as ONE stored → page name map, or a chain merges two layers
(`LayerReachLifecycleTests` ▸ `renameChain`). Judge what
`saveRuleReach` writes against `fileKeyBase` and
`fileKeyOverrides`, the files as read, never the layered copies:
a profile whose override moved is written, an untouched one is
not (`LayerReachSnapshotTests` ▸ `leaveOneOut`). A writer that
drops a base layer clears every `leftOut` mark naming it
(`LayerReachSnapshotTests` ▸ `dropClearsMarks`). A draft revert
of a layer or a lens (#2412) stages through the delete's own
helper, `dropDraftLayer` or `dropDraftLens`, never by writing
`reachEdits` beside it, so the pass reads one staging whichever
door wrote it (`SettingsShortcutRevertTests`,
`SettingsShortcutRevertEdgeTests`).

The layer pass is the ONE decider of which layers exist where. The
loaded page's base takes its layer SET and order from the layered
stored base and never drops or adds a layer from the page
(`LayerReachSnapshotTests` ▸ `pageBaseSetIsStored`,
`pageNeverJoinsLayer`). Every page-side layer creator — Add and
Import — goes through the one `SettingsModel.layerAdmission` and
records where the layer starts as a membership the pass places
(`LayerReachLifecycleTests` ▸ `newLayerIsPlaced`, `LayerAddTests` ▸
`importLandsWhereItReads`), and a new creator joins
`LayerCreatorCensusTests`' register. A row write never makes its
layer (`RuleReachTable.setRows`). A row in a layer the base does
not share starts on that layer's holders on the loaded page, never
shared (`LayerReachLifecycleTests` ▸ `listedLayerRowStaysListed`).

A row pick is keyed `layer␟lua`, so a layer renamed, deleted or
narrowed moves, drops or trims its picks through the one
`LayerRowPicks` (`LayerReachLifecycleTests` ▸ `renameMovesRowPicks`,
`deleteDropsRowPicks`, `untickTrimsRowPick`).

**The loaded profile's page holds its RESOLVED rules, so the
draft is not the sidecar.** On the live target the draft's app
and float rules are the loaded profile's resolved set — the
shared ones and its own — so every GUI write of the draft to
`gui.json` takes `SettingsModel.sidecarConfig`, which swaps the
shared rules back in, and never `config`: writing `config`
bakes one profile's own rules into the base every profile
inherits (`SidecarConfigSeamTests`).

**A global leaf a stored-profile draft keeps LIVE owes its own
write on that Save (#1392).** `overwriteProfile` writes the
profile file alone, and a profile may not carry a binding — so
the Desktop binding table leaves that draft through
`saveEditedProfile` ▸ `KiwiCore.rewriteSidecarBindings`, per
entry onto the store's own map, never `loadGuiConfig()`'s
overlay; `renameProfile`'s value follow takes the same door, and
`reconcileDesktopBindings` stays apart on its stated no-reload
reason. The door names its refusal — no sidecar, or one that no
longer decodes — rather than minting or overwriting a file, and
the sidecar's bindings are read only while `isGuiManaged`, so the
rows grey under a STORED target of a config the GUI does not
manage, by cause, rather than offering a write that lands nowhere
— never under Live, whose Save mints the sidecar
(`StoredProfileBindingSaveTests`, `ProfilesGateTests` ▸
`bindingsNoStore`). A second global leaf made editable under the
stored target takes the same shape: its own write, its own
"no store" gate.

**Neither half may be dropped, because each is the other's
mirror.** A Save that re-asserts the draft's modes wholesale
destroys a standing temporary layout the save pill never counted
— that is Revert's meaning wearing a Save label, and it is the
defect #1179 closes. A Save that captures LIVE instead adopts
that same temporary layout into the file. Both shipped at once.

**The GUI draft seeds its per-space modes from the SAVED
profile, never from live.** `overlayLiveProfileState` still
mirrors live for everything else — which spaces exist, their
order, pins — because those are live's to state
(#75/#55); the modes are the one field that is not, and that
split IS the fix. `savedModes` answers `[:]` where no profile is
readable, and live is then the only truth there is, so an
unmanaged setup is not silently reset to `.bsp`.

**"Edited" is one predicate, with three readers.**
`SettingsDraftDiff.editedSpaceModes` answers it for the Save's
partial apply, for the unsaved-changes popover's rows, and for
the keep's baseline move (`SettingsModel+KeptLayout`). The save pill is the draft's one
narrator, so what a Save writes must never exceed what the pill
counted — and a comparison re-derived beside any reader agrees
today and disagrees on the release that changes the sparse
encoding. `SettingsSaveTemporaryLayoutTests` holds the
behaviour, the mixed case and the source scan; the sparse
encoding's omitted `.bsp` resolves in one place,
`GuiConfig.modes(for:)`.

**A Settings Save that writes `gui.json` keeps every live mode it
did not edit (#3987).** The reload resets each Space's mode, so the
write goes through `saveGuiConfig(_:keepingLiveModesExcept:)`,
never a bare `loadConfig()` after it, and passes the Spaces whose
modes it applied — none for a globals-only Save
(`SettingsSaveKeepsLiveModesTests` ▸ `saveGlobalsKeepsTheTemp`,
and `SettingsSaveKeepsLiveModesTests` ▸ `draftCommitKeepsTheTemp`
for a Save that commits the profile too). Which Spaces a reload
resets is one predicate, `configResetsMode`, read by the reset and
the keep alike. The Lua adoption and a backup restore reload bare:
the file they wrote is the whole setup, its modes included. So does
the Lua editor's Save, which writes `init.lua` and is the same
reload as `reload_config`.

`docs/design-decisions.md` ▸ *A picked layout is session-only*
owns the product half, including the two residues this
deliberately leaves visible.

## Applies force or don't, explicitly

`apply(profile:)` takes a **required** `ProfileApplyCause` and
`apply(composed:)` a required `forceRetile`, so every new caller
must choose. Explicit paths force — `load_profile`, an in-effect
edit re-apply, the post-reload re-apply, preset apply.
Monitor-change and native-space-binding applies stay un-forced.
A new classification of a profile apply is a new CASE of that
one value, never another Bool beside it (#1507). The wider rule
(and why the ±2 pt tolerance makes this matter) is in
[state-and-layout.md](state-and-layout.md).

## A merge or split of screen areas reaches every area key (#3517)

**A new map that stores an area key** — a Screen pin, or a
per-screen entry keyed as `ScreenAreaKey` writes it — **joins the
one merge rewrite, `GuiConfig.apply(_ remap:)` and its
`TilingSettings` half, in the same change**, or a merge strands its
entries on an id no split holds (ruling 22). A per-area bar value
**joins the one split copy, `GuiConfig.apply(_ copy:)`, too**, or a
split moves the bar off the half it mints.
`ScreenAreaRemapParityTests` and `ScreenAreaSplitCopyParityTests`
red a String-typed map in `GuiConfig` that is neither handled nor
classified with its reason; the first's header states what the
scan cannot see.

**A verb that writes `display_areas` while `init.lua` runs records
it in `KiwiCore.luaAreaSplits` (#3573)**, as `set_display_areas`
and `set_display_area_name` do, and stores a split only through
`storeShares`, by screen number (#3647). The load's tail makes whole, once, after the profile
re-apply, each screen the last load split and this one does not
name; a write the ledger never saw stays split across every
reload (`LuaAreaSplitReloadTests`). A load that holds a split for
the first screen report settles only once the drain stored it,
and a held write of a load whose settings the profile re-apply
replaced is dropped (#3640, `BootDisplayAreaTests` ▸
`heldSplitDefersTheSettle`, `replacedLoadDropsItsHeldCalls`).

## Vocabulary

One vocabulary across Lua and profile JSON — see
[config-vocabulary.md](config-vocabulary.md).
- **A profile apply or a monitor settle is a layout pass the
  motion gate may hold (#804)**: its state lands at once and its
  retile is owed until the hand rests — state-and-layout-passes.md ▸
  Window motion says whose it is.
