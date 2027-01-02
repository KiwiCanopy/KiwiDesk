---
paths:
  - "Sources/KiwiDesk/Settings/**"
  - "Sources/KiwiDesk/Onboarding/**"
  - "Sources/KiwiDesk/Shortcuts/**"
  - "Sources/KiwiDesk/Updates/**"
  - "Sources/KiwiDesk/BootNotice/**"
  - "Sources/KiwiDesk/CuePlate/**"
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/LookPicker/**"
  - "Sources/KiwiDesk/SpaceOverview/**"
  - "Sources/KiwiDesk/NewScreenSetup/**"
---

# GUI: the shell, the save pill and a diff row's ↺

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## The shell (#678 turn 9, #4152)

Advanced's navigator is the sidebar (`SettingsSidebar`, an icon
rail in a narrow window), and a page is always shown — there is
no Home and no back chip (`docs/design-decisions.md` ▸ *The
sidebar is the navigator, and a page is always shown*). The
conventions a shell change must keep:

- **One offer predicate.** Whether a destination is offered —
  the #18 stored-profile axis — is answered by
  `SettingsDestination.isReachable`, which the sidebar (through
  `SettingsSidebarOrder.offered`), the fallback landing
  (`SettingsSidebarOrder.landing`), the `settingsNavigate`
  guard, search and the reveal all consult; a hand-negated copy
  is the drift #18's one-predicate rule exists to prevent
  (`SettingsSidebarOrderTests` ▸ `membership`, `landing`;
  `SettingsShellSurfacingTests`). Gate no
  destination on the screen count: Screens shows on one screen
  too (#2690; `SettingsSearchTests` ▸
  `screensSearchableOnOneScreen`). **A page's row joins its
  cluster in `SettingsSidebarOrder.groups`**, never a row drawn
  beside that list (`SettingsSidebarOrderTests` ▸ `ruledOrder`,
  `clusters`). **A page the user opens goes through
  `SettingsModel.navigate(to:)`**, which also shows Advanced and
  refuses a page the target hides; a page the target stops
  offering moves through `settleLanding()`, and nothing else in
  `Sources/KiwiDesk` writes `destination`, a binding included
  (`SettingsDestinationWriterTests`). The
  search panel shows NOTHING before
  a query (#1470): the field takes the window's arrival focus,
  so any row drawn before one pops over the page on every open
  (#1468), and `results("")` stays empty so a bare Return
  cannot navigate somewhere unnamed (`SettingsSearchTests` ▸
  `emptyQuery`; `SettingsShellSurfacingTests` needles the query-only
  panel). A "recent destinations" list under the field is a
  second navigator.
- **The sidebar is one Tab stop, and its arrows browse** (#4152
  ▸ 2b, the sidebar's keys). Focus is the page list's
  (`.focusable()` on the list, each row `.focusable(false)`); Up
  and Down open the neighbouring page in sidebar order at once,
  stopping at the first and last row rather than wrapping, and
  the rail does the same. An arrow opens its page through
  `SettingsModel.browse(to:)`, which is `navigate(to:)` with
  `navigationMovesFocus` cleared, so focus stays in the list as a
  source list keeps it — a press that moved focus into the page
  would end the walk at its first step (`SettingsShellSurfacingTests`
  needles the step and the clear). The list wears the platform's
  focus ring, never one of its own, and speaks as one container,
  `sidebar.label`.
- **A page's summary is an answer**: the header's
  `PageSummaryLine` draws its line from the draft through
  `PageSummary` (`PageSummaryTests` holds the derivations), save
  AI's, which is fixed because KiwiDesk cannot read an AI app's
  state (`docs/design-decisions.md` ▸ The AI page sets an AI app
  up and never reports on it), and Shortcuts', which names its
  page's segments from `ShortcutsSegment`'s titles while its
  conflicts take the shout (#3184, `PageSummaryConflictTests`).
  Only the Shortcuts conflict may shout — glyph + text, never hue
  alone.
- **A desk picture takes its plate through `deskPlate` /
  `platePaint`, the picture's one palette writer, and never
  names `SettingsTheme.previewPlate` itself**
  (`PlateGroundWiringTests`): it rides the desktop plate (#786),
  drawn from the draft through the `schematicPalette`
  environment — never an init parameter — on the plate its
  appearance picks (#2859, #3041). **A picture reads the
  paint's values, never branches on its ground or picks its own
  fallback**: a plate view with no writer reads
  `SchematicPalette.unresolved`, and a value the light plate
  needs is an accessor on the paint. Every desk picture takes
  it, KiwiVision's scene included; only the look tiles
  (`LookPlate`, #1740) keep their own ground, whose overlay takes its
  light or dark ink from the one answer for what it stands on:
  `LookPicture.isLight` for a wallpaper (#3925), else
  `LookPattern.isLight` (#3927); the look picker's caption takes its
  ink and its shade from `LookCaptionShade`, and no drawing carries a
  shade of its own (#3976).
  **No view forces an appearance where the plate paint could read it** — a
  `colorScheme` write, `preferredColorScheme`, an AppKit
  appearance set; a file in the Settings trees that must joins
  `PlateGroundWiringTests` ▸ `appearanceWritesAreRuled`'s
  register with its reason (#2871). On the dark
  plate the fold floors against it; on the light one a failing
  ring darkens (`lightRingHex`, #3041) and bars keep the look's own
  colours, with no ink floor. `DeskPlatePaletteWiringTests` pins
  the per-struct palette consults, the floor and the shared
  border-width remap; `PlateGroundTests` the ring over the
  bundled looks.
- **A per-row surface explains; an aggregate surface counts only
  what the user should act on (#1094, live-read #1105).** A ⚠️
  on one row and a ring on one key show everything
  `SystemShortcuts.map` knows, dormant chords included — that is
  the moment a user asked. A count or a banner reads
  `SettingsModel.actionableConflicts()`, which drops a chord
  macOS has switched OFF right now: `⌃⌥⌘8` is a SEEDED default
  and also Invert Colors, so counting it while dormant alarms
  every install with 8+ Desktops about a chord that works, and a
  count that can never reach zero never clears — while a user
  who HAS enabled Invert Colors owns a live chord and gets the
  count. The enabled bit is read live from
  `com.apple.symbolichotkeys` at the GUI boundary
  (`SystemShortcutEnablement`; Core stays a pure description of
  chords, and an absent plist entry falls back to the shipped
  default), injected per model so no suite reads the host. A
  further host-preference read takes that same shape — a
  GUI-boundary enum behind a `SettingsModel` seam that
  `makeTestModel` pins inert — and `MacSettingReadTests` ▸
  `seamPolarity` is the census of who may spell
  `CFPreferencesCopyAppValue(` (#1365).
  #1094's first fix wired only one of the aggregate readers, so
  a new aggregate surface routes through that accessor — or
  `disabledSystemShortcuts()` for the per-shortcut half — rather
  than re-deriving the filter; `ConflictAccessorRoutingTests`
  holds every `KiwiDesk`-tree `KeybindingConflicts.` call to its
  allow-list and pins the seam's live-default polarity.
- **Since #1126 the row reads that same bit to pick its TIER,
  and two obligations fall out of it.** A row surface takes the
  machine's shortcut state — the disabled set and the other
  input-source chord (#3319) — from the one `\.systemShortcutState`
  environment value, wired ONCE per section render — never
  `model.systemShortcutState()` per row, which is N+1 live
  preference copies and lets two lines of one banner disagree.
  And a surface narrating a system conflict picks its wording
  through `ConflictSeverity.of` rather than re-branching on
  `Conflict.target`, because the tier is not in the target alone:
  an enabled symbolic hotkey is DEAD for a Carbon row (macOS
  answers the press first — measured, `docs/design-decisions.md`
  ▸ Shortcuts), save one KiwiDesk wins or shares on the row's
  press path, asked of the one `SystemShortcut.answer(on:)` with
  the path the target carries, or Carbon's while
  `SystemShortcutState.tapRefused` (#3136; `PressPathSeverityTests` ▸
  `refusedTapIsDead`), ahead of the plist bit, save a ⌘Space row
  the tap can take, which says nothing while Spotlight does not
  answer it: a row asks `SettingsModel.conflictReading`
  (`ConflictRowTreatmentTests` ▸ `oneReading`), whose tier is
  `ConflictText.severity`'s, never `of` alone
  (`PressPathSeverityTests` ▸ `spotlightOff`) — a step
  key asks it through `ConflictSeverity.ofStep`, never a reading
  of its own (#3239, #3311, #3504; `PressPathSeverityTests` ▸
  `leaderAndStepAgree`) — a shared chord reading
  `.firesWithMacOS`, never dead and never a win
  (`FiresWithMacOSTextTests`), a
  disabled one merely dormant, and a chord every app's menus
  carry is won by KiwiDesk with the apps paying. The tier and
  its sentence reach a row as ONE `ConflictReading`, a `let`
  with no default so the memberwise init requires it — two
  parameters let a mount draw the outline without the words,
  which is hue alone. `ConflictRowTreatmentTests` pins the
  wiring; `ConflictSeverityTests` ▸ `classesArePartitioned`
  holds the two chord facts disjoint.
- **An offer drawer stays mounted once bound, and its unlock
  asks about the drawer's own concept, never a sibling's rows**
  (#1125, #2655). The drawer never swaps for a bare list once
  bound — a container that changes kind under the user's own
  commit tears down the control they committed with — and it
  opens on arrival from the resolver's verdict, never forced
  shut. The concept may be wider than the rows (the Track
  drawer's is the layout in play, #1440). The Track drawer in
  Move windows (`ShortcutsTrackOfferTests`) is the instance; where
  a container's `.immediate` tier holds an offer, its order list
  is the census rows carrying exactly the gate its `bound`
  consults (`ShortcutsCensusRenderTests` ▸ `moveWindowsTier`), and
  a family joining that drawer takes that gate.
- **The macOS Desktops moves drawer is no offer** (#4233): a move
  row, the drawer and its search entry exist only while that exact
  command has a key, saved or drafted, in any layer
  (`MacOSDesktopsPredicateTests` ▸ `movesFollowTheExactCommand`,
  `clearedRowStays`).
- **A new surfacing branch or one-line wiring decision in the
  shell joins `SettingsShellSurfacingTests` in the same change**, keyed
  on its use site — the Monitors lesson, which this shell
  inherits whole.
- The save pill's unsaved count (the header carries none — the
  pill is the draft's one narrator) is the ROW COUNT of the
  popover's own list, `SettingsDiffRowSource.rows(for:)`, and
  **every reason the pill appears owes a row in that list**: a
  config leaf through `SettingsDraftDiff`, whose every-leaf
  attribution net (`SettingsDraftDiffTests`) is what a new
  `GuiConfig` or `TilingSettings` field reds until its census
  row exists, live drift through the ONE
  `SettingsModel.profileDrift` verdict the header's status line,
  the pill's presence and `driftRows` all read (#1197,
  `SettingsDriftRowsTests` ▸ `surfacesShareTheVerdict`), and an
  unsaved live setting through Core's keep judgement,
  `KiwiCore.unsavedLiveSettings`, diffing the two sides it hands
  over and never the draft's baseline, asked again through the one
  `refreshUnsavedLive` wherever live or that baseline can have
  moved, through `liveSettingsMoved` where live moved, which first
  lets the draft's unedited leaves follow (#3098, #2262,
  `SettingsLiveRowsTests` ▸ `wiringReadsTheVerdict`,
  `UnsavedLiveSettingsTests`) — and a Settings Save lays only the
  draft's own settings edits over live as it is AT the Save
  (`TilingSettings.rebased`), never the draft's settings whole,
  which would put back every live change since the seed, the
  rows it lists as kept among them (`SettingsLiveSaveTests`). A
  surface deriving one of those
  verdicts for itself is how the pill came to say "Unsaved
  changes" over an empty list, and no scan sees a second
  derivation, so that is review's. A surface stating an N beside
  a visible list derives the N from that list's rows, never
  from the settings count — a per-instance family made the
  two disagree on sight (owner 2026-08-10).
- **A durable marking and a transient pointer state never
  share a property** (#1173). Hover shipped on a card's border,
  where the #760 marking then lived, so the two
  differed only in strength — and pointing at a marked card
  OVERWROTE the channel carrying its marking, which no
  strength ceiling can fix. Separate them by what they ANSWER,
  never by degree: the border says what a thing IS, a
  neutral fill lift says where the pointer is (the idiom
  `hoverHighlight` and `ShortcutLayerChip` already keep — the
  accent is reserved for identity and selection). The two then
  compose instead of one erasing the other. **A clickable tile or card
  is the owner's exception (#3042):** it answers the pointer with
  `hoverEdge` and `hoverRise(_:in:)`, no fill change
  (`HoverRiseAdoptionTests`; `docs/ui-patterns.md` ▸ *Hover confirms
  custom hit areas* names the surfaces), KiwiHub's tiles excepted
  ([gui-kiwihub.md](gui-kiwihub.md) ▸ *In KiwiHub, rows fill and
  tiles ring*). The pointer still never replaces a marked stroke: selection's colour and weight win, and a
  selected stroke stays heavier than `hoverEdgeStroke`. `hoverEdge` is
  a neutral of its own, apart from `accent` by `ColorVision`'s
  separation floor in both appearances
  (`SettingsThemeContrastTests` ▸ `hoverEdgeSeparatesFromAccent`), so
  colour keeps #1173's split: accent for selection, neutral for the
  pointer. A selected surface whose click changes nothing
  stays flat and carries a check; a Screen card's click deselects, so it
  rises, `screenCardStrokeSelected` the mark by ruling. A marking other
  than selection returning to a tile's or card's edge takes its own
  channel, which is review's. `hoverRise` owes its host two things: a host that clips
  keeps room for the rise and the shadow (`SidewaysStrip` draws its
  `StripRun.endRoom` and `StripScrollerRoom`'s `floor`), and a surface
  whose shadow reaches an opaque sibling raises its own `zIndex`, on the
  view the sibling sits beside: a trait set inside a `Button` label is
  taken not to reach it (SwiftUI's model, unmeasured 2026-11-06). A tile on a ground other than
  `card` owes a choice, since the rise fills under it: the setup tour
  passes `PaletteTile`'s `rises: false`. What every other control does
  under the pointer is `docs/ui-patterns.md`'s. A searchable dropdown's
  `DropdownCursor` IS the selection Return reads, so real
  pointer motion may move it there (`DropdownCursorWiringTests`)
  and nowhere else — a list whose selection anything beyond
  Return reads keeps the pointer apart, as KiwiHub does
  (`JumpHoverTests`).
## A diff row's ↺ (#792)

**A census key that names a model path owes a writer in
`SettingsRevertRegister`**, written against its census id, which
is its Swift path — `SettingsRevertRegisterTests` reds a key
without one, a writer copying another key's path, and two parts
naming one key. **A diff-row producer states how its rows revert**:
a row offers no ↺ until it does, so only a key's own readout rows
take the register (`SettingsDiffRowSource`), and a new producer
sets `SettingsDiffRow.revert` or draws none. **A writer reverting
state written together reverts it together** — a Space through
the Space doors, a bar's edge with its per-screen map, a rule with
its reach through the one `RuleFamilyField` table, held to every
family beside `copyRuleHalf` and `adoptRuleHalf` by
`RuleReachGuiParityTests`, a shortcut binding with the bindings its
chord moved between, read from the one `BindingRevertSet` the ↺'s
words read too (#2412, `BindingRevertSetTests`), a gesture row with
the key it moved from, through the one `GestureRowInstance`
(#3183, `GestureDiffRowsTests`) — and a ↺ that
takes more than its row asks first, a whole layer or lens, the
"Layers edited" row (`SettingsRowRevertGroupTests` ▸
`onlyShortcutsAsk`) and, while numbers it takes are listed beside it,
a gap's "Focus border width" (#4608, `GapChoiceRevertTests`) — and the
`docs/design-decisions.md` entry names each such group
(`SettingsRowRevertTests`). A rule-list row's instance is a
`ListEntryInstance`, minted and parsed by that one type. **Other
profiles that changed exactly as the edited one did fold into its
row as a reach label, joined on `SettingsDiffRow.subject` and
never on the label** — in `SettingsDiffRowFold`, which review
holds as the one fold; a row whose one change is two rules joins
on its second through `pairedSubject` alone, read there alone (a
gesture move, #3225) — and a producer whose rows another
profile's reach can name states the subject's family, the list
producer taking it as a required argument (`ReachRowFoldTests`,
and `ReachRowFoldFamilyTests` per family, which reds on a reach
row left unfolded). **A rule family draws its reach rows in
`reachDiffRows`, with an arm in `revertRuleReach`**: the draft sees
a checklist pick, "All profiles" included, only there, so a
family without them loses it (`ReachTickDirtyTests`, #4381).

**A draft row and its ↺ read the saved values through
`SettingsModel.diffBaseline`, never `cleanConfig` raw** (#4435,
`DiffBaselineReadTests`): it has the draft's Space renames replayed on
it, so a rename is its one `.spacesName` row and a ↺ beside it keeps the
new name (`SpaceRenameDiffRowTests`). A diff taken from `cleanConfig`
hands `SettingsDraftDiff.between` the `draftLog` with it. `cleanConfig`
keeps the files' names, which is what a live row, a write and a sync
arrival compare with, and what a shortcut layer put back whole starts
from ([profiles-drafts.md](profiles-drafts.md)). The other profiles' side of a rule or shortcut
reach row is `reachBaseline`, for the same reason.
After a Save whose Spaces landed and whose rules did not, read the
saved rules, shortcuts and gestures through `RenameRecord.landedSpaces`,
and never rewrite `cleanConfig` or `ruleReachStored` to the landed names:
the next Save repeats the whole write from them (#4485,
`SpaceRenameReachTests` ▸ `refusedListsTheEditAlone`).

**A diff row narrates its value through `SettingsValueReadout`**,
whose totality net covers every model-path census key
(`SettingsValueReadoutTests`).

**The settings one control writes together are one row while they
agree, folded where rows are narrated and never in the diff**
(#2450). A group is a master over its members, by axis, in the
one table, `SettingKey.summaryAxes`; a surface that counts or asks per
census key — the pill's rows, the live rows, the sync sheet — folds
through `SettingKey.summarized`, never a fold of its own, and
hands it the members a list beside it already narrates as
`apart`, stated at every call. The one other fold is Simple's look
row (#2745), which folds the pill's draft rows last and never
reaches the live rows or the sync sheet.
`SettingsDraftDiff` stays per member, since the live rows and the
sync adopt compare key sets taken from different diffs. A key added
under a master's path joins its group (`SettingsSummaryGroupTests`
▸ `membersAreComplete`), and a new acknowledging master either owns
its followers through `masterWrites` or joins the table
(`SettingsSummaryGroupTests` ▸ `groupsMatchTheMasters`).
