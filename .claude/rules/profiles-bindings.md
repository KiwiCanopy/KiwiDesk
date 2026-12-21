---
paths:
  - "Sources/KiwiDeskCore/Config/DesktopBindingsFile.swift"
  - "Sources/KiwiDeskCore/Profiles/ProfileID.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Binding*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+DesktopBinding*.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+ProfileBinding*.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+ProfileIDs.swift"
  - "Sources/KiwiDeskCore/Config/ConfigMigration+SlotsOntoCounts.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileVerdict.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/Models/DesktopBinding*.swift"
  - "Sources/KiwiDesk/Settings/Components/Profiles/ProfilesFamilyRows.swift"
---

# Profiles: Desktop bindings

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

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
