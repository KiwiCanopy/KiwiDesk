---
paths:
  - "Sources/KiwiDesk/Settings/Components/Keybindings/**"
  - "Sources/KiwiDesk/Settings/Components/Lua/**"
  - "Sources/KiwiDesk/Settings/SettingsModel+LuaWell*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+OpenRow*.swift"
  - "Sources/KiwiDesk/Settings/OpenShortcutRow*.swift"
  - "Sources/KiwiDesk/Settings/Sections/KeySequencesCard*.swift"
  - "Sources/KiwiDesk/Settings/KeyLayer+KeepIDs*.swift"
  - "Sources/KiwiDesk/Settings/Components/KiwiHub/**"
  - "Sources/KiwiDesk/Settings/Components/Icons/IconGlyphLabel*.swift"
  - "Sources/KiwiDesk/Settings/Components/Common/FocusBorderPreview*.swift"
  - "Sources/KiwiDesk/Settings/Components/Looks/PaletteSceneThumbnail*.swift"
  - "Sources/KiwiDesk/StatusItemController*.swift"
  - "Sources/KiwiDesk/Settings/SettingsNavigation*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+RevealLanding*.swift"
  - "Sources/KiwiDesk/Settings/SettingsView+Reveal*.swift"
  - "Sources/KiwiDesk/Settings/Components/Gestures/**"
  - "Sources/KiwiDesk/Settings/Sections/*Shortcut*.swift"
  - "Sources/KiwiDesk/Settings/Sections/MouseTrackpad*.swift"
  - "Sources/KiwiDesk/Settings/Components/Simple/SimpleKiwiHub*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Shortcuts*.swift"
  - "Sources/KiwiDesk/Shortcuts/**"
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/Onboarding/OnboardingKey*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingGestures*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingModifierNames*.swift"
---

# GUI: the Shortcuts side's rows, glyphs and chords

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## The Shortcuts side's row glyphs (#2529)

**A one-sided line arrow means a focus move, and a folded set
never wears one direction.** A new verb picks another shape
(`ShortcutRowSymbolTests` ▸ `lineArrowsAreFocusOnly`); a new fold
family states its glyph in `foldIcon(for:)`'s switch, which has no
`default` so the compiler asks (`ShortcutArrowShapeTests`). **A
symbol newer than the deployment floor ships as a `FloorSymbol`
with a stand-in the floor has** (`ShortcutSymbolFloorTests`, read
from the OS's availability table, since a newer name resolves on
every machine that runs the suite).

**A glyph SF Symbols lacks as one symbol — a base with a badge in
its corner — is a `ComposedSymbol` in Core's one table, named
`kiwi.*`, drawn by `GlyphImage` in SwiftUI and `SymbolImage.named`
in AppKit, never two symbols stacked at a call site** (#3284). A
SwiftUI surface handed a symbol name it did not spell draws it
through `GlyphImage`; the AppKit half is
[borders-marks.md](borders-marks.md)'s (`SymbolNameDoorTests`),
and the symbol suites check a composed glyph's two parts
(`ShortcutSymbolFloorTests`, `ComposedSymbolTests`). **A KiwiHub
side's symbol is the one `ShortcutsReferenceBuilder.sideSymbol(_:)`**,
and a surface naming a side reads it, never a symbol of its own
(#3284); its docstring lists the readers, a list review keeps.

**A Settings shortcut row draws the panel's glyph for its action
through the one `ShortcutsReferenceBuilder.icon(for:)`**, never a
glyph table of its own (#2670). **Every surface drawing the
`ShortcutGlyph` that returns — a Settings row, the panel, a layer
chip — draws it, symbol or emoji, through `ShortcutGlyphView`
alone, never reading its kind or reaching for `IconGlyphLabel`** (#3267; `ShortcutGlyphDoorTests` ▸
`noSurfaceBranches`, whose `drawers` register a new surface
joins). **A Shortcuts row that holds a setting rather than a key
lays out through `ShortcutSettingRow`**
— its value control in the recorder's footprint, its "Applies to"
in the reach column, text under it at
`SettingsMetrics.shortcutTextIndent` — never a hand-built row
beside it; a new one joins `ShortcutSettingRowSeamTests`' register
only with its reason (`ShortcutSettingRowSeamTests` ▸
`footprintHasOneHome`, `navRowReadsTheResolver`). On a gesture card
it takes `ShortcutSettingRow.Columns.gestures`, the gesture rows'
columns read from `GestureListRow`'s constants, with text under it
at `GestureListRow.textIndent` (#3401, `GesturesScrollWiringTests` ▸
`longSwipesTakesTheRowColumns`). **Every line of a gesture card
lays out through `GestureRowLine` on the card's shared
`GestureRowColumns`, and whatever a row can show joins
`GestureActionFaces`** (#4152 ▸ lane 5a): the card measures those
faces to decide, once for all its rows, whether it draws words or
symbols alone, so a face drawn but not measured overruns the card
(`GestureRowFitTests` ▸ `measureIsTheDrawing`, `seededCardsFit`).
**A setting row
wears the one setting glyph, `ShortcutSettingRow.settingGlyph`, in
the key rows' ink, never a topic glyph of its own**
(`ShortcutSettingRowSeamTests` ▸ `settingRowWearsTheGlyph`).
**A Shortcuts row that mounts a `KeyRecorderField` lays out
through `ShortcutKeyRow`**, so a refused chord's Replace / Go to
sits under the row, across its width, and the title stays beside
the well; a
title with lines under it aligns through `.shortcutLineTitle()`,
and a new mount joins `ShortcutKeyRowSeamTests`' register with
its host (#3258; `ShortcutKeyRowSeamTests` ▸ `registerIsComplete`,
`rowsTakeTheDoor`). The line draws the field's re-checked offer
(#34), never the one stored at the refusal
(`ShortcutKeyRowOfferTests` ▸ `stealFollowsTheHolder`). A row that
does nothing hands its reason to `ShortcutKeyRow`'s `unavailable`,
which dims the line and never the lines under it, and a mount reads
its conflict through `SettingsModel.conflictReading` (#4166,
`KiwiHubOffSideRowTests` ▸ `dimStopsAtTheLine`,
`ConflictRowTreatmentTests` ▸ `oneReading`). **A
recorder's lasting captions go to its row through
`\.recorderCaptionSlot`, never into its trailing column**, where
a long one widens the column into the row's label (#3553): a new
line is a `RecorderCaption` case drawn by `RecorderCaptionLines`,
and a row mounting a `GestureChordRecorder` sets the slot and
draws the lines at `GestureListRow.textIndent`
(`RecorderCaptionSlotTests` ▸ `recordersPublish`, `hostsDraw`,
`gestureMountsAreHosts`). In a key
sequence line the name field or the action's title is the one part
that gives way, the title truncating at its tail with the full name
on hover, while the chord, the icons, the reach column and the
remove keep their size; a new control on that line joins
`KeySequenceIndentTests` ▸ `titleGivesWay` (#3425).
Its action picker takes the opposite line: a
row's name wraps in the fixed popover, never truncates, drawn
through `SequenceActionRowLabel` (#3856,
`SequenceActionNameFitTests` ▸ `longNamesWrap`, `rowsTakeTheFace`).
The Apple Shortcuts picker wraps a user's Shortcut name through
that face too, since two can share their start; a new picker
whose names can share their start does the same and joins a fit
suite (#3877, `AppleShortcutNameFitTests` ▸ `longNamesWrap`,
`rowTakesTheFace`). The shared app picker's one-line row is its
own ruling (#2103 ruling 27).

**A list of `ShortcutRowView`s takes its columns from
`ShortcutPanelColumns`, applied once over the whole list** (#3380,
amended by #3424): the badges against a divider, the chords at the
list's widest, so every section's divider sits at one x. A list
with no gesture keeps no badge column, and a list laid out in
side-by-side visual columns sizes each visual column instead, and
a section with no chord keeps no chord slot or divider
(`ShortcutSectionChordSlotTests`). A new
host of such a list applies it, and
a row with no columns in its environment is a lone row, such as the
hint panel's branch rows (`ShortcutGestureColumnsTests` ▸
`columnsAreWired`). A row gains gestures only through
`withGestures`, behind `JumpPanelController.reference`'s
`gestures:`, which the key sequence hint panel passes `false`: a
step lists its branches and end keys alone (#3428,
`KeySequenceHintGestureTests` ▸ `hintHasNoGesture`), and its
`dropsOpeners:`, which the hint panel passes `false` too, so a
step lists an end key that opens KiwiHub; only KiwiHub's own
Shortcuts side leaves the openers to its side switch (#3695,
`KeySequenceHintOpenerTests` ▸ `hintListsTheOpener`). A Gestures row's label and mark come from one
catalogue lookup handed to `withGestures`, never a closure per
field.

**An Apple Shortcut key is an `.application` row whose Lua runs
`run_shortcut` (#3526), so a reader meaning "an app row" asks
`AppleShortcutAction.isAppRow`, and one meaning "a shortcut row"
`AppleShortcutAction.isRow`, never the kind alone**
(`ApplicationKindReaderCensusTests`, whose register a new
comparison joins with its reason). Its picker's rows wrap a long
name, as the key sequence action picker's line above says (#3877).

**An app's Pocket key row is read through
`PocketAppLuaArg.bundleID(of:)` alone** — profiles-migrations.md ▸ *A verb
the GUI writes into a stored binding* owns the obligation.

## A sided chord is drawn once and spoken in words (#2601)

**A surface drawing a chord takes it from `ChordGlyphs`**, which
names a side as the catalog's word, once per run of same-side
modifiers and glued to it — `Left⌃⌥J`, `Left⌘⌘`, with one space
only between two runs, `Left⌃ Right⌥J` (owner, 2026-11-19,
`ChordGlyphsTests`, `ModifierTapWordsTests`) — and leaves an
either-side chord as Core's plain glyphs; Core names a side by its
letter and never reaches a screen (owner ruling 2026-10-28,
amending #2601's Ruling 1; `ChordGlyphsSeamTests`, whose `allowed`
map is the one copy of who may read the lettered form). A
translated side word fits the recorder's `labelMinWidth` in every
catalog on a one-hand chord of up to three modifiers and a
one-character key, while a longer chord widens its chip
(`ChordGlyphsWidthTests`). The run's word is a second spelling of
a side beside `HyperKeyWords`' key names, by ruling: it names a
GROUP of modifiers, so it agrees with no key noun and stands
before its run, whatever order the key names take. A surface
naming a chord for VoiceOver and on hover goes through
`SidedChordWords`, which reads each drawn run back through the
catalog's own frame as the full key names, so a short word
(`Izq.`) is spoken whole, and names ✦ by `HyperKeyWords.keyName`,
since VoiceOver reads the glyph as a star (#2700,
`SidedChordWordsTests` ▸ `hyperIsNamed`); a surface speaking a
chord takes `label`, never a ✦ replacement of its own. A new chord
surface joins `SidedChordWordsTests` ▸ `surfacesSpeakTheSide` in
the change that adds it. **Which keys still fire an either-side
row beside sided rows is Core's `KeybindingConflicts.sideReach`**,
read through `LayerConflictMemo.reach` and handed to a recorder as
its `SideNarrowing` by `SettingsModel.sideNarrowing`, never a sidedness comparison of the GUI's own
(#3256, `SideReachTests`, `SideNarrowingCaptionTests`). **The
recorder takes a side only from the
`\.recorderSides` environment value**, which each recorder mount
sets beside `\.hyperKeyIsOff` (`ModifierSideRecorderTests` ▸
`mountsWireTheSides`); a new mount joins that needle. **A menu key
equivalent never carries a sided chord**, since it has no side to
draw (`ModifierSidesCardTests` ▸ `menuSkipsSidedChords`), **nor a ✦
chord**, which AppKit's column cannot draw: both refusals are
`KeyCombo.drawsInMenu`'s, which the twin check reads too (#3470,
`StatusMenuHyperChordTests` ▸ `hyperDrawsNothing`). **The status
menu ships a chord row only for a verb whose seeded chord
`drawsInMenu`**, since a row that cannot show its key teaches
nothing (#3485, `StatusMenuHyperChordTests` ▸ `seededChordsDraw`,
whose list a new chord row joins).

## The Shortcuts page's filter

- **A row drawn on the page asks `\.shortcutsFilter` whether it
  shows, and `ShortcutsFilterRows` lists it** (#4152). A census key
  joins the list by its placement; a row with a list of its own — a
  binding, an add row — owes an entry there and a `filter.shows` at
  its mount, or it vanishes under every filter
  (`ShortcutsFilterTests` ▸ `censusIsCovered`, `everyMatchIsDrawn`).
  A new sub-heading or drawer title joins
  `ShortcutsFilterRows.titles(over:in:)`, or it keeps none of its
  rows. A card walks
  `filter.shown(_:)` over its order list and gates each sub-heading
  and drawer on `shows(anyOf:)`.
- **A row under a hand never leaves**: matches go through
  `ShortcutsFilterHold`, never `ShortcutsFilterEntry.matches`
  directly (`ShortcutsFilterTests` ▸ `rowsAreHeld`).
- **A drawer on the page takes `filteredDrawer` for its arrival**,
  never an `onAppear` of its own, which would leave a match folded
  away (`ShortcutsDrawerMemoryTests`).
- **A landing on a named row clears the filter and the drawers'
  memory first**, through `SettingsModel.clearShortcutsFilter()`
  (`ShortcutsFilterTests` ▸ `landingClears`,
  `ShortcutsDrawerMemoryTests` ▸ `landingWithoutFilter`).

## A scroll into the Shortcuts page reaches its row

- **A scroll into the Shortcuts page reaches the row's segment,
  then its part** (#3060, #3184). The page shows one of
  `ShortcutsSegment`'s cases, kept on
  `SettingsNavigation.shortcutsSegment`, and builds that
  segment's parts lazily, so a scroll to an id inside a part not
  shown or not yet built finds nothing. A reveal and a Go to ask
  one door, `ShortcutsPagePart.placing(_:expander:bindings:shown:)`,
  for the part and the segment showing it: a reveal selects the
  segment through `SettingsModel.showShortcutsSegment` before it
  scrolls, and goes on through `SettingsModel.revealLanding(for:)`;
  a recorder's Go to switches the segment in
  `ShortcutsSection.scroll(to:)`; both, and a jump chip, scroll to
  the part's id, and an anchor the door cannot place builds the
  whole segment (`ShortcutsSegmentTests` ▸ `wiring`). A conflict
  naming a row across Built-in ↔ Personal links to it, asking
  `RecorderCoordinator.segmentHolding`, which the page sets to
  `SettingsModel.shortcutsSegment(holding:)` — the same door
  (`ShortcutsSegmentTests` ▸ `conflictLink`); a new conflict
  surface on the page owes the same link through it. A catalog
  control or census container added to the page, or moved between its
  cards, is placed there in the same change — a stale placement
  scrolls to the wrong part and skips the fallback, which no test
  sees (`ShortcutsPagePartTests` ▸ `catalogControlsHaveParts`,
  `censusContainersArePartsOfThePage`). Rows come into view with
  no motion of their own (owner ruling on #3060).

**Open a Personal row in place through `SettingsModel+OpenRow` and
write a Lua well through `SettingsModel+LuaWell`, and keep which one
is open on `nav`, never in a row's own `@State`**: the lazy page
drops a row that scrolls away, and Cancel would then put back the
wrong text (#4152, `LuaWellTests`). A new kind of row that opens is
a case of `OpenShortcutRow`, so opening it closes the others, and an
edit that can take away the row or its Lua ends in `closeStaleRow`
(`OpenShortcutRowTests` ▸ `oneRow`, `stale`;
`OpenShortcutRowWiringTests` holds the call sites). A door that moves the
page's layer or part goes through `pickShortcutsLayer` or
`pickShortcutsPart`, and one that leaves the page calls
`closeOpenRow()` first, so a value still being
typed lands before the well refuses it. Close or commit from the
click itself, never only in an `onChange`: SwiftUI delivers a commit
posted there after the closure has returned, when the well is gone
(`LuaWellDoorsTests` ▸ `landingCommitsFirst`, `foldCloses`). A field
in the well writes through `writeLuaWell`, which refuses a commit
that arrives after Cancel. State keyed by a binding's id relies on a reload keeping the
ids of unchanged rows: a new path that replaces `config.layers` with
a decoded copy calls `keepIDs(of:)` first (`KeepBindingIDsTests`).

**A Lua, app, Apple Shortcut or Pocket app row that gains a control
or a longer text goes through `PersonalRowFitTests`, a line of a key
sequence through `KeySequenceFitTests`**, which lay
those cards out in every catalog at `SettingsShellWidth.goalColumn`
with every mark drawn. On Personal the marks take room only while
they draw (`\.recorderMarksOnDemand`).
