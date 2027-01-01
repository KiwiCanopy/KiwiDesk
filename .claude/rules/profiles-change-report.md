---
paths:
  - "Sources/KiwiDeskCore/Commands/ChangeReport.swift"
  - "Sources/KiwiDeskCore/Commands/SettingReach.swift"
  - "Sources/KiwiDeskCore/Commands/KeepArrangement.swift"
  - "Sources/KiwiDeskCore/Commands/KeepFamily*.swift"
  - "Sources/KiwiDeskCore/Config/KeptLeaves.swift"
  - "Sources/KiwiDeskCore/Commands/KeepJudge*.swift"
  - "Sources/KiwiDeskCore/Commands/KeepRoot.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AppRuleCommands.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ChangeReport.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ConfigStatus.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+GetSettings.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Keep*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Revert*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+UnsavedLive.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookCommands.swift"
  - "Sources/KiwiDeskCore/App/ChangedSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ProblemReport.swift"
  - "Sources/KiwiDeskCore/Config/AppWideSettings+Keep*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Encoding.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookWallpaperCommand.swift"
---

# Profiles: the change report

Part of [profiles.md](profiles.md), which holds the family's shared
rules and its index.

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
- **A path neither side holds is stored in a report and unknown in a
  keep (#4482).** A reader whose paths come from a diff, or from an
  earlier report as watched ids do, sets `KeepJudge.pathsAreReported`,
  since that proves the value was real. A keep never does: an id typed
  into `keep_settings` may be a mistake (`ChangeReportTests` ▸
  `clearedIsStored`, `LuaOverrideGuiManagedTests` ▸
  `clearedGestureNamesTheSidecar`, `KeepSettingsEdgeTests` ▸
  `unknownPathIsRefused`).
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
  unkept. A new setting command is swept by `KeepSetterSweepTests` ▸
  `settersAreKept`: give it a sample its record cannot shape, or a row
  in `KeepSetterSamples.unkept` with the reason no keep stores it. A
  store only an action writes is review's. Every root is also user-readable through
  `get_settings` (#2782, `GetSettingsCommandTests` ▸
  `wholeDocument`), so a new root carries a stored or Lua-named
  shape, never an internal one.
- **A value a profile may own joins `KeepFamily.all`**, the one table
  the document, the judge and the keep read, in the change that gives
  it a `RuleReachTable` (#4461, `KeepFamilyTests` ▸
  `everyTableHasAFamily`). Where a command can set its shared value
  alone, that value is a leaf under `KeepRoot.shared`, reported in place
  of the value in effect that follows it (`followersDrop`), judged and
  kept without a profile (`sharedWithoutProfile`), and written with
  `RuleReachTable.setShared`, never `apply(.shared)`, which makes an own
  value equal to the old one follow (`sharedEqualToOwn`). A live own value
  the file holds no entry for is stored only while the shared one is,
  and a shared keep writes it where it would move, both with
  `RuleReachTable.setOwn`, which stores one equal to the shared value too
  (`KeepOwnAndSharedTests` ▸ `bothAreKept`,
  `sharedKeepHoldsTheOwnValue`).
- **An app-wide leaf is kept through `keepAppWide` (#4461)**, which
  patches the named leaves into the settled values and writes them with
  `setAppWide(persisting: true)`, never the running value whole
  (`KeepAppWideTests` ▸ `keepsTheNamedValueAlone`). A new app-wide
  member decodes back from its leaf (`AppWideKeepGroupsTests` ▸
  `everyLeafRoundTrips`), and one Settings cannot show or a file must
  not hold is refused in `KeepJudge.appWideVerdict`, never dropped by
  the write (`fadeRefusesTheList`). A map keyed by an app, a title or
  another name of the user's joins `AppWideSettings.openKeyed`
  (#4526), or a value set and removed again reads as unknown
  (`KiwiHubWindowRulesTests` ▸ `clearedIsSettled`) and the exported
  log's header does not count it (`ProblemReportRootsTests` ▸
  `windowRulesStayOut`). The three tiling bases stay
  `KeepTilingBase`'s.
- **An arrangement value joins `KeepArrangement` (#4480).** The
  fallback Space and the lineups are kept through `LiveProfileEdit.kept`,
  and a kept lineup leaves the session's declarations in the same step
  (`LineupStore.settle`), or the next Save undoes the keep
  (`KeepArrangementTests` ▸ `lineupIsKept`, `deletionIsKept`). A pin and
  the screen order are refused as `saved_with_profile`, since
  `persistProfile` alone settles which profile holds the screens. Judge
  such a value as stored before you refuse it, or an AI app hears of a
  saved pin for good (`pinIsSaved`), and keep `screen_order` in the
  document at all times (`screenOrderIsSaved`). A Space's deletion hides
  its pin and what lost it, unless the caller watches that leaf, and a
  rename hides neither (`spaceMovesAnUnkeptLineup`). A pin and the
  screen order never become a Lua-override row, since a slot is read in
  the order live then (`overrideRows`). A leaf here never
  carries a fingerprint into the exported log's header
  (`ProblemReportRootsTests`).
- **Print a value in full in the exported log's header only where
  `KiwiCore.headerSchemas` declares it and it can hold none of the
  user's own text (#4538)**; count it or mark it not shown otherwise,
  since the file may land in public. A new stored value its encoder
  leaves out while unset joins the filled sample, `TilingSettings`'
  or `AppWideSettings.filled`, or it loses its detail
  (`LogHeaderPrivacyTests` ▸ `settersPrintInFull`); a string the user
  or another author writes joins as `ChangedSettings.userText`, never
  as an example of itself, and takes a row in `userTextIsMarked`,
  since nothing finds a new one left unmarked; a value only the shared
  side can hold takes its default in `KiwiCore.headerDefaults`, or the
  header never prints it (`ProblemReportRootsTests` ▸
  `sharedValuesReachTheHeader`); a map keyed by Space
  takes the sample key `anySpace` and one keyed by screen
  `anyScreen`, never each other's. A new keep root of rules or names, or a new member of
  `arrangement`, joins `KiwiCore.headerCounted`
  (`ProblemReportRootsTests` ▸ `everyRootIsRuled`).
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
  keep's write takes (`KeepJudge.edit(of:)`), never off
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
  after the apply. Ask whether a keep or a revert landed through
  `KeepJudge.holds`, never through `verdict(of:)`, which reads a
  leaf that went as unknown (#4481, `RevertShadowOverrideTests` ▸
  `revertKeepsTheRatio`). A setting stored plain in one case and as
  an object in another is one leaf in every shape: a new one joins
  `KeepPointer.isStoredValue`, or its id depends on which two values
  a diff compares (`KeepPointerTests` ▸ `plainOrObjectIsOneLeaf`,
  `KeepPointerTests` ▸ `wallpaperIsOneLeaf`). An open draft takes it as a session-only write,
  through `adoptLiveWrite`'s policy (`RevertSettingsTests` ▸
  `otherLeavesStay`,
  `RevertSettingsApplyTests` ▸ `sizingShadowDrops`,
  `SettingsLiveRevertTests` ▸ `revertIsWired`). A new
  `SessionRatios` field joins `sizingShadows`
  (`RevertSettingsApplyTests` ▸ `everyFieldHasAnEntry`).
- **A verb that paints paints live only (#1685).** `look.apply` and
  `palette.apply` write no file; a wear that must also WRITE takes `writeThroughLiveProfile`
  as the tour's paint does, never a grown `wearLook`, and a verb
  that changes `looks.json` tells an open Settings through
  `onLookLibraryChanged` (`LookCommandsTests`).
- **The look announces itself through one settle (#3924).** Never
  emit `look_change` from a setter or a wear door: the write to
  `tiler.settings` schedules `settleLook`, which alone emits, and a
  boot holds it until `finishBoot` (`LookChangeEventTests`,
  `LookChangeBootWiringTests`).

## A setter of a value a profile may own takes a reach (#4424)

**A command writing one value a profile may keep for itself goes
through `withReach`** and joins `SettingReach.slots`, so it writes the
loaded profile's value unless the call says `shared`
(`SettingReachShapeTests` ▸ `familiesHaveVerbs`,
`rosterMatchesRecords`). Its live own value goes when the profile does
(`dropOwnValues`, `SettingReachTests` ▸ `deleteDropsIt`), and a keep
of it writes that profile alone (`KeepJudge.edit(of:)`,
`SettingReachShapeTests` ▸ `keepWritesTheProfile`).
