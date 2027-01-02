---
paths:
  - "Sources/KiwiDeskCore/Config/SetupBundle*.swift"
  - "Sources/KiwiDeskCore/Config/FormatBump.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile+Format.swift"
  - "Sources/KiwiDeskCore/Appearance/PaletteDocument.swift"
  - "Sources/KiwiDeskCore/Config/Machine*.swift"
  - "Sources/KiwiDeskCore/Config/NewerFormatOnDisk.swift"
  - "Sources/KiwiDeskCore/Config/CorruptFile.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfigStore.swift"
  - "Sources/KiwiDeskCore/Config/Sync*.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+Format.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Broken.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileManager+Default.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+MachineLeaves.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+Stamping.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+ConfigArtifacts.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+NewerFormat.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Sync*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ShortcutTopUp.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SyncCommands.swift"
  - "Sources/KiwiDeskCore/Appearance/PaletteStore.swift"
---

# Profiles: config files, backups and sync

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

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
(`CorruptFilePolicyTests`), save the sealed clipboard index, which
is dropped with no copy ([clipboard.md](clipboard.md)). The ruling's cost is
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

The format bumps above, and the look library's in
[profiles-looks.md](profiles-looks.md), are the obligation the
format integers rest on: `<=` is decoder tolerance rather than a
compatibility shim, so an older config or backup is accepted — which is right,
and which silently becomes a lie the first time a `GuiConfig`,
`Profile` or `ColorPalette` field is renamed. §5 actively
encourages that rename, so the bump is the reader's
responsibility here. **Every shape a step reaches owes one test
through `ConfigMigration.migrated` from the format the last
release shipped, floor or no floor, never a direct call alone**:
a direct call runs the step whatever the stamp says, and proves
nothing about the bump (`ScrollDurationMigrationTests` ▸
`bundleProfilesMigrate`). **A bump is a row, never prose
(#4008)**: each shape's `history` table (`Profile`, `GuiConfig`,
`SetupBundle`, `LookDocument`, `PaletteDocument`) takes one
`FormatBump` per format, naming its issue and the floors it
introduced, and `currentFormat` is its last row. A refused or
withdrawn bump keeps its row with no floors.
A new step's floor takes a new row, never a row a release
shipped, and a floor is named for the shape it guards.
`ConfigMigrationFloorCensusTests` holds the formats contiguous,
joins every floor to the one row at its value, and holds every
carried shape's issue to a `SetupBundle` row; it cannot tell a
shipped row from a new one, nor a floor named for the wrong
shape. It reads a floor's shape from its name, so a `static let` floor in
a `ConfigMigration+` file ends in `BundleFormat`, `GuiFormat`,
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
so a new travelling store's file syncs with no second list. A change
that came in enters through the one `adoptSyncedChange`; while
`sync.adopting` is raised no machine event writes a synced file. A
new Core writer of `gui.json` or a profile is ruled in
`SyncWriterCensusTests` — a machine event stands down on the
door and joins `SyncDoorTests` — in the same change. A path that
rewrites a whole side runs inside `pausingSync`, so no pass copies
it half-done, and forgets the agreement before its first change, a
Compare and Copy included: a file that a failure or a crash left
missing would read as deleted and go on the complete side too
(#4467, `SyncCopyFailureTests`). Only a Compare and Copy that took
everything records a new one, from the hashes of what it copied and
never of the folder afterwards, which the sync app may have changed.
Replace an item in the folder through `swapIn`, never by removing it
first: another Mac would read the gap as a deletion. Write
the chosen folder and the follow switch only through
`chooseSyncFolder` and `setSyncFollowing`, a path that stops
following included, since boot resumes from the stored pick (#4186,
`ResetCommandTests` ▸ `resetStoresFollowOff`).

**Run a rewrite KiwiDesk makes of a synced file on its own, while
it starts or as it takes a change in, inside `carryingSync`
(#4611).** Outside it, the rewrite reads as the user's change and a
false conflict follows. Keep a user's act out of it, a command run
during the boot scan included: what it writes is carried, and a pass
may copy the folder's file over it. Add a step to the boot's tail
inside its one `carryingSync`, ahead of the first pass
(`SyncCarryWiringTests` ▸ `tailCarries`). Rule a new call of the
config load, the screen pass or the Desktop pass in
`SyncWriterCensusTests`' `passes`; no suite sees another writer
called from a new place during the scan, so that is review's. A new store
that syncs answers the switch in `readSyncedStores`, or its first
read after the pass migrates it uncarried (`SyncCarryDoorTests` ▸
`everyStoreIsRead`, `SyncAfterUpdateTests`). Keep `SyncLedger` at a
format 6.4.0 loads and add optional keys alone
(`SyncLedgerCarryTests`).

**A new door that reads the sync folder asks `syncFolderRefusal`
before its first read, a listing included (#4370).** A file its sync
app keeps in the cloud downloads when it is read, which on the main
actor hangs the app; a file the door reads that no setup name covers
joins `SyncScan.notDownloaded` (`SyncFollowTests` ▸
`placeholderIsAskedFirst`, `SyncPlanTests` ▸ `notDownloaded`,
`evictedFolder`).

**State about THIS MAC that is no file stays out of the register,
in the app's defaults.** What a Mac has run and read — the "What's
new" record (`WhatsNewRecord`, #1542), the tour's progress, the
appearance choice — describes the machine, not the setup, and a backup
restored on another Mac must neither replay nor swallow it. Such
state never moves into the config folder "for consistency" and
never joins `ConfigArtifact`.
