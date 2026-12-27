---
paths:
  - "Sources/KiwiDeskCore/Config/DefaultKeybindings*.swift"
  - "Sources/KiwiDeskCore/Config/GestureSeeds*.swift"
  - "Sources/KiwiDeskCore/Config/GestureMap*.swift"
  - "Sources/KiwiDeskCore/Config/GestureBinding.swift"
  - "Sources/KiwiDeskCore/Config/ShortcutBase*.swift"
  - "Sources/KiwiDeskCore/Config/KeyLayer*.swift"
  - "Sources/KiwiDeskCore/Config/KeyBinding*.swift"
  - "Sources/KiwiDeskCore/Config/LayerGestures.swift"
  - "Sources/KiwiDeskCore/Config/NavigationChords.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Key*.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Seeds.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+SharedMoves.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+TakeOver.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Values.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Gesture*.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+ShortcutBase.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+Gesture*.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+LayerGestures.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+Gestures.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+PocketChord.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+ShortcutBase.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Shortcut*.swift"
  - "Sources/KiwiDeskCore/Commands/SequenceKeyEdit.swift"
  - "Sources/KiwiDeskCore/Commands/ShortcutCall.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+StarterSeed.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+PageRows.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+KeyRowRemoval.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+KeyEncode.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+KeyReach.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+KeyRowRemoval.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RuleReachEdit.swift"
  - "Sources/KiwiDesk/Settings/RuleReachDraft.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeyReachColumn.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingNavRow.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RestoreReach.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SwitcherRestore.swift"
---

# Profiles: the seeded keymap and its layers

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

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
  a base, is [input-and-animation-keyboard.md](input-and-animation-keyboard.md)'s;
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
profile (`KeySequenceReachSaveTests`). A comparison of a
page's layers with the files goes through `spellingSequences(as:)`,
since a page files a sequence's steps on load where the files hold
them as typed; whether two sequences are the same is
`KeyBinding.sameAction`, never the table's text (#4294,
`FiledSequenceStaysCleanTests`). An override row equal to the shared
one, words included, is no value of the profile's: a reader of
stored overrides that a write follows takes them
`withoutCopies(of:)`, and a writer that moves a shared row goes
through `saveRuleReach`, which clears the copy; a row in its own
words is the profile's, and stays (`KeyOverrideCopyTests`,
`KeyOverrideOwnRowTests`, #4299).
A profile may hold further rows of an action beside the one value
the table files. On the edited page `KeyRowSplit` alone decides
which row stands for a shared one, by what the row was when the page
opened, never by its value alone; `RuleReachTable.extras` holds the
further rows: the other profiles' as their files have them, the
edited one's as its page does (`readPage`). Never hand one to the
shared rows or another profile, and write the loaded page's own
shortcuts from the page (`keyPage`), never from the table
(`KeyOwnRowPageTests`). A view asking about one row passes its value
beside the key (`keyReach(_:value:)`), and its trash goes through
`recordKeyRemoval`, or a further row answers as the shared one
(`KeyExtraRowReachTests`, `KeyRemovalDoorTests`). A pick made on a
further row is tied to that row by id (`RuleReachEdits.ownKeyRows`):
a writer that moves a pick to another key moves the id with it
(`OwnKeyRowPickTests`). A second chord no row draws goes with such a
write, through `droppingHiddenKeys` (`HiddenSecondKeyTests`), never
with a copy of the profile, which nobody edited (#4302).
The table files one chord per action, and an action can have more
(#4312). A reader asking which chords an action holds, or who holds a
chord, takes `values(_:for:)` and `baseValues(_:)`, never `base` or
`resolved` alone (`RuleReachValuesTests`,
`ShortcutSecondKeyCommandsTests`). A removal of one of several shared
chords is told by the chord, through `removeKeyRow`, and in the draft
by the row (`recordRowRemoval`), never by the action
(`SecondKeyEditTests`, `SecondKeyDraftTests`). An "Applies to" pick is
filed by the action, not the row: read a tick as every shared chord's
that the page changed. A
page's change to a further shared chord goes through
`applySharedMoves`, so it reaches a profile as a change to the first
does (`SecondKeyMoveTests`), and a page's writes go in through one
`applyKeys`, whose takeovers wait for all of them
(`RuleReachValuesTests`).
A tick where a sequence and a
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
