---
paths:
  - "Sources/KiwiDeskCore/Profiles/**"
  - "Sources/KiwiDeskCore/Config/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppWide*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketVisibilityCrossing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+GoneReason.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookDrawing.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookWallpaper*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPaint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TourWallpaper.swift"
  # Commands/ is listed by file, grouped by the clauses that bind
  # it (#3983), so the index below loads for every command a
  # sibling binds; core-boundaries.md's command bullets send a new
  # or changed verb here.
  # Verb names: the ownership scan, retired verbs, stored calls.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Commands.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference+Retired.swift"
  # A sparse override of a global behavior setting.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FocusWrap.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ModeCycle.swift"
  # App-wide values: a verb passes `persisting: false`, save
  # `kiwivision.rename_lens` (profiles-writes.md).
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
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Look*.swift"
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
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NewLineup.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+NewSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SetMode.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDeclaredIn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+TemporarySpaceStep.swift"
  # Desktop numbers, keys and the one snapshot.
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRoute.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveSpace.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Gather.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+GuiSpaces.swift"
  - "Sources/KiwiDeskCore/App/ChangedSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ProblemReport.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Encoding.swift"
---

# Profiles & config ownership

Canonical for this subsystem (AGENTS.md §5 indexes it), as a
family: this file holds the rules that bind every edit here, and
each sibling below holds one topic and loads only for the files its
`paths:` name.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [keymap](profiles-keymap.md) | a seeded shortcut or gesture row, a keymap base, a keybinding layer, a key sequence, a Restore Defaults over a reach family |
| [starter](profiles-starter.md) | the Starter profile, its tuning, save or restore; a preset, its screens and modes |
| [desktops](profiles-desktops.md) | a per-Desktop store or its key, a Desktop number, which Desktop is active, a switch handler's snapshot |
| [bindings](profiles-bindings.md) | a Desktop binding entry, its count and scope, the profile it names, `bindings.json` |
| [lineups](profiles-lineups.md) | a writer that renames, deletes or merges a Space or an area, or forgets a screen count, and the lineup cells it must rewrite; a lineup edit in Settings, its Save and draft baseline, `known_count` |
| [migrations](profiles-migrations.md) | a renamed, retired or re-meant stored value, a default flip, a value moving between a profile and app-wide; a renamed or retired verb, a verb a Settings row writes into a binding, a new app-wide verb's `persisting:` |
| [adoption](profiles-adoption.md) | which arrangement is live, an apply in flight, a question about the active profile, where a binding fires, a restore |
| [files](profiles-files.md) | a config file's format stamp, a newer or corrupt file, the backup bundle, a new store or file, this Mac's own leaves, the sync folder |
| [looks](profiles-looks.md) | the look library, a look's file, export or wallpaper |
| [screens](profiles-screens.md) | a screen left with no Space, a Space left with no screen, a door that changes no screen, the screen-count settle, a merge or split of areas |
| [space-holds](profiles-space-holds.md) | a Space a switch holds, its order, return and restart; the number a new Space gets |
| [space-temporary](profiles-space-temporary.md) | a temporary Space, its place, end and restart; a `T` name; a shortcut that ends with its Space |
| [change-report](profiles-change-report.md) | what a command reports it changed, a keep, a revert, a look verb's paint, what the exported log's header shows |
| [monitor-sets](profiles-monitor-sets.md) | a monitor set's claim, match or removal, a screen number a user types or a profile stores, a count's default |
| [writes](profiles-writes.md) | Keep, a Settings Save, the look switch, the tour's writes, a write of the live profile from outside Settings |
| [drafts](profiles-drafts.md) | the Settings draft: its page, a partly failed Save, the layer pass, saved modes, the "Edited" predicate |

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

## API shape

- `ProfileManager` mutators are `internal` **by design** — mutate
  through a `KiwiCore` facade, never re-publicize them.
- `read(name:)` is the public load-for-edit primitive
  (path-traversal guarded, touches no in-memory state — it does
  rewrite the FILE when a migration applies, see
  [profiles-migrations.md](profiles-migrations.md)).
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

## Vocabulary

One vocabulary across Lua and profile JSON — see
[config-vocabulary.md](config-vocabulary.md).
- **A profile apply or a monitor settle is a layout pass the
  motion gate may hold (#804)**: its state lands at once and its
  retile is owed until the hand rests — state-and-layout-passes.md ▸
  Window motion says whose it is.
