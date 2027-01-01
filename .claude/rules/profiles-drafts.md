---
paths:
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+Layer*.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+ProfileWrite.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+Lenses.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+RuleReachSave.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SavedModes.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+KeepLayouts.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LayerCommands.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDesk/Settings/SettingsModel.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LayerPass.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LayerGestures.swift"
  - "Sources/KiwiDesk/Settings/LensEdits.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+*Revert.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+HeldChords.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LayerAdd.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LayerReachEdit.swift"
  - "Sources/KiwiDesk/Settings/BindingRevertSet*.swift"
  - "Sources/KiwiDesk/Settings/LayerDelete.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+TrashedRows.swift"
  - "Sources/KiwiDeskCore/Profiles/TrashedRows.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+ShortcutBase.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+*Base*.swift"
  - "Sources/KiwiDeskCore/Config/HeldChords.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ShortcutBase*.swift"
  - "Sources/KiwiDesk/Settings/SettingsRevertRegister+Rules.swift"
  - "Sources/KiwiDesk/Settings/SettingsDraftDiff.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+KeptLayout.swift"
---

# Profiles: the Settings draft

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

## The draft, its Save and its predicates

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
stored files through `RuleReachSnapshot+LayerEdits`'
`deleteLayer`, `renameLayers` and `setLayerMembers`, which take the
shortcuts and the gesture maps (#3535, `LayerPassGestureTests`)
together. Two callers do: `SettingsModel.layeredReach` for the draft
and the `layer.*` verbs (#4367, `LayerCommandsTests`), which take a
new layer's rows, its reach and a rename's refusal from the same Core
functions as the page. Call them AHEAD of the row encode — a pass after a row edit is refused rather than
dropping it (`LayerReachSnapshotTests` ▸
`passAfterRowEncodeThrows`) — and apply every rename of a draft
as ONE stored → page name map, or a chain merges two layers
(`LayerReachLifecycleTests` ▸ `renameChain`). Judge what
`saveRuleReach` writes against `fileKeyBase` and
`fileKeyOverrides`, the files as read, never the layered copies:
a profile whose override moved is written, an untouched one is
not (`LayerReachSnapshotTests` ▸ `leaveOneOut`). A writer that
drops a base layer clears every `leftOut` mark naming it
(`LayerReachSnapshotTests` ▸ `dropClearsMarks`). Run the
delete and the rename with no profile on the page too, while a
built-in arrangement is live: the page is then the shared rows
alone, yet every profile's file must follow, and the save pill, the
delete question and the rename caption must say so
(`PagelessLayerEditTests`, #4371). A draft revert
of a layer or a lens (#2412) stages through the delete's own
helper, `dropDraftLayer` or `dropDraftLens`, never by writing
`reachEdits` beside it, so the pass reads one staging whichever
door wrote it; a layer's gestures go through `turnOffGestures` ahead
of it, which `dropDraftLayer` leaves to its caller (`SettingsShortcutRevertTests`,
`SettingsShortcutRevertEdgeTests`).

The layer pass is the ONE decider of which layers exist where. The
loaded page's base takes its layer SET and order from the layered
stored base and never drops or adds a layer from the page
(`LayerReachSnapshotTests` ▸ `pageBaseKeepsLeftOut`). Every page-side layer creator goes through the
one `SettingsModel.layerAdmission` and records where the layer starts
as a membership the pass places (`LayerReachLifecycleTests` ▸
`newLayerIsPlaced`), and a new creator joins
`LayerCreatorCensusTests`' register. A row write never makes its
layer (`RuleReachTable.setRows`). A row in a layer the base does
not share starts on that layer's holders on the loaded page, never
shared (`LayerReachLifecycleTests` ▸ `listedLayerRowStaysListed`).
A layer that stops being shared takes the shared gestures that switch
to it along, each profile keeping them as its own
(`LayerSwitchGestureDraftTests` ▸ `unsharedLayerTakesItsGestures`,
#4574).

A row pick is keyed `layer␟lua`, so a layer renamed, deleted or
narrowed moves, drops or trims its picks through the one
`LayerRowPicks` (`LayerReachLifecycleTests` ▸ `renameMovesRowPicks`,
`deleteDropsRowPicks`, `untickTrimsRowPick`).

**A saved shortcut row goes back with the names the draft has now
(#4581).** One with an old name is still the shared row, so a Save
writes that name for every profile. Take one row from
`revertBaseline`, which leaves a lineup the name the shared row has.
Take a whole layer from `drafted(cleanConfig, …)`
through `RenameRecord.take`, and its gestures through
`takeSavedGestures`, which record the Spaces and lineups it follows
(`LayerRevertRenameTests`). The `shortcutBase` writer alone puts
rows back from `diffBaseline.layers`: it swaps only a row that is the
same but for spelling.

**A switch of the base moves nothing onto a held chord (#4579).** Held
is the chord of every shared row the page does not show
(`RuleReachSnapshot.sharedChords(hiddenFrom:)`, over the encoded draft,
so no door lists the edits that hide one), and of what a deleted layer's
or lens's way back returns (`SettingsModel.heldChords`): another profile
has a row there, or the delete can be undone. Ask a page for a gesture
through `GuiConfig.showsGesture`, since it leaves a shipped one to its
seed (`shippedGestureStays`). The edited profile's own gestures move in
the files as on the page, or a Save shares them (`ownGesturesStayOwn`).
So a row on the page is always the files' row, and no edit beside a
switch needs repair. Every door that switches a page takes
`ShortcutBaseSwitch.apply(_:to:holding:)`, a replay of the saved page
(`onPageBase`) and the list of rows left too; only the user's own
recording takes a held chord. A replay puts the base first and the
deletes after it (`LayerRevertRenameTests` ▸
`deleteHereAndSwitchStaysHere`, `editsAfterTheBaseStayApart`,
`savedDeleteThenSwitch`, `holderMovedHere`, `thereAndBackKeepsHome`).

**Adding back a layer deleted in the same draft is its delete's ↺
(#4582)**: `addLayer` goes through `revertLayer(chordsStay:)`, never a
second rebuild. It differs in what it leaves alone: a shortcut or
gesture that took a switch's place since keeps it, in this profile
alone, and a switch the user had removed before the delete stays away.
Both come from `LayerDelete`, recorded at the delete, never guessed
from the page (`LayerRevertRenameTests` ▸ `addEqualsNoDelete`,
`changeBeforeStays`, `takenChordStays`).

**A layer pass that takes rows from the edited profile alone leaves it
those the draft trashed (#4604)**, through
`deleteLayers(_:from:leaving:)`: the row encode applies a trash's answer
only to a row that profile still has (`LayerRevertRenameTests` ▸
`trashThenDelete`).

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
the keep alike. The Lua adoption and a backup restore keep no mode:
the file they wrote is the whole setup, its modes included. So does
the Lua editor's Save, which writes `init.lua` and is the same
reload as `reload_config`.

**A reload's inputs go through its entry, never around it
(#4009).** A caller with more than the reload passes a
`ConfigLoadInput` to `loadConfig(_:)` — `.overlaying` for a config
whose profile-scoped state goes on top (the Lua adoption, a backup
restore), `.keepingModesExcept` for a Save — and never orders a
hold, a bare `loadConfig()` and `applyProfileScopedState` itself
(`LayoutChangeSettleTests` ▸ `adoptionSendsNone`,
`LayoutChangeSettleTests` ▸ `restoreSendsNone`). A whole-arrangement
apply — a profile, a composed Standard, a Settings apply, a reset —
ends on `finishArrangementApply(pass:follow:)`; what differs, the
overrides before it and the adoption and bars after it, stays at
its door (`ConfigLoadShapeTests` ▸ `oneTail`).

`docs/design-decisions.md` ▸ *A picked layout is session-only*
owns the product half, including the two residues this
deliberately leaves visible.
