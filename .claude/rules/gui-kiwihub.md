---
paths:
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/LookPicker/LookPickerController*.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverviewController*.swift"
  - "Sources/KiwiDesk/Shortcuts/ShortcutsSheetView*.swift"
  - "Sources/KiwiDesk/PanelScale*.swift"
  - "Sources/KiwiDesk/PanelEntrance*.swift"
  - "Sources/KiwiDesk/AppDelegate+KiwiHub*.swift"
  - "Sources/KiwiDesk/Settings/Components/KiwiHub/**"
  - "Sources/KiwiDesk/Settings/Sections/KiwiHubSection*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+KiwiHub*.swift"
  - "Sources/KiwiDesk/Settings/Components/Simple/SimpleKiwiHub*.swift"
  - "Sources/KiwiDesk/Settings/Components/Gestures/Gesture*Row*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingGroups*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingNavRow*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+ConflictMessages*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+ConflictReading*.swift"
---

# GUI: KiwiHub's marks, keys, size and picks

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## In KiwiHub, rows fill and tiles ring (#3210)

- **In KiwiHub, rows fill and tiles ring (#3210).** A list row — a
  Windows row, a Spaces-side line — takes the solid `paint.selection`
  fill for its selection, as native lists do. A tile — the app strip,
  a layout tile, a Spaces-side icon — takes a 2 pt `paint.selection`
  ring with no fill over its unselected inks, and the ring alone
  while it is also under the pointer
  (`KiwiHubTileSelectionTests` ▸ `tilesRing`, `rowsFill`). The one
  ring a row takes is the outline of the lineup selected on the
  overview's strip, unfilled, and no line is filled meanwhile (#4229,
  `DesktopsLineupKeysTests` ▸ `wiring`). A
  tile's hover on a filled row — the selection's whole fill, never
  a drop target's tint — lifts in the row's selection ink, never
  `rowHover` (#3264, `KiwiHubTileSelectionTests` ▸
  `filledLineHover`). KiwiHub's
  tiles are an owner exception to #3042: on a bare row the pointer
  lifts them with `paint.rowHover`, never `hoverEdge` or
  `hoverRise`. A resting
  plate on a tile, such as All's plate, takes a neutral fill that is
  no hover colour, and a tile's window count wears the shelf's group
  badge, tinted or not, as the Space Bar's does (owner, 2026-11-20;
  `KiwiHubTileSelectionTests` ▸ `stripPlatesAreNeutral`,
  `KiwiHubBadgeTests`). A current view chip takes a filled check
  circle in its own ink, never the accent, and its name goes semibold
  over the width every chip reserves; the #3042 exception and the
  mark are review's.

## A KiwiHub list wraps on a fresh press only (#2897)

**A KiwiHub list's one-row or one-item step goes through
`JumpList.stepped` with `wrap: !repeated`, and Page Up / Page
Down never wrap.** The held flag comes from the panel's
`onKey`, which carries `NSEvent.isARepeat`, never from a re-read
of `NSApp.currentEvent`; keep `JumpModel.handle(_:repeated:)`
free of a default, so a new key path must state it. A new list — the
Desktop list included — takes the same door
(`JumpListTests`, `JumpScopeModelTests` ▸
`viewWrapsOnAFreshPress`, `JumpPanelEventTests` ▸
`controllerPassesTheRepeat`). A key that picks or changes something
acts on its fresh press alone: `JumpKey.repeats` decides, at `handle`
(#4343, `JumpHeldKeyTests`); the argument is
`docs/design-decisions.md` ▸ *A KiwiHub list wraps on a fresh
press and stops on a held key*.

**Under a query a KiwiHub side's keys land only where the side
does not dim** (#3135, #2309, #3624): a step filters on the one
predicate the side dims by, and a step from a dimmed selection
lands on the nearest undimmed item in its direction, wrapping
through `JumpList.stepped` (`DesktopsSearchTests` ▸ `matchOnly`,
`DesktopsSearchSettleTests` ▸ `offStopSteps`). A filter over names
asks `JumpSearch.nameMatch`, never a match of its own — the Shortcuts
side alone reads its labels through `ShortcutsSheet.matchRange`, which
Settings shares — and a query that `JumpSearch.isBlank` calls blank
filters nothing, though Esc still clears it (#4344,
`DesktopsSearchTests` ▸ `foldsAccents`, `blankDuringACarry`). Each side rules its
own click: the strip and the View side refuse a dimmed item, and
the Spaces side takes one, a click there being an act on a place
(`DesktopsSearchSettleTests` ▸ `clickSkipsTheBeep`).

## KiwiHub sizes in the rect it fits (#3570)

**A KiwiHub width, height or place is asked of `JumpPanelRoom`,
built from the rect the panel fits — a screen's clear area or a
screen area's (#3572) — never of `NSScreen` beside it**, and a
side's size rule is `JumpPanelRoom.fit(of:)`, never a scope test
of its own (`JumpPanelRoomTests`). A refit sizes around the field
row's opening anchor, never the frame's left edge, so the panel's
top never moves on ⇥ (`JumpPanelShapeTests` ▸ `refitHoldsTheAnchor`),
and the field row rides the panel's edges with no animation of its
own (`JumpFieldRowTests`);
a side's rendered width and height stay inside its own limits
(`JumpPanelCeilingTests`). A metric the Shortcuts column plan
estimates is read from `ShortcutsSheetView`'s statics the drawing
uses, never a literal beside them (`ShortcutsSheetEstimateTests`).

## A key panel grows in on its layer (#3203)

**Scale a key panel's content through `PanelScale`, on its host
view's layer, never with a SwiftUI `scaleEffect` on a view that
contains a scroll.** A SwiftUI scale re-rounds the scroll's clip on
each frame, so a list drifts while the panel opens and ends off its
rest (0.5–2.9 pt in a hosted render and 4.4 pt on a device, both
2026-11-11), and a late scroll back shows as a jump. A new panel
with an entrance calls `PanelPresence.enter(_:)` once its window has
its opening size, ahead of ordering it in, and adds its own case:
`PanelScaleTests` ▸ `listStandsStill` and `PanelScaleTests` ▸
`controllerEnters` hold KiwiHub alone.

## The app strip's back key follows its opener (#3135)

**The Windows side's back key is derived from the last-app opener's
live binding, or the chord that opened KiwiHub, through the one
`JumpKey.back(of:hyperHeld:)` — the opener's chord with ⇧, a ✦
opener's only while Hyper is held — and passed at both of `JumpPanel`'s key doors,
never a chord spelled in `JumpKey` and never a binding row of its
own** (owner, 2026-11-09; `JumpStripTests`, `JumpStripModelTests` ▸
`stripWiring`). It is matched ahead of ⇥ and the Lua alternatives,
so neither can shadow it. Report it as `kiwiHubBack` whatever the
chord, and let `KeybindingManager.takeBackChord` alone decide whether
the keyboard tap takes it ahead of macOS; a taken press returns
through `deliverBackChord` (#3136, `KiwiHubFollowWiringTests`,
`MacOSChordHoldTests` ▸ `backKey`).

## A gone window's row never leaves an open list unasked (#4539)

**When a window leaves Core's state, call `JumpModel.windowGone`,
never `reread`**, which lets rows join and is for the user's own act.
`windowGone` removes only `isExtra`
rows, and only while `touched` is false, so a new door the user acts
through sets `touched`. A gone row also leaves when the user picks it,
presses ⌘W on it, types or switches sides. "Gone" is `KiwiCore.jumpHolds`, never the
event's id, since a minimize raises the same event for a window still
in reach. A pick and ⌘W ask `holds` before any refusal (`JumpGoneRowTests`).

## A KiwiHub pick asks Core at the press (#2885)

**Every Windows-side pick — a key, a click, a digit, a VoiceOver
action — goes through `JumpModel.pick`, never `onPick` beside it**,
save ⌘↩ on a strip tile with no row, which takes the tile's own
`JumpModel.newWindow(tile:)` door and asks Core the same way
(#3704, `JumpNewWindowModelTests`),
so a pick Core refuses at the press stays in the panel with its
reason, its sound through Core's one `soundPanelRefusal` door and
its words, and one Core lets through reaches the verb, whose pill
answers a change since. The press reads Core's `swapRefusal` /
`moveHereRefusal`, never the snapshot's block, and a row draws its
reason from the snapshot's `JumpEntry` blocks, which Core derives
from the verbs' own verdicts (`SwapBlock`, `moveHereVerdict`) —
never a gate re-spelled in the GUI (`JumpRefusalRowTests` ▸
`controllerWiring`, `pressAsksCore`; `RefusalCueSeamTests` ▸
`noSoundOnlyCue`). **Which pick a Windows chord makes — ↩, a row
click, a ⌘ digit — is read from `JumpPick.of` alone (#2931, #3704),
the digits reading it with ⌘ set aside, never a modifier test beside
it; a ↩ chord it answers nil for is
`JumpKey.dead`, the system beep wired in the controller, and never
a refusal (`JumpChordTableTests`). **An Applications row (#3704)
takes the same door**: its ↩ asks Core's `openAppRefusal` and opens
through `KiwiCore.openApp`, its other picks are dead chords, and
its rows rank through Core's `JumpSearch.nameMatch` alone, never a
matcher of the GUI's own (`JumpAppRowTests`). Read the installed
apps on a KiwiHub path only through `InstalledApps.scanned`, which
never starts the scan (#3276, `JumpAppRowTests` ▸ `wiring`).

**A KiwiHub pick — ↩, a ⌘ digit or a click, on any side — reads its
modifiers through `JumpModel.pickModifiers`, never
`NSEvent.modifierFlags` or an event's flags beside it, and every
door that opens KiwiHub or steps its strip latches what is held
through `JumpModel.latchOpener`** (#3168): a modifier still held
from the opener counts for nothing until it is let go, so ↩ under
the ⌥ of ⌥⇥ jumps. The built-in ← → take the same read, so they
step under the opener's ⌥ as ↑ ↓ do (`JumpStaleModifierTests` ▸ `arrowsUnderTheOpener`).
⌘Q, ⌘H, ⌘W and ⌘M, ⌘1–9 on every side (#4353, `JumpOpenerCommandTests`),
the overview's ⌘← ⌘→ (#4229), ⌘S (#4234), ⌃⌘↩ and ⌃⌘1–9
(#4472, `DesktopsMoveLineupKeyTests` ▸ `afterAStep`,
`DesktopsChooseLineupTests` ▸ `keys`), and the
Clipboard side's ⌘D, ⌘Z and ⌘⌫ (#4167,
`ClipboardSideKeyTests` ▸ `stale`) are the one exception: read a ⌘ still held from the opener as held, and any other
stale modifier as let go (#3951, `JumpActKeyTests` ▸
`heldFromTheOpener`, `DesktopsLineupKeysTests` ▸
`stepUnderTheOpener`). A lineup step latches its ⌘, so ↩ under it shows
the lineup rather than picking a window up, and a step that does nothing
latches nothing (`carryLatchesNothing`). The latch reads only a press
that reaches the panel: a layer's shortcut on the held chord runs first
(#3761), as the default ⌃⌥⌘← ⌃⌥⌘→ and ⌃⌥⌘ digits do under ⌃⌥O. Never
claim a KiwiHub key works under an opener's modifiers from a panel test
alone. A new
opener door or a new pick reader joins
`JumpStaleModifierTests` ▸ `wiring`.

**Letting go of the last-app shortcut picks through
`JumpModel.noteRelease` and `landRelease` alone, on the keys of
`firingCombo`** (#3964). A step that leaves KiwiHub open and does
more than move the selection or step the strip by key keeps it open:
answer `JumpKey.keepsOpen` for a key, say a refusal through
`noteRefusal`, and call `stayOpen` from any other door; a move never
does (`JumpReleaseTests` ▸ `staysOpen`, `movesKeepWaiting`). Read the
keys again wherever a release can go unheard: before the panel takes
the keyboard, which it then never does (`neverTakesTheKeys`), as it
becomes key and as it draws (`JumpReleasePanelTests`). Hyper has no event
flag, so take its release from `HyperPhase.letGo`, never from the end
of its hold (`LetGoHooksTests`). Between
`noteRelease` and `landRelease`, let through a press made before the
let-go and drop one made after it, at both key doors
(`JumpRelease.isLate`, `JumpReleasePanelTests` ▸
`keysBehindTheLetGo`, `typingBehindTheLetGo`). The argument is
`docs/design-decisions.md` ▸ *Letting go of the last-app shortcut
switches*.

## A KiwiHub footer hint lights from the key map (#3667)

**A footer hint lights where `JumpKey` reads the held keys as the
press its own written chord names, and that press acts** — a
Desktops hint through its `DesktopsHint` chord, a Windows pick
through `JumpPick`, the opener through `JumpKey.isOpener` and
`isBack` — never a modifier test beside them; a bare key lights
only as ↩'s pick. **A hint reads the set its key's press reads
in `JumpPanel.key(for:)`** (#3677): the latched `modifiers` where
the key is in `JumpKey.picks`, is Esc or is a built-in ← →, with the
opener's ⌘ added where `JumpKey.readsHeldCommand` says so (#4353), the footer's
`now`, ⌃ counted, otherwise; both sets come from one
`noteModifiers` call, and every footer mount passes both
(`JumpFooterReadingTests` ▸ `readsAsThePanel`, `mountsPassBoth`).
**A new lit hint asks `JumpFooter.isTaken` for every key it names**, since a
shortcut of the current layer runs ahead of the panel (#4267,
`JumpFooterTakenKeyTests`). A new ⌘ number asks the same
`JumpLayerKeys`, through `shown`, and is hidden where it is taken
(#4269, `JumpTakenNumberTests`), and asks `JumpInput.number(on:)`,
never whether ⌘ is held, so it shows only where its digit acts
(#4274, `JumpNumberActsTests`).
**The side switch is the last hint on every side**, lit wherever
`JumpKey` reads Tab as a side step, so a hint added after it takes
its light. A line fits on every state in
`JumpFooter.fittingStates`, a state the model can reach joining it
(`JumpFooterReadingTests` ▸ `modelStatesAreFitted`), and the
Windows line sheds by `JumpFooterSlot.Role`, never by position
(`JumpFooterLitTests`). **Under ⌘ alone, Windows and an opened
Desktops Space draw `JumpFooter.commandLine` instead: light a hint
for ⌘Q, ⌘H, ⌘W or ⌘M where Core's `jumpActRefusal` lets it act, and
keep all four keys in the line in every shipped language, folding
their words before one goes** (#3951, #4528, `JumpFooterActTests` ▸
`lighting`, `shedding`, `fits`, `JumpFooterReleaseTests` ▸
`commandLineFits`). **Where the held keys
press a follow on Desktops and a lineup can show, draw
`JumpFooter.moveLineupLine`: take its lineup from
`DesktopOverview.moveLineups`, Core's own pick, and shed neither
⌃⌘↩ nor a lit ⌃↩** (#4472, `DesktopsMoveLineupTests` ▸
`footerWords`, `shedding`, `fits`, `DesktopsChooseLineupTests` ▸
`shedding`). Offer the numbers of
`DesktopsState.lineupChoices` alone under ⌃⌘, on the chips and in that
line, and index `showableLineups` for them, so ⌘N and ⌃⌘N name one
lineup (`DesktopsChooseLineupTests` ▸ `numbers`, `chips`). The argument
is
`docs/design-decisions.md` ▸ *The footer lights one hint*, as
amended by #3667, and the opener latch's #3677 amendment.

## A reader of the sides asks for the ones that are on (#4166)

Read `KiwiCore.kiwiHubSides`, or `JumpModel.sides` inside the panel,
for a list of KiwiHub's sides, never `allCases`, and open a side
through `KiwiCore.showKiwiHub`, never the panel's `toggle`, so a side
turned off is drawn, named and opened nowhere
(`KiwiHubSideReaderTests` ▸ `readers`, whose `allowed` map names the
reads that want every side; `KiwiHubSideDoorTests`). **Turn a name
into a side through `KiwiHubSide(named:)`, never `rawValue`** (`KiwiHubSideReaderTests` ▸ `names`), and let
the Clipboard side follow the history's own switch through
`KiwiHubSides.shown(clipboardOn:)` (#4167, `ClipboardHubSideTests`):
a value read before the core's is `KiwiHubSides().shown`, which leaves
that side out. A piece that
points at another side — the switch, a ⇥ hint — is left out while one
side is on (`KiwiHubSidesPanelTests`). A printed opener comes through
`ShortcutsOpenBinding`, and a list of shortcuts or gestures outside
Settings drops what `KiwiCore.opensOffKiwiHubSide` names, since an off
side's chord is macOS's again (`KiwiHubOffSideListingTests`). In
Settings, where a side comes back, keep an off side's rows: dim them,
keep the chord, link to the KiwiHub page through `KiwiHubSideOffNote`,
and read a row's conflict and its narrowing through
`SettingsModel.conflictReading` and `sideNarrowing`, which answer for
no chord an off side gave back
(`KiwiHubOffSideRowTests`; `ConflictRowTreatmentTests` ▸ `oneReading`).

## The overview's strip takes the selection off the lines (#4229)

**While a lineup is selected, `DesktopsState.place` and `window` are
nil; the line and window left wait in `strip`** (#4229), so ⌘W, the
footer and VoiceOver cannot act on or name a line the keys no longer
stand on. A new way onto the strip goes through `select(lineup:)` and
one off it through `leaveStrip()` or a `select` of a line, never a
write beside them (`DesktopsLineupStripTests` ▸ `noLineIsSelected`,
`DesktopsLineupKeysTests` ▸ `actsReachNothing`). Take which lineup is
current, which Spaces it would show and why it cannot from
`DesktopOverview.lineups`, which Core builds from `lineupReadings`,
and ask `overviewLineupBlock` again at the press.

**⌘S adds only a selected temporary lineup, asks
`lineupScopeRefusal(of:)` at the press and leaves KiwiHub open on the
name the add gave it** (#4234, `DesktopsTemporaryLineupTests` ▸
`addsToTheProfile`, `reloadSelectsTheNewName`, `wiring`).

## An overview line leaves out a part, never a fact (#4460)

**Read which parts a Space's line draws from
`DesktopOverview.spaceParts`, in the view and in `DesktopsGeometry`
alike, never from the app-wide value beside it**, so the label's
reserve and the drawn line answer from one reading
(`DesktopsGeometryTests` ▸ `bothPartsWidenTheLabel`). Core fills a
line's icon and layout whatever is shown (`DesktopOverviewTests` ▸
`linesCarryTheirIcon`), and an open overview reads again through
`spacePartsChanged()` (`KiwiHubSidesPanelTests` ▸
`openOverviewReadsTheParts`). In a KiwiHub list,
draw a Space's icon through `SpaceGlyphView`, in a row as in the
tile, and keep the tile in the line's own ink, so a digit never
reads as part of the ID.

## KiwiHub's input stays off the panel body (#4016)

**KiwiHub's per-event input — the held modifiers and the pointer's
lift — lives on `JumpInput` and is read only in the bodies that
draw it; `JumpPanelView`'s body reads none, directly or through a
`JumpModel` member that reads it.** The panel observes `JumpModel`
whole, so input published there or read in its body re-runs the
field, the side and the footer on every event
(`JumpPanelInputTrackingTests` ▸ `windowsBodyTracksNone`,
`JumpRowRenderSeamTests` ▸ `panelReadsNoInput`). Its rows follow
[gui-swiftui.md](gui-swiftui.md)'s equatable-row rule (#2783): each
is mounted `.equatable()` on the value `JumpModel.drawnRows()`
builds, and observes nothing (`JumpRowRenderSeamTests`,
`JumpRowRenderCountTests`).

## More windows (#4539)

**The section's line is a row of `JumpList.rows` and no pick.** A row
index counts it and a ⌘ digit does not, so a reader of a place takes
`windowRow(_:)`, `appRow(_:)`, `row(ofDigit:)` or `place(ofRow:)`, and
a spoken count takes `pickCount`. A new act on the selection answers
`isOnMore` first, or it falls through to the strip's app
(`JumpMoreTests` ▸ `dead`, `numbers`). Letting go of the
last-app shortcut decides in `landRelease` alone whether it passes the
selected row over (`JumpList.passedOver`); never clear the selection
for it, or ↩ dies on a row the user can see (`JumpMoreTests` ▸
`lastAppAlone`, `heldStep`).

**A reader of `JumpSnapshot.entries` here picks `isUnderMore` or
`isExtra` by the rule in
[state-and-layout-kiwihub.md](state-and-layout-kiwihub.md)**, whose
`paths:` load for Core alone.
