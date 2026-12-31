---
paths:
  - "Sources/KiwiDeskCore/Config/ConfigMigration*.swift"
  - "Sources/KiwiDeskCore/Config/MigrationBackup.swift"
  - "Sources/KiwiDeskCore/Config/AppWideSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppWide*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketVisibilityCrossing.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Commands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KiwiHub.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SettingsCommands.swift"
  - "Sources/KiwiDeskCore/Commands/ModeCycleCue.swift"
  - "Sources/KiwiDeskCore/Commands/SpaceSwitchCue.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIReference*.swift"
---

# Profiles: crossings and migrations

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## A stored value crosses at every reader, or a ruling says why not

- **Code renames freely; only a stored value needs a crossing
  (#42).** Command names, Lua/CLI verbs and event names take no
  compatibility aliases or deprecation layers — a retired verb
  joins `APIReference.retired` (`KiwiShelfRetiredVerbTests`), and a
  renamed argument value is refused naming the new one at every
  command that takes it, its parser never reading the old
  (`KiwiHubSideDoorTests` ▸ `renamedSideIsNamed`, #4527) —
  save `kiwidesk mcp`'s verb and server name, which installed
  extensions store
  ([packaging-and-release-publishing.md](packaging-and-release-publishing.md),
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
  owner ruling that names its cost in the design entry. The
  exceptions so ruled: `scroll_gesture.long_swipes`, whose stored
  `false` turns on once with no stored signal (#1873,
  `migratingLongSwipesOn`, `LongSwipesMigrationTests`;
  `docs/design-decisions.md` ▸ *Amended (#1873, owner
  2026-11-15): long swipes are on by default*), sparing a profile's
  sparse override; and `sticky.desktop_reach`, whose stored `true`
  turns off once (#4233, `migratingDesktopReachOff`,
  `DesktopReachMigrationTests`; `docs/design-decisions.md` ▸ *Sticky
  reach spans macOS Desktops*). Each still reads the format. A further
  exception is a ruling, never a precedent these set.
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
    default for `persisting:`: a new verb passes `false`,
    save `kiwivision.rename_lens` (profiles-writes.md) and
    `keep_settings`, which stores only the leaves it names
    (`KeepAppWideTests` ▸ `keepsTheNamedValueAlone`), a General row
    `true`. The one stamp of `live` is the Lua-to-GUI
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
