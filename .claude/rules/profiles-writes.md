---
paths:
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+PersistProfile.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SaveAsNewValues.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+ProfileEdit.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+KeepLayouts.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+Tour*.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceReplace.swift"
  - "Sources/KiwiDeskCore/Config/LiveProfileEdit*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ArrangementCommands.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionLensRename.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+RenameReach.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+SpaceRename.swift"
  - "Sources/KiwiDeskCore/App/SettingsLink.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+ProfilesChange.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPaint.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+TourWallpaper.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceCreation.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KeepSettings.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KeepRules.swift"
  - "Sources/KiwiDeskCore/Commands/KeepFamily*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Reach*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookSharedCommand.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookWallpaperCommand.swift"
  - "Sources/KiwiDeskCore/Profiles/KiwiCore+RuleReachSave.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile+OwnValues.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+OwnValues.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RuleTrash.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Move.swift"
  - "Sources/KiwiDeskCore/Config/RenameReach.swift"
  - "Sources/KiwiDeskCore/Config/PageRenames.swift"
  - "Sources/KiwiDeskCore/Config/KeyBinding+Running.swift"
  - "Sources/KiwiDeskCore/Config/RenameRecord*.swift"
  - "Sources/KiwiDeskCore/Profiles/RenamedEntries.swift"
  - "Sources/KiwiDeskCore/Config/KeyRowTable+Renamed.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+Renames.swift"
  - "Sources/KiwiDeskCore/Profiles/RuleReachSnapshot+Followers.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SpaceRename.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+CopyRenames.swift"
  - "Sources/KiwiDesk/Settings/DraftLog.swift"
  - "Sources/KiwiDesk/Settings/ReachPick.swift"
  - "Sources/KiwiDesk/Settings/RuleMoves.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RuleMove.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RuleReachEdit.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+TourBars.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LiveWrite.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LookReach.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LiveProfileWrite.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+LookReach.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SharedLookWrite.swift"
---

# Profiles: the profile writes

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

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

- **A rename re-ids what is live, and never drops it to make another
  (#4362).** Take a live Space through `renameLiveSpaces` ahead of any
  prune, in a Settings Save and in `rename_space` alike, or its windows
  go to the fallback Space (`RenameSpaceCommandTests`,
  `RenameVerbDraftTests` ▸ `saveKeepsWindows`). `rename_space` and
  `rename_lineup` carry the rules, shortcuts and gestures at each
  entry's own reach through `carryRename`, and refuse before any write
  while Settings holds an unsaved draft (`SettingsLink.isDraftDirty`),
  which logs its own renames alone. Encode what a rename takes along,
  and ask whether each of those files can be written, before the first
  write (`RenameSpaceCommandTests` ▸ `newerFilesRefuse`): once the
  Space has its new name, a second try finds nothing to rename.
  `kiwivision.rename_lens` refuses
  the same way; `rename_profile` does not, since an open draft follows
  a renamed profile. `kiwivision.rename_lens` is the one lens verb that
  writes `gui.json`, since what it takes along lives in files, and it
  stores the name alone (`RenameLensCommandTests` ▸
  `storesTheNameAlone`).

- **A verb that changes the profiles themselves tells an open Settings
  window through `SettingsLink.onProfilesChanged` (#4360).** A clean
  draft re-reads its target; an edited one keeps its edits, follows a
  renamed profile and takes the pins a claim put back
  (`ProfilesChangeDraftTests`).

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
through `settleTilingToggle` (#3089)**, a Save's and a keep's alike,
the keep's `.outside` origin laying nothing out again (#4461,
`KeepFamilyTests` ▸ `startKeepStaysPut`) — the tiling-off
families, whose base is `gui.json`'s `tiling` group: it stores a
touched base with `setAppWide(persisting: true)`, after the files,
and the live profile's own values follow the file it wrote there,
never a GUI commit, which keeps live's values while a checklist
reads (`keepingLiveTilingToggle`), so an unrelated Save keeps a
session `tiling.*` value. Where the draft edits a value or whom it
reaches (`savesStoredTiling`), commit the page's stored entry
instead, never the encoded one: its base moves only in
`settleTilingToggle`, after the commit is live (#4398,
`ReachSessionStartTests` ▸ `editBackIsSaved`, `rewrittenValueWaits`).
A Save as New has committed that stored entry to the new profile, so
hand it the saved one afterwards, through `carryOwnValues`' `tiling`
keys (#4513, `SaveAsNewTilingOffTests`).
A live own value is no proof of a stored one, so a page encoder never
reads it as an edit (#4424, `ReachSessionTickTests`).
The draft decides nothing of its own: the sidecar reads the encoded
tables' entries (`TilingOffRowsTests`, `TilingOffReachTests`). A
further such family takes the same door.

**A Settings Save may write OTHER profiles' files and the shared
base (#1393).** An App Rules row's "Applies to" checklist
reaches every profile it names, so a Save on any target writes
each profile a change reached and `gui.json`'s shared rules.
Route those writes through the one `KiwiCore.saveRuleReach`,
which rewrites only the rules a change reached — an untouched
rule is written back as stored, and a profile no change reached
is not rewritten (`RuleReachTableTests` ▸
`untouchedStaysAsStored`, `RuleReachSaveTests` ▸
`uneditedWritesNothing`). Encode a family of several keys from the
table's own entries, never as a difference of resolved values: an
own value equal to the shared one is still the profile's (#4415,
`ScrollGestureReachTests` ▸ `editKeepsAnotherOwnValue`), save a
shortcut's copy, which profiles-keymap.md drops. Ask whether a profile
follows through `RuleReachTable.follows`, which reads the entry, never
by comparing its value with the shared one (#4448,
`RuleReachTableTests` ▸ `equalEntryIsOwn`, `OwnValueStaysTests`); a
family stored as a difference writes an equal own value explicitly,
and a tick that moves no value is still a row of the save pill
(`ReachTickDirtyTests` ▸ `untickIsKept`). A write that does
diff, a copy's, puts those values back through `Profile.keepOwnValues`,
and a family new to it joins there (`ProfileCopyOwnValueTests`, #4417);
what the page's ticks make its own reaches a copy through
`RuleReachSnapshot.writeOwnValues`, the writer a Save uses
(`RuleReachFamilyParityTests` ▸ `ownValuesWriteEveryFamily`,
`ReachTickDirtyTests` ▸ `untickIsCopied`). A trash on a rule records the
tick its label read off the draft, through `ruleNamed`, since the files
may still have the value on the other ground: a ticked profile loses the
rule whatever value it has stored, one left unticked keeps its own, and
a rule the draft added takes no stored one with it. Never rebuild that
from a comparison of values (`RuleTrashReachTests` ▸
`tickedSharedAfterAnEdit`, `RuleTrashReachTests` ▸
`tickedByHandOverAnother`, `RuleReachGroundTests` ▸
`tickWithNothingStored`, #4590).
Move a row to another key through `carryPick`, which records the stored
rule it was opened as; the encode takes that rule from the profiles
ticked at the Save. A key can hold one stored rule and another row, so
ask `storedRule(of:)` or `isForeign`, never the key alone, what a row is
(`RuleMoveOracleTests`, `RuleMoveChainTests`, #4419). Read a draft's
trashes through `standingEdits`, which leaves out one whose rule was
added back as it was (`RuleAddedBackTests`). Ask `RenameReach` whom a
renamed Space or lineup reaches, give a row its renamed Lua through
`KeyBinding.running` so its label follows (#4517), and rename outside
a draft through `RuleReachSnapshot.carryRenames`, never a loop over a
family of your own: a shared entry stays while another profile has the
old name (`SpaceRenameReachTests`, `KeyRowRenamedTests`, #4441, #4442).
A call
may name a Space and a lineup: read the lineup a rename reaches through
`LineupLuaArg.named(in:)`, never `target(of:)`, and never stop at the
first name found (`LineupMoveRenameTests`, #4472). The
draft logs each rename in `DraftLog.renames` before it writes `config`,
and a door that files an entry under another key moves its text there
(`RenameRecord.move`). Ask that record whether a rename or a hand wrote
an entry, never compare names, which may stand for several Spaces by
then (`RenameRecordTests`, `RenameRecordDroppedTests`). Store the reach a
user ticked, never one a rename worked out, save for a row whose stored
rule went back to its own key (`putBack`): a move files the reach it
takes along as carried (`ReachPick`), and `SettingsModel.picked` reads
it. An unasked trash of a renamed entry keeps to
what the rename left it, and Save as new profile… writes the page
without its renames to the page's own profile and what the page shows to
the new one: the source's own values as that Save left them, then the
renames (`giveOwnValues` ahead of `giveRenamed`, #4509,
`SaveAsNewOwnValueModelTests`). A new field a profile may own joins
`OwnValue.all`, which `Profile.takeOwnValues` copies and
`save_profile`'s reply names, or that test's other list
(`SaveAsNewOwnValueTests` ▸ `everyFieldIsAnswered`). A save onto
another existing profile takes them too (`SaveAsNewOwnValueTests` ▸
`existingTakesEveryValue`), and never re-applies the target's file over
live, which would drop every unkept value (`SaveAsNewOwnValueTests` ▸
`sessionValueStaysOutOfExisting`, #4519). Call the door BEFORE
any `gui.json` write in the same Save that reloads the config, which
re-reads the loaded profile's rules (`commitDraft`'s Space mirror
reloads nothing). Its profile writes stay non-adopting
(`ProfileManager.write`), so reaching another
profile never moves `currentName` (#1249). **A rule write from
outside Settings takes the same door with the `.outside` origin
(#1685)**, never `writeThroughLiveProfile`, whose one
`LiveProfileEdit` cannot reach another profile or the shared base:
`set_reach` writes the reach its caller names, refused while live has
a rule change the files do not, since it reads both sides from them
again (#4369, `ReachCommandTests`);
an app rule `keep_settings` writes, the `shortcut.*` and the
`layer.*` verbs take
the encoder's own `RuleReachTable.defaultReach` on the loaded
profile, while a value with a shared one of its own goes where its
leaf names it, the shared one with `RuleReachTable.setShared` and no
profile needed (profiles-change-report.md, #4461) — a shortcut write re-registering the keys from the saved files through
`reregisterStoredKeys` (`ShortcutCommandsTests`) — snapshot
the files after any `gui.json` write it follows, and the door —
not the caller — tells an open draft of ANY target through
`onRulesKept`, whose policy is `SettingsModel.adoptRuleKeep`: a
clean draft re-reads, a dirty one takes each rule the keep changed
on its page on both sides of its diff (`AppRuleKeepTests`,
`RuleKeepDraftTests`). A rule, gesture or
shortcut from the files has the files' names: match it with the draft's
rows through `RenameRecord.inFileNames`, and write it through that
record's `take` or `inPageNames`, which own the page's names, and to the
baseline as it is (#4477, `SpaceRenameReachTests` ▸
`outsideFollowsTheRename`, `outsideGesturesFollowTheRename`). A base
row's chord changed in place
outside Settings fires that same hook from its Core door (#3952,
`SwitcherChordTests` ▸ `tellsTheDraft`).

**The look switch is that door's sibling, with the same
obligations (#1752, #2820).** The page's Shared or own switch and
`look.set_shared` (#4368) write at once through the one
`KiwiCore.saveLookReach`, and only while nothing is unsaved — no
draft edit and no live change left unkept, which each caller asks of
`UnsavedLiveSettings.holdsLookSwitch` (`SettingsModel.lookSwitchHeld`,
`LookReachModelTests`; `LookSharedCommandTests` ▸ `held`):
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
