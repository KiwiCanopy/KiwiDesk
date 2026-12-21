---
paths:
  - "Sources/KiwiDesk/**"
---

# Settings app & SwiftUI GUI

Canonical for this subsystem (AGENTS.md §2.7 and §5 index it).

Contents — one line per `##` section; a new section adds its line:

- North star — simplicity, intuitiveness, Apple-native, in that order
- Settled conventions — extend, don't relitigate
- No window controller changes the activation policy
- A key window without `.closable` answers Close itself (#1533)
- Unsaved edits ask at the window; a quit closes every dialog (#2049)
- The Settings raise tells Core first (#1281)
- A window that finishes something already begun comes forward
- Window management starts through one door (#2050)
- A tour page leads on through one button (#3963)
- A window that must clear the bars derives its level
- File layout
- The settings census (#678, redesign coexistence)
- Home, the shell (#678 turn 9)
- A diff row's ↺ (#792)
- Responsive width (#678 turn 17a)
- The keyboard path (#678 turn 20a)
- Colour (#678 turn 16b)
- Source-scanning guards have scan ROOTS, and a new tree joins them
- This tree draws glass through one modifier
- The Reduce Motion gate
- The Shortcuts side's row glyphs (#2529)
- A KiwiHub list wraps on a fresh press only (#2897)
- KiwiHub sizes in the rect it fits (#3570)
- A key panel grows in on its layer (#3203)
- The palette and look libraries are Core's (#2875, #2952)
- The app strip's back key follows its opener (#3135)
- A KiwiHub pick asks Core at the press (#2885)
- A KiwiHub footer hint lights from the key map (#3667)
- A sideways strip fades, follows and keeps its scroller (#2901)
- A sided chord is drawn once and spoken in words (#2601)
- A screen is named through one door (#3502)
- SwiftUI traps
- The CLI's local verbs (#1685)
- Strings

## North star — simplicity, intuitiveness, Apple-native, in that order

**"Apple-native" binds behavior, not the Settings GUI's visual
idiom** (owner ruling 2026-08-02, argued in
`docs/design-decisions.md`). Controls behave the standard way —
focus, keyboard, VoiceOver, dark mode, drag and drop are system
conventions, non-negotiable. The window's information
architecture and look are KiwiDesk's own: the #678 redesign
deliberately breaks with System Settings, which is explicitly
not the bar. Two obligations follow — don't reject a redesign
surface for breaking System Settings' idiom, and don't read
"GUI ours" as licence for non-standard controls. Simplicity and
intuitiveness stay first and still break ties. When unsure, ask
a `ui-designer` consult framed by these priorities before
inventing a layout.

**Approachable by default, powerful on demand.** A new user gets a
good tiling setup with almost no configuration; that simplicity
must never *cap* what's achievable — beneath every easy surface is
a deeper layer (Lua config, profiles, advanced layouts, per-space
overrides) there when wanted and never required to begin. Depth is
a capability the user grows into, not a cost paid upfront. The
#326 panel is the shape: a glance surface with one "Edit in
Settings…" bridge down to the full editor.

**The GUI curates, Lua is open.** The GUI is the opinionated gate
that decides what most people *should* touch (safe defaults for
the rest); Lua is the unrestricted power layer. A Lua setter
clamps or rejects only genuinely-broken / unrenderable values (an
invisible alpha, a >1 factor, a malformed color) — never to
enforce taste or a ratio the GUI keeps tidy. Risky-but-valid knob
→ hide it from the GUI, expose it Lua-only, and don't add a guard
that second-guesses the power user (KiwiShelf's `dim_factor` and
the Space Bar's `active_dim_factor`: Lua-only, clamped to a
legible range yet free to invert the dim ladder).

**A slider edge Core also clamps is DERIVED from the Core
constant; only the edge the GUI curates is the GUI's own
number** (#1359). Two numbers nothing compares drift apart
unnoticed: the thickness slider began at 30 over a Core floor of
20, and a stored 28 — legal, and what the starter seeded on a
laptop — could not be reached from the GUI once the slider was
touched. A band both edges of which the GUI curates (`0...100`,
`1...200`) may still be spelled at the row; one Core clamps
lives in a home beside its consumers (`BarSliderBands` for the
bar cards) and is read from there, held by `BarSliderBandTests`
through the declaration rather than a value equality, which a
restated `20...80` satisfies on the day it is written.

## Settled conventions — extend, don't relitigate

- **Group by topic, never by widget type.** A toggle and the
  control it gates are one decision, so the toggle sits directly
  *above* the control it gates, never in a separate "toggles"
  block. Colors, which gate nothing, may group by type for grid
  scannability — and since #678 Phase 3 they do so wholesale, in
  one place. **A colour renders in exactly one area**, which is
  Looks & Animations ▸ Colors & glass (#2389); adding a
  `HexColorField` anywhere else in `Settings/` reds
  `SettingsColorSurfaceTests`, whose allow-list is the one copy
  of who may. Structure (is it drawn, how wide, how round) stays
  with its feature; only the tint moves.
- **A row that depends on the row directly above it in the same
  card goes in that row's `DependentWell`, never under a leading
  indent** (#4152 ▸ Ruling 11). Read the label column from
  `\.settingsLabelColumn` inside it, never a width of your own, so
  the control keeps the shared axis (`DependentWellAxisTests`), and
  write that column only relative to what you inherit; never draw
  a plate inside a well or a disclosure's content, where a
  `DependentWell` draws none (`isInsideDependentWell`); name a
  second wait in a `NeedsCaption`. A new well site joins
  `DependentWellWiringTests`; which rows take one is
  `docs/ui-patterns.md`'s.
- **An edge chooser lists Left · Top · Bottom · Right** (owner,
  2026-10-29, #2766) — the Dock's spatial Left · Bottom · Right
  with Top added, never clockwise from Top: it takes `AppBarOptions.edgeOrder` or
  `StackPositionOptions.order`, never an edge enum's `allCases`,
  whose case order is stored and stays put
  (`EdgeChooserOrderTests` ▸ `noCaseOrderInTheGui`).
- **Grey, don't hide** a control with no effect in the current
  mode (#171) — keep it visible and dimmed. This covers a control
  that *would* work in another mode, so dimming says "switch that
  on and I act". **A selection is not a mode: a control owned by
  an unselected object leaves with it** — the Default shortcuts
  container is drawn on the `default` layer alone, and a hit on a
  row it draws selects that layer first (#3260,
  `DefaultShortcutsRowTests` ▸ `containerLeavesWithItsLayer`).
- **A choice chip's label takes its ink and weight from
  `choiceChip`, never from the site** (5.0.0, #3378): the chosen
  chip is solid accent under `accentInk` and a semibold label over
  a reserved width. Two ruled exceptions: an empty lens's lighter
  label (`KiwiVisionLensChip`) and a weight sample, which passes
  `emboldens: false` (`ChoiceChipTests` ▸ `sitesTakeTheSurface`,
  `weightSamplesKeepTheirWeight`).
- An affordance for a channel that **does not exist yet is removed
  outright**: dimming cannot revoke the promise its shape makes,
  and it reads broken instead of forthcoming (the site's App Store
  badge, removed rather than greyed — permanently, the store being
  out of scope; see `docs/design-decisions.md`).
- **The live preview leads** its editor — in areas WITHOUT a
  detail panel. An area in `SettingsDetailPanelOffer.offering`
  watches its draft in the panel column instead, and its cards
  carry no duplicate preview (`DetailPanelTests` holds the
  migration and the offer set; the argument is in
  `docs/design-decisions.md` ▸ two columns).
- **That panel is the section's SIBLING, so it reads NOTHING
  from an environment the section applies** — a selection the
  section owns reaches it on `nav`, and live machine state is
  read at the panel itself, once per panel render.** The two columns are mounted
  beside each other, so `.environment(…)` written inside a
  section's own body is invisible one column over: the keyboard
  board drew every layer at once for as long as it shipped
  because the panel could not see `\.keybindingLayerName`
  (#1127). Give the selection one coalesced reading on
  `SettingsNavigation` and have both columns take it — a reader
  spelling the landing itself is how the `layoutModeTab` pair
  came to answer two different defaults.
  Which answer a value takes is decided by what it IS: a
  selection is navigation state and parks on `nav`; a live
  preference read would go stale parked there, so it is taken
  fresh (#798 — the second instance, where the environment
  would have answered the EMPTY default and narrated a dormant
  chord as dead). A per-render read is not the N+1 #1105 bans:
  that rule forbids one read per ROW, and the panel is one
  surface. `KeyboardLayerWiringTests` guards the selection half
  and `KeyboardHoverWiringTests` the live-read half, both keyed
  on the use sites; a third panel taking a section-owned value
  joins whichever it is.
- **A picture whose object is NOT the draft goes in a sheet, and
  writes nothing** (#859). Choose the container by whose object the
  picture is — draft → the panel, anything the user is not editing
  → a sheet off the thing that names it, save that a page with no
  draft whose rows write at once takes the panel for its own live
  values (KiwiVision's Focused window chip, #2103 — a lens's chip
  is a draft like any other; `DetailPanelTests` holds the offer
  set) — and keep the sheet
  read-only, a sheet that grows a commit being a dialog wearing
  the wrong chrome — save Compare and Copy, whose two Keeps run
  through the closures its row hands it (#2324 ruling 14), and
  the sync sheet at Save,
  whose one Save runs through the closure the shell hands it
  (#2450), and the switch-to-Shared prompt, whose answer runs
  through the closure the Shared look card hands it (#2820; a
  further one is a ruling too). A read-only sheet also
  answers the keyboard both ways:
  Return on its one dismissal, and Escape, which a
  `Button` cannot carry beside `.defaultAction` so the content
  view takes `.onExitCommand`. `SheetPresentationSeamTests` is the
  register of which files may host one and holds the dismissal
  contract, including the structural half that matters most —
  no sheet's content takes a `SettingsModel`, so reaching the draft is a
  new stored property rather than a one-token edit. **Why**, in full, is
  `docs/design-decisions.md` ▸ the panel's object is the DRAFT;
  the popover/alert/sheet split is `docs/ui-patterns.md`'s. Do not
  re-argue either here.
- **A profile act's failure with no warning line to land on is a
  `ProfileFailure`, shown through `present()`** (#4119), never a
  hand-built `NSAlert`; a save, a load or a setup pick that also
  shows on a line takes its sentence from the same type. The New
  Screen Setup window's own `.alert` is the exception, since its OK
  can close the window. When a failure is a line and when an alert is
  `docs/ui-patterns.md`'s; how a failed claim is worded is
  [profiles-monitor-sets.md](profiles-monitor-sets.md)'s.
- **A presentation whose content is built from ONE row is handed
  that row** — `.sheet(item:)` / `.popover(item:)` over an
  `Identifiable` request, never `isPresented:` (#843). Drawn at
  the presentation rather than at the sheet on purpose: the reason
  is that `isPresented:` builds content from parent state written
  in the same tick, which has nothing to do with which chrome is
  used, and the defect was found on a popover. Sheets are simply
  where the tree has no legacy call sites, so
  `SheetPresentationSeamTests` can hold it absolutely there while
  the existing `.popover(isPresented:)` sites are grandfathered.
  (An earlier draft of this bullet said how many those are, and was
  wrong — in the commit whose subject was three other false
  counts. A count in a rule file derives or cites a guard; this one
  can do neither, so it is gone rather than corrected.)
- **A preview that claims to show engine behavior asks the
  engine.** Never re-implement a rule the engine owns beside the
  drawing of it — call it, and where the shape does not fit, wrap
  the call once (`SchematicPlacement.splice` over
  `Space.insert(_:placement:)`). A copy is right the day it is
  written and drifts the day the rule moves, and a preview that
  drifts is worse than no preview: it teaches the user something
  the app does not do. It also has to survive whatever the
  preview's own controls can reach — the five schematics' copies
  of the placement rule were constants until a window-count
  slider made them arithmetic across 2…12, and two arms of one of
  them then marked the wrong window as focused (#702).
  `LayoutSchematicPlacementTests` holds each schematic to what
  its frame promises (Scrolling's in
  `LayoutSchematicScrollingTests`) and
  `LayoutSchematicPlacementScanTests` reds on the next copy.
  **Where a frame sorts the array into ZONES, guard the
  membership and not only the sizes**: Stack's two zone reads
  could be swapped end for end with the sizes still adding up
  and the whole suite green (#707), so the partition is asserted
  against `StackLayout.partition` — the boundary rule itself —
  in `LayoutSchematicZoneTests`, which also holds #313's mirror
  to `StackLayout.mirrorsMasterZone`.
  Check *which* engine owns the rule before calling one: track
  spawn is `Space.insertIntoTrack`'s, not
  `Space.insert(_:placement:)`'s, and the two agree on position
  only because `LayoutSchematicTrackEngineTests` now requires it.
  Where a preview models part of an engine's rule, say which part
  and file the rest (#708 for the unmodelled spill).
- **A control's BOUND that claims what the engine fits is Core's
  the same way (#1382).** The Windows on screen stepper greys ▲
  where one more slot would fall under the minimum window size;
  that count is `KiwiCore.scrollingColumnCap`, which picks the
  screen, reads its size through the one bounds hook and hands
  the draft's own carve — outer gaps, the bar strip, the resolved
  gaps and orientation — to `TilingSettings.scrollingColumnCap`,
  because a GUI division of `visibleFrame.width` by the minimum
  drifts from the layout on the first gap or bar the card cannot
  see, and a raw `NSScreen` frame is the bounds source neither
  routing guard can see. Every count↔share step the row takes is
  `ScrollSize`'s too, so the GUI carries no rounding policy of
  its own. A new bound of this shape takes a Core door beside
  it, pinned like `ScrollingColumnCapTests` and
  `ScrollingColumnCapDoorTests`; the row names only the space.
- **A Maximize share's length on a screen is Core's the same way
  (#3460)**: a pop-up length, an overflow line and the Custom unit
  flip read `KiwiCore.maximizeRegion(on:)`, never a `Display`
  frame; state-and-layout-bounds.md ▸ *A Maximize length resolves* owns
  the rule (`MaximizeLengthResolutionSeamTests`).
- **A screen split's floor, legality and names are Core's the same
  way (#3517)**: the Screens editor greys, stops a divider and
  clamps a typed size at `TilingSettings.areaFloor(along:)`, acts
  through `ScreenSplit`'s `moving`, `snapped` and `setting` and the
  one `GuiConfig.splitArea` and `GuiConfig.mergeAreas` doors, which
  carry the bar values a split or merge owes, sizes and evens out
  the run the selection sits in through `ScreenSplit.run(holding:)`
  (#3541), lights the dividers a drag carries where Core's
  `ScreenAreaCut.holds` reads them onto its cut, finds and moves
  an ⌥-drag's segment through `ScreenSplit.segment(of:at:)`,
  `isJoined` and `movingSegment`, never break points of its own
  (#3611, `ScreenAreaSegmentWiringTests`), reads positions
  from `ScreenSplit.positions` and refuses
  a name through
  `ScreenArea.nameProblem` — never arithmetic or a rule of its own
  over a screen frame (`ScreenAreaEditTests`,
  `ScreenAreaRemapParityTests`).
- **A schematic draws ONE frame, and a fact about motion goes in
  the caption.** Never add a second mini-screen, an arrow between
  panes, or a sub-caption under one: a pair denotes two *states*
  and leaves the tween to the reader, so it buys no motion while
  costing double the width in a strip built for comparison — the
  argument is in `docs/design-decisions.md`, and
  `LayoutSchematicScaleTests` reds on the retired vocabulary
  coming back. Two obligations follow from putting the fact in
  words instead:
  - **The caption switches with the control that changes it.**
    One string spanning a picker's options states the odd
    option's fact under all of them, so every option that does
    not have that fact carries a sentence about one that does,
    and VoiceOver asserts it over a frame that was never drawn
    (`LayoutSchematicCaptionTests`). Where the odd option's
    frame is another option's to the pixel, the words are the
    only thing that can tell them apart at all.
  - **A caption may not point at a mark the frame does not
    draw.** A finite canvas crops a row long before the row
    ends, so a clause naming the insertion `+` is conditional on
    the `+` being on the frame (`drawsInsertionMark`, held to
    the drawing by `LayoutSchematicCaptionTests`) — and that
    condition owes the SCALE as well as the row, since a
    thumbnail whose monitor fills its canvas has no margin for
    the neighbouring slot to reach into. A clause about what
    the screen EDGE cuts takes a stricter shape (#1382), since
    it is geometric where the `+` is index arithmetic: derived
    from the drawn geometry (`cutsWindow`) at the length the
    strip LAID OUT AT — the tile speaks the same label, and a
    length no scale draws over-claimed a cut there — with the
    words held to the predicate at every length and the
    predicate to the drawing by
    `LayoutSchematicCenterCaptionTests`.
- **A thumbnail that is READ may play its layout once; one that
  is COMPARED stays at rest** (#1750). Only a host in
  `LayoutStoryWiringTests`' `hosts` map mounts
  `LayoutStoryThumbnail`, and a new host joins that map with its
  reason — the Layouts chooser, its detail panel and the Home
  cards stay off it, since they restage as feedback on a
  changing draft. A story's phase and pace reach a schematic
  from the player alone: no other `LayoutSchematicView(` call
  is handed `motion:` (`LayoutStoryWiringTests` ▸
  `motionComesFromThePlayer`), nothing else writes
  `\.schematicRestage` or the story flag `\.schematicTellsStory`
  (`LayoutStoryWiringTests` ▸ `restageComesFromThePlayer`), and
  nothing else draws `LayoutStoryCanvas`, which clips at its
  screen edge (`LayoutStoryWiringTests` ▸
  `canvasComesFromThePlayer`). A story is started only by its
  appearance or a host's replay — the player must never
  schedule its own next run, which is review's, since no scan
  sees a loop — and under Reduce Motion it stays on the rest
  frame, its guard ahead of the jump to the start
  (`LayoutStoryWiringTests` ▸ `reduceMotionStaysAtRest`). Its
  resting count comes from the one
  `LayoutStory.restingWindows(for:settings:)`, which the player
  reads itself so two hosts cannot tell different stories
  (`LayoutStoryTests` ▸ `restingCounts`, `playerTakesTheCount`),
  and which never rests on a pile
  (`LayoutStoryArrangementTests` ▸ `restsWithinWhatFits`). A
  tiling story's frames are `LayoutEngine`'s over windows
  arriving through the Space's own insert
  (`LayoutStoryArrangement`), identities stable across an
  arrival (`LayoutStoryArrangementTests` ▸ `identitiesAreStable`).
  `docs/design-decisions.md` ▸ *A thumbnail that is read rather
  than compared* carries why.
- **A gesture picture is not a schematic.** A Mouse & Trackpad
  entry on the Shortcuts page teaches a gesture rather than a rest
  state, so its picture may move while hovered, and never by
  itself: no play on appear, on a click or on a landing (owner,
  #3281). Otherwise it
  rests on its key frame, and always under Reduce Motion, never a
  bundled clip, with the gate named per call
  (`ReduceMotionGateTests`). `GestureAutoplayWiringTests` holds
  hover as the only trigger. An entry's sentence, picture,
  surface and pace live once, on `GestureItem`
  (`GesturesPartTests` ▸ `entriesAreTheItems`). Whether it
  actually moves is a device check, since no headless suite sees
  an animation run (#1726; `docs/design-decisions.md` ▸ Shortcuts
  carries why).
- **A thumbnail drops a fact it has no room to render — by not
  drawing it, never by shrinking the frame around it**, and by
  skipping the drawing rather than leaving it to the frame's
  clip, which does not crop where a reader assumes
  (`SchematicCanvas.screen` states the mechanism). Scrolling's
  off-screen ghosts are the worked case, drawn at `.panel` and
  left undrawn at `.tile`; the argument for the trade lives on
  `SchematicScale`, whose doc comment says what a thumbnail is
  *for*, and `LayoutSchematicScaleTests` holds both halves.
- **Defer per-control "why" to contextual help** (the planned `?`
  affordance, #94) rather than bloating labels or captions with
  glosses that would later duplicate it. A caption's job is to
  label what's shown, not to teach — with two carve-outs, named
  here so the rules are not read as contradicting:
  `LiveSettingNote` (#3218, below), and **a
  schematic's caption also carries whatever its one frame cannot
  denote.** That is the one-frame bullet above, and it is not
  licence to gloss: it applies where the picture is the
  explanation and the
  missing piece is motion, not to a row whose control could take
  a `?` instead.

Shared control conventions (help affordance, control choice, row
tiers) are elaborated in `docs/ui-patterns.md`; the durable
product/UX rulings behind them in `docs/design-decisions.md`.

## No window controller changes the activation policy

A content window comes forward with `NSApp.forceFront`, which
shows and activates it from `.accessory`. Never
`setActivationPolicy` from a controller, and never a helper that
wraps one.

`ActivationPolicySeamTests` holds the line and **its `allowed` map
is the one copy of who may** — today launch and the
single-instance alert, each for a reason stated there. The
argument, and why the rule is phrased as an obligation on
controllers rather than as a claim about the process, is
"Permanent accessory mode" in `docs/design-decisions.md`.

## A key window without `.closable` answers Close itself (#1533)

The hidden main menu carries the standard File ▸ Close on ⌘W
with no target, so the key window answers it. A NON-ACTIVATING
key panel — the key panel (#1875, #2246) — hands its key
equivalents to that menu itself, since KiwiDesk's menu is not the
one in the menu bar while the panel is up
(`PanelHandBackTests` ▸ `chordsReachTheMainMenu`). **A
non-activating key panel hands its chords only through
`MainMenu.performPanelChord`, and a row joins the File or Edit
menu only once it is ruled safe to fire while another app is in
front** — the user believes that app has the keyboard, so a ⌘Q
aimed at it must never quit KiwiDesk (owner ruling 2026-10-13,
`PanelChordTests` ▸ `onlyRuledActions`, `PanelChordTests` ▸
`noWholeMenuForward`). **While key, such a panel claims its own
⌘ chords before any menu, hands only the File and Edit chords on,
and swallows any other chord a KiwiDesk menu holds**
(`JumpPanelEventTests` ▸ `appMenuChordsAreSwallowed`,
`JumpPanelEventTests` ▸ `panelChordsLeaveEditAlone`). On KiwiHub's
Windows and Desktops sides, claim ⌘Q, ⌘H and ⌘W through
`JumpKey.act`, by the typed letter and never the key code (#3951,
`JumpActKeyTests` ▸ `typedLetter`). AppKit's own
validation greys that item for a window whose style mask lacks
`.closable` (measured: a borderless `NSPanel` fails
`validateUserInterfaceItem` for `performClose(_:)`), so a
key-capable window built without it must validate and perform
the item itself, routing to the close its keyboard already has,
or ⌘W beeps at it while closing everything else. `JumpPanel`
is the instance, and `MainMenuTests` holds the item and the
panel's verdict. Adding `.closable` instead is the wrong door: it
routes through AppKit's `close()` and past the panel's own close,
which runs the exit fade.

A keyboard panel is keyed through `PanelHandBack.present` and
never activates KiwiDesk: an activation raises the Settings
window and re-reports it focused (#1875, `PanelHandBackTests` ▸
`panelsPresentThroughTheDoor`, `panelsAreNonActivating`).

## Unsaved edits ask at the window; a quit closes every dialog (#2049)

**A quit, restart or logout closes every sheet as Cancel, through
the one `QuitSheets.clearOwnWindows()`** — `KiwiApplication`'s
`terminate(_:)` and the power-off observer call it, and a new
quit path calls that door rather than `NSApp.terminate` around
it; while the unsaved-edits question is up the door brings it
forward and closes nothing. **Unsaved Settings edits are asked
about only through `SettingsModel.leavingDraft`**, from the
window's `windowShouldClose` and from `applicationShouldTerminate`
while Settings is open — which CANCELS the quit and lets the
answer quit again, never `.terminateLater`, whose modal-panel run
loop mode deafens the AX observers (accessibility.md) — and never
by a dialog of its own; **a logout, restart or shut down is
never asked about** — macOS asks a menu-bar app only past its
point of no return — so the power-off notice and
`QuitReason.isPowerOff` drop the draft first (#2135,
`PowerOffQuitTests`). **Any sheet a leave waits on settles the
leave on its own dismissal**, not only from its buttons: a quit
ending the sheet or a rebuild tearing its host down would
otherwise orphan the leave, which then holds every later quit. Its
Save is the model's one primary Save (`performPrimarySave`,
`primarySaveEnabled`, `primarySaveLabel`), never a copy beside it.
`windowWillClose` owns "no draft outlives the window" and a fresh
open's reload is the backstop; a SIGTERM drops the draft and
quits unasked. `QuitSheetsTests` and `DraftLeaveTests` hold the
verdicts and `QuitSheetsWiringTests` the paths; the argument is
*Unsaved edits ask at the window; a quit closes every dialog* in
`docs/design-decisions.md`.

## The Settings raise tells Core first (#1281)

**The marked own window's raise goes through
`KiwiCore.focusOwnWindow(number:)` before `NSApp.forceFront`.**
A bare order-front of a window the row just panned out reports a
clickless focus, and inside `PlacementLedger.echoWindow` of that
pan it is the exact shape #1161's placement distrust bounces —
the menu click "did nothing" while the focus verbs, which set
state focus first, worked. The Space gate and the window-number
bridge are Core's, kept beside the arm they mirror
(`KiwiCore+PlacementBounce.swift`, `EventLoop.ownWindowID`), so
this tree never spells the focus VERB or a copy of either;
`SettingsOpenFocusSeamTests` pins the branch ORDER and carries
the `allowed` map of who may call the door, which is the one
copy, and `PlacementIntentTests` holds what the door does. The
call is made for a CLOSED window too: re-shown, an `NSWindow`
keeps its number, so the door is handed a number Core no longer
tracks and answers it rather than refusing — the return takes
the focus in the fold (#1414; #1380's debt retired with that
rule), and state-and-layout-away.md owns where; this tree only makes
the call, and never skips it because the window looks untracked,
which it cannot tell anyway. The
argument is *An own act is never a bounce* under "A placement
bounce is the app's answer, not the user's (#1161)" in
`docs/design-decisions.md`.

**A raise Core starts takes the other order of the same two
halves (#1869).** Hover focus issues the focus command itself and
then hands the GUI only the window number, through
`PointerRest.frontOwnWindow`, which `AppDelegate` wires to
`forceFront` with no door call — the command already made the
report intended, and only once it moved the focus does Core ask
for the front (`HoverFocusOwnWindowTests`,
`HoverFocusWiringTests` ▸ `frontOwnWindowIsWired`). The hook is
hover's: a second Core-started raise of the marked window first
moves it beside `EventLoop.ownWindow(number:)`, rather than reaching
into the pointer rest.

## A window that finishes something already begun comes forward

**It activates at the moment it appears, a window a framework
opened included — and it refuses any affordance that parks it out
of that activation's reach.** `.accessory` earns no Dock tile, so
`requestUserAttention` and every other Dock-borne nudge is inert
here, and activating a process deminiaturizes nothing. The
corollary under "Permanent accessory mode" in
`docs/design-decisions.md` argues why, and scopes it — an
unsolicited OFFER is governed by the opposite rule and must not
take the screen.

Take the seam that NAMES the moment the window appears; a
callback that merely fires near it is a race, not a fix. #1011 is
the worked case (Sparkle 2.11.0, the version `Package.resolved`
pins — a bump re-checks it): `UpdatePromptDriver` overrides
`showReadyToInstallAndRelaunch`, and `UpdatePromptPolicy` refuses
the status window's minimize button.

**A guard on such an override pins the WIRING beside the body**
— `UpdatePromptWiringTests` holds that the framework is shown
through that driver and not a stock one, because an override
left in place and no longer reached is how the defect returns
with every count still at one. It is a suite of its own for
that reason: `UpdatePromptFocusTests` reads what the override
DECLARES and structurally cannot see what it is wired to.

The opposite rule has its own guards (#1013): a SCHEDULED update
is never Sparkle's to show, whatever focus it proposes —
`UpdatePromptPolicy` declares gentle reminders and answers
`false` (`UpdateReminderPolicyTests`, which also resolves every
reminder selector through the ObjC runtime, since a near-miss on
an optional requirement compiles and silently stops conforming;
a Sparkle bump re-reads it beside #1011). The pending fact has
ONE home, the policy's `updatePending`: a consumer READS it at
render and never stores a copy, which a nudge could keep in sync
right up to the day it does not (`UpdateReminderTests` ▸ the
read-not-stored scan). The mark is a coloured NON-template
composite — the owner ruled orange — whose handler resolves the
bar's label colour at draw time; it is composited in `render()`
alone, AFTER the states that outrank an offer — a permission
warning, the starting phase, a config error, never the
not-started idle, whose dimmed icon carries it (#2050,
`StartTilingGateTests`) — and on both
channels whether or not an image exists, since a mode icon that
is no SF Symbol takes the title fallback; the updates row EXISTS
only while an update was found — the pending reminder or the
channel's own answer (#1536) — and reads "Update Available…",
because the row's action is `checkForUpdates`, and asking for a
check is the Settings footer's (`UpdateReminderTests`,
`UpdatesRowTests`).

**Every update answer a user can meet is KiwiDesk's own window's
— a user's check, the offer, "up to date" (#1542, #1849), a
user's check that failed (#3903) — and the reminder DECISION
stays the policy's.** `UpdatePromptDriver` routes every phase
after the offer — download, preparing, installing, a failure —
to that window while one is open, and defers to the standard
driver otherwise; of the no-update reasons only "on the newest
version" and "newer than the feed's newest" are the window's. A
failure while the user's checking window is up is the window's,
naming the connection only for a fetch failure
(`UpdateCycleObserver.isFetchFailure`), its Try Again starting
the check through the same one-shot cycle-end flag as a dropped
parked offer — **a setter of that flag guarantees Sparkle's
cycle ends after it**, or a later scheduled cycle's end starts a
check nobody asked for (`UpdateCheckFailedTests` ▸
`tryAgainChecksAtCycleEnd`); the other no-update
reasons, a failure with no update window open and an
information-only offer stay Sparkle's
(`UpdateWindowRoutingTests`, `UpdateUpToDateTests`,
`UpdateCheckFailedTests`). The window
is ONE slot, `UpdatePromptDriver.current`, changed only through
`replace(with:presenting:)`, which puts the new state up and
keyed BEFORE the old one closes — a closing key window hands
focus back and Core reverts the new one's report as a z-order
echo — and ends the old state's work with it (`UpdateCheckingTests`
▸ `answerIsUpFirst`, `offerIsUpFirst`,
`cancelDuringFetchEndsTheAnswer`). A check asked for while an
update window is open brings that window forward instead of
narrating a new check, and Try Again's check takes a door past
that bring-forward (`UpdateUpToDateTests` ▸
`openSessionNarratesNoCheck`, `UpdatePromptWiringTests` ▸
`liveUpdaterFeedsTheWindow`) — save a parked scheduled offer not
yet downloaded, which the check answers Later through
`UpdatePromptDriver.dropParkedOffer` and starts afresh at the
cycle's end through the driver's own one-shot flag, never through
Try Again's `retry`, whose re-find installs without asking (#3139,
`UpdateParkedOfferTests` ▸ `freshCheckOffers`). Bypassing `super` there also
bypasses the policy's delegate answers, so the own path asks the
policy through its own doors (`offerArrived`,
`offerGotAttention`) and never writes `updatePending` itself.
Three orderings are Sparkle 2.11.0's and a bump re-checks them
beside #1011's: the ready-to-install prompt is answered
`.install` because the window already had its Install; a parked
offer dismissed before its download leaves Sparkle no resumable
update, so the check after it fetches the feed (#3139), while a
downloaded or installing one is resumed without a fetch and is
not dropped; and Try
Again's check starts at
the update cycle's end (`updater(_:didFinishUpdateCycleFor:)`,
after `sessionInProgress` clears), since a check started inside
the ending session only re-shows the offer
(`UpdateSessionTests`, `UpdateCycleObserverSelectorTests`,
`UpdatePromptWiringTests` ▸ the window's hand-offs).

**"What's new" is the second pending fact under the same rule
(#1542).** It has ONE home, `WhatsNewCoordinator.waiting`, reached
through the updater's `whatsNew` and read at render; the mark is
composited once, its words picked by rank — a waiting update
outranks the notes of one already installed — and its row exists
only while it waits (`UpdateReminderReadNotStoredTests`,
`WhatsNewSurfaceTests`). The window opens only on a launch the
USER started and the permission tour does not own — with ONE
exception, the relaunch after the update window's own Install,
which Sparkle starts rather than the user: it opens whatever the
origin, still never over the tour, before boot so it can narrate
it, and only once the installer took over, since a press whose
download fails relaunches nothing (#1667,
`WhatsNewRelaunchTests`, `UpdatePromptWiringTests` ▸ the launch
origin). The origin is read from the open-application Apple event at the top of
`applicationDidFinishLaunching`, where it is current (nil in
`applicationWillFinishLaunching`, measured 2026-09-24), and a
launch with no event to read is unknown and takes the mark, never
the window. The service agent starts the binary directly, whose
open event carries no login mark, so a launch the agent spawns is
told by `ServiceManager.launchMarker` in its environment, read
first; a new direct-launch path owes a marker of its own
(`UpdatePromptWiringTests` ▸ the launch origin,
`WhatsNewSurfaceTests`).

**A stopped sync is the third pending fact under the same rule
(#3088).** Read Core's `SyncFollower.status` through the status
item's provider at render, never a copy; its nudge is a render.
Rank its words between an update offer and What's new, keep it
on the healthy and idle icons only, and build its Sync Paused…
row only while the fact holds, beside Update Available… when both
hold (`UpdateReminderReadNotStoredTests`, `SyncStoppedMarkTests`).

**Home's "What's new" opens the same window on a click and answers
nothing (#2308).** It goes through `WhatsNewCoordinator.browse()`
alone, from Home's footer alone (`HomeSupportStripTests` ▸
`notesHaveOneDoor`): an update offer on screen comes forward
instead and owed notes open as owed, through `show()`, which then
replaces Home's window — the coordinator holds ONE What's new
window, so one trail and one owner. Home's window never writes
`waiting` and never calls `markAnswered`; its read re-checks the
screen before it opens (`WhatsNewBrowseTests`).

**A spotlight row's "Show me" hides What's new WITHOUT answering
it, and every way out of the trail ends it (#2038).** Settings
lands on the row's control through `SettingsModel.land(on:)` —
the one writer of `pendingReveal` in the window controller and
the model, so a bar menu's row, the tour and an adoption land
the same way; the tour's landing while Simple shows is the one
other door, written by `landFromTour` alone and spent by
`SimpleScreen` alone (#3290, `SimpleMacChecklistTests`) — and
carries a
banner back; the trail has ONE owner, `WhatsNewCoordinator`,
which ends it whenever What's new is fronted or answered, so the
banner never outlives the window its Back returns to, and a
Settings close re-presents a hidden What's new unless a waiting
update OFFER holds the screen — the user's own check and its
answer do not (#1542's rank; `WhatsNewHandoffTests`,
`WhatsNewTrailWiringTests`). Its Next and × move no
destination, so `stateTrailFocus` records the input source
itself before the shell states focus (#991, #996).

## Window management starts through one door (#2050)

**Every path that starts window management calls
`AppDelegate.startManaging()`, which refuses unless `coreHold`
reads `.running` — the permission granted AND Start Tiling
pressed, as `TilingConsent` records it.** A grant alone is not a
request to tile; a new start path (a resume row, a restart)
spelling `core.start()` itself would tile a first run without
asking. A surface's hold state — why management is not
running — is written only from `syncCoreHold()`, which derives
the one `CoreHold` reading. `StartTilingWiringTests` holds the door's
guard, `core.start()` spelled nowhere else and the one sync
writing every surface; the argument is
`docs/design-decisions.md` ▸ Granting Accessibility is not a
request to tile.

**Granted means full access** (#3930). macOS 27.3 can allow some
apps only: treat `.someApps` as no permission
(`AccessibilityAccessWiringTests` ▸ `transitions`), and switch
words about the grant on `GrantRoute.of(_:offersPerApp:)`
(`GrantRouteTests`); `offersPerApp` alone decides only between
opening the pane and showing the steps. Reading the grant is
[core-boundaries.md](core-boundaries.md)'s; the argument is
`docs/design-decisions.md` ▸ Access to some apps counts as no
access.

## A tour page leads on through one button (#3963)

**A first-launch tour page turns through `OnboardingContinueButton`
alone**, whose one press record refuses the rest of a double click
and a held Return (`ContinuedPressTests` ▸ `oneButton`).

## A window that must clear the bars derives its level

The bars render at `BarPanel.level`. **A window that must not be
covered by one takes `BarPanel.aboveLevel` rather than writing
`.floating` — or `.floating` plus a step — again at the raising
site.** The two spellings are one fact ("the bars are here, and
this is above them"), and written apart they drift the day the
bars move. The first-launch tour is what asked for the constant
(#828), and it takes it only once the grant lands: raised
earlier it would sit over the System Settings window the grant
step sends the user to.

Not every overlay wants that step, and the ones that do not are
deliberate: some of the app's own panels are the bars' PEERS and
settle with them in raise order. Which they are, and why each
stays a peer, is `BarPanel.level`'s own doc comment — the
authority for this rule, and the one place that list lives.

## File layout

Section bodies in `Settings/Sections/`, their widgets in
`Settings/Components/<area>/` — one directory per area, and
where that area is a destination the directory carries the
destination's name, so **renaming a destination renames its
directory in the same change set** (Appearance became
GapsAndBorders with its page in #678 Phase 3; Monitors became
Screens in #865). The rename reaches its Swift identifiers too,
and stops at the stored and spelled identities: its localization
keys and census raw ids keep the old spelling (census ids are
spelled from the keys), and a retired title noun a user still
types goes to `SettingsSearchSynonyms.destinationTerms(for:)`.
Shell/model files and root-composed widgets live at `Settings/`
root. `Common/`
admits only primitives shared across multiple component areas;
root-owned widgets stay at `Settings/` root. `Settings/Census/`
holds the `SettingKey` settings census (#678) — data enums only,
never views.

## The settings census (#678, redesign coexistence)

`Settings/Census/` records every setting's redesign placement,
tier, gate and text keys, and the redesigned GUI renders from
it. **Bars, Looks & Animations, Shortcuts,
Layout Defaults, App Rules, General, Gaps & Borders, Spaces &
Layouts, Profiles, Screens, Behaviour, the Mac Checklist, AI and
KiwiVision render from it now** (#678 Phases 2-3; #1365; #1685;
#2103 — every KiwiVision card walks its list, save the lens
strip, one bespoke key drawing a page per live lens as Profiles
does, a landing into KiwiVision naming no lens and a lens page's
cards anchoring nothing (`KiwiVisionLensWiringTests`),
`KiwiVisionCensusRenderTests` ▸ `levelsCardWiring`,
`clearCardWiring`): each
carries its own order list and a census-render suite pinning that
order to the census (`MacChecklistRowOrder` /
`MacChecklistCensusRenderTests` is the worked pair; its
`bespokeContainers` is empty, and `MacChecklistCensusRenderTests`
▸ `containersWalkTheirLists` holds that every container walks its
list), so a row in a
`ForEach`-rendered container moves by editing the census — with
the bespoke edge below. This bold list is itself a hand-kept
claim with no guard,
so an added area joins it here in the same change that ships its
`*RowOrder` (General was silently dropped from it once).

That promise has a stated edge in Shortcuts, and reading it as
unqualified will waste your afternoon: some containers there
are BESPOKE views, not `ForEach`es over an order list. Their
order lists exist so the census still records those rows for
the placement table and for search, and the guard holds their
MEMBERSHIP, but editing one moves nothing on screen. Which ones
is data — `ShortcutsRowOrder.bespokeContainers`, the one copy,
asserted by `ShortcutsBespokeContainerTests`, whose table of
order lists is a census held against the declarations in every
`ShortcutsRowOrder` body (#1121), so an order list added without
a row reds — and another going bespoke has to edit that set;
check it before assuming an edit will show up. AI's setup card
is bespoke the same way (`AIRowOrder.bespokeContainers`, its
mount needled by `AICensusRenderTests`); its ready-made prompts
walk their list. Layout Defaults' Maximize card walks two lists: its
table walks `LayoutDefaultsRowOrder.maximizeColumns`, and a row
outside the table joins `LayoutDefaultsRowOrder.maximize` after
those columns, which the card walks below the table
(`LayoutDefaultsCensusRenderTests` ▸ `maximizeRows`,
`MaximizeFollowFocusRowTests` ▸ `cardWalksTheList`, #3280).

General, Gaps & Borders, Spaces & Layouts, Profiles, Screens
and Behaviour push that edge wider: EVERY container in them is
bespoke
(`GeneralRowOrder.bespokeContainers` /
`GapsBordersRowOrder.bespokeContainers` /
`SpacesRowOrder.bespokeContainers` /
`ProfilesRowOrder.bespokeContainers` /
`ScreensRowOrder.bespokeContainers` /
`BehaviorRowOrder.bespokeContainers`, each the whole set,
asserted by `bespokeMeansNoForEach` in each area's render suite),
so their order lists are membership-and-search only and editing
one moves nothing on screen. In Profiles the reason is
structural rather than incidental: every container there expands
one key into a row per live instance, which is what an order-list
`ForEach` cannot express at all — the paragraph below owns that
seam. Screens is the far end of the same argument and worth
knowing before you look for a list to reorder: its placement
container is a PICTURE, positioned by the real screen
arrangement (`ScreenArrangement`), so its rows have no reading
order to state — a card's place in the picture is where that
screen is on the desk.

**The census's unit is a SETTING, and one setting may draw many
rows.** A keybinding family is the worked case: `focusDir` is
one census case that puts four rows on screen and `goToSpace`
one that puts a row per live space, so the Shortcuts area needs
a second seam the plain areas do not — an order list saying
*where a family sits* and `ShortcutsFamilyRows` saying *what it
draws*. Profiles has the same pair (`ProfilesFamilyRows`), and
there the expansion is per live INSTANCE in every container it
draws — a row per saved profile, per Desktop, held by
`instanceCounts` in `ProfilesCensusRenderTests` because set
equality over `SettingKey` cannot see a collapse to one row.
A view-local selector that narrows such a family to one part at
a time — the Desktop bindings' Screen count menu (#3644) — leaves
the census listing every instance, and its choices cover every
part the expansion draws (`DesktopBindingCountPickerTests` ▸
`choicesReachEveryGroup`).
Screens has the pair too (`ScreensFamilyRows`), and adds the
case where several families must be read TOGETHER: its three
placement families partition the declared spaces — carded (a
chip), following main (a chip in the Follows main screen strip,
or on the one card where there is no strip), or waiting on an
absent screen (a row of its own) — so each one's own count can
be right while a space falls through all three. Only a guard
over the UNION sees that, so a family joining or leaving that
partition joins `ScreensCensusRenderTests`'
`everySpaceLandsExactlyOnce` in the same change. An
area whose keys expand this way owes both halves and
a guard over each; **which keys may legitimately expand to
nothing is data, never a skipped branch**, because a renderer
reading `rows(for:) ?? []` cannot tell a hand-drawn container
from a family that lost its rows, and a guard that skips `nil`
goes green on exactly the disappearance it exists to catch
(proven against `ShortcutsCensusRenderTests` before it shipped).

**A census `gate:` is resolved through its area's gate
resolver — whatever the gate decides.** Not "presence gates are
census-owned and greying gates are wiring-owned": `BarsGates`
already resolves census gates and everything it decides is
greying, and `SettingRuntimeGate`'s cases split across greying,
surfacing and hiding, so that line would cut the enum in half.
The rule that needs no guessing:

- a declared gate is answered by the resolver
  (`BarsGates`, `ShortcutsGates`), never
  re-implemented inline beside it — a renderer whose predicate
  drifts from the declaration greys the wrong row, or hides one
  entirely, and the tier case is invisible by construction
  (`ShortcutsGateTests`, written after three such
  violations passed the whole suite);
- a predicate the resolver **cannot** answer from the declared
  owner — resolved shown-bar values, auto sentinels, live editor
  state — is a wiring predicate and was never a census gate;
- **which declared gates the resolver cannot answer is data**
  (`ShortcutsGates.resolved` / `.resolvedElsewhere`), so
  the gap stays deliberate and a new gate landing in neither
  set reds;
- **a CONTAINER `.runtime` gate whose condition is an OS
  accessibility flag is read from `@Environment` at the card**
  — the Motion card under Reduce Motion, the Liquid Glass card
  under Reduce transparency (#1418) — never through a resolver
  or a shared accessor, for the reason "The Reduce Motion gate"
  below gives: an indirection the seam scan cannot follow hides
  readers. What pins it instead of a `resolved` register is the
  pair of needles such a card owes in the same change —
  `GreyOutParityTests` for the dim and `GreyOutAnchorTests` for
  the reason on the header `?` — and `ColorsCensusRenderTests`
  ▸ `accessibilityGreysAreContainerGates` derives which
  containers carry one, so a third joins both needles and that
  derivation.

The census gate resolvers share ONE shape (convergence
2026-08-03): a struct keyed on a row's own `SettingKey` — and,
where the area block-greys, `containerReason(for:
SettingsContainer)` — returning a REASON case rather than a Bool,
with a `GateHelp.sentence(for:)` companion where the reason is a
grey the user reads, and the answered / answered-elsewhere split
held as `resolved` / `resolvedElsewhere: Set<SettingKey>`. The
shape carries every flavour a census gate can be: a container
block gate (`BarsGates`, `GapsBordersGates`), a saved-config
`.runtime` GREYING gate (`SpacesGates`' `.spaceHasNoOverrides`),
and a `.runtime` SURFACING gate (`ShortcutsGates.onlyDefaultLayer`,
whose non-nil reason WITHHOLDS a row behind its offer rather than
greying it — so that one resolver carries no `GateHelp`, there
being no inline sentence to render). **A census-rendered area
resolves its declared census gates through a resolver of this
shape; a Bool-returning or otherwise divergent census-gate
resolver is the regression this convergence removed.** Each
area's gate-wiring suite pins that its VIEWS consult the resolver
rather than re-deriving the predicate inline — the dead-resolver
trap General shipped, where the resolver was built only in tests
(`BarsGateWiringTests`, `GapsAndBordersGateWiringTests`,
`ShortcutsOfferDisclosureTests` ▸ `cardsOpenOnArrival`), gate-granular
so a file resolving two gates reds if EITHER goes hand-rolled.
A gate joins `ShortcutsGates.resolvedElsewhere` only when it is
a live-editor-state predicate no resolver input can answer, never
because of a shape split, which no longer exists — a fact the
resolver can be HANDED, as the layout plate's switch is handed
`guiManaged` (#2144), is resolved there.

**A master whose followers disagree acknowledges; it never takes
a census gate** (#1383). Dimmed means "takes no input" on every
channel, and `SettingsSlider` refuses the drag, the nudge and
focus on the bit that dims it, so a greyed-but-writable master
would be a live control drawn dead. The master stays live over
a "mixed" readout, answers the resolver's `followersDiffer` —
`GapsBordersGates.acknowledged` is the one register of who does
— and hands that answer to its label's `?`, the first edit
converging every follower (`MasterDivergenceRegisterTests` ▸
`acknowledgedRegisterIsExact`, `GapsAndBordersGateWiringTests`
▸ `gapMastersAcknowledgeAtTheLabel`).

The Liquid Glass master is a ruled exception to that
register: it answers its `?` from `LiquidGlassAgreement`
(`Sources/KiwiDesk/Settings/SettingsModel+Glass.swift`), the ONE
comparison both its binding and its row read, and never joins
`GapsBordersGates.acknowledged` (`LiquidGlassMasterTests` ▸
`divergenceSeen`, `LiquidGlassMasterTests` ▸
`rowConsultsTheAgreement`). A new master answers through one of
the homes this section rules, or a home of its own is ruled here
before it ships — otherwise the homes ruled here stop being the
whole census of who acknowledges.

The "Shortcuts use" switch (#2460) is a ruled home of its own: its
followers are the rows on the other base, which no stored setting
names, so it acknowledges them with the list under it — each row
and its reason, read through the one
`SettingsModel.rowsLeftOnStandard` — rather than the label's `?`,
and joins neither register (`ShortcutBaseSwitchModelTests` ▸
`leftRowsAreReasoned`, `ShortcutBaseReachTests`).

A Space's own gap masters (#1775) are not a home of their own: they
are the gap masters again, drawn by the one `GapsMasterRow` and
reading `GapsBordersGates.outerDiffers` / `innerDiffers` over the
Space's own value instead of the global one. A further editor of
a `Gaps` value takes the same row and the same two comparisons,
never a copy of either (`OverrideGapsRowTests` ▸
`gapsRowSharesTheMasters`).

The minimum window size master (#2237) is a ruled home beside
`GapsBordersGates.acknowledged` and `LiquidGlassAgreement`, and
joins neither: its followers are the per-layout values in
`MinWindowSizes`, so it answers its `?` and each axis's "Mixed"
readout from their own per-axis agreement, read through
`SettingsModel.minSizeShared(_:)` and `minSizesDiffer` alone —
the drawer's hold-open reads the same verdict, and the rows'
view compares no stored value itself (`MinWindowSizeMasterTests` ▸
`masterReadsOneVerdict`). The narration fold
(`SettingKey.summarizes`, #2450) is a ruled second reader of the
gap and minimum-size masters' agreement, held to each master's
own readout by `SettingsSummaryGroupTests` ▸
`foldAgreesWithTheReadout`.

A role group's colour in Colors & glass (#1857) is another
home, ruled: its followers are the group's ticks — scratch state
no stored-setting register can read — so it answers its title's
`?` and its "mixed" readout from `RolePaint.mixed` alone, both
needled by `RolePaintTests` ▸ `mixedIsWired`, and joins neither
register. A further master whose followers are scratch takes the
same shape, its own pure value with both channels needled.

**Consulting a resolver is not drawing what it answered, and a
SURFACING gate leaves nothing behind to prove the difference.**
A greying gate ends in a dimmed control a test can find; a
surfacing one ends in an `if` inside a `body`, and every guard
above it — the resolver's own suite, the census parity, the
family expansion — passes whether or not that `if` was ever
written. Monitors shipped a cut where five such branches could
each be deleted with the whole suite green (guard-prover,
2026-08-04): the orphaned-pins card, both of the picture's
notes, the chip overflow and the tray. So a view drawing off a
resolved answer owes a needle naming the BRANCH, not only the
consult — `ScreensGateWiringTests`' `surfacingBranchesAreDrawn`
is the worked example, and a new surfacing branch joins it in
the same change. Two authoring rules the same run paid for:
key a needle on the site that USES the value (a bare
`overflowChip(` matched the helper's own declaration; a bare
`rows.chips(on:)` matched a tooltip while the chips went
hand-rolled), and strip comments before matching, or a comment
quoting a deleted key stands in for the call site.

Where the value is already arithmetic, the paragraph below on
live previews owns which half a scan is for; a branch that was
never written at all is what it cannot see.

`ColorsAndGlassGates` is deliberately NOT one of these resolvers
and is not the regression the rule names: it answers no census
`gate:` of its own. It DELEGATES the two bar block gates to
`BarsGates` (`var bars`), and otherwise picks the SENTENCE for
greys whose owning switch lives on ANOTHER page — a `Bool` +
`String?`, `@MainActor` wiring-and-copy job, not census-gate
resolution. The line is whether the thing answers a declared
census `gate:`; if it does, it takes the shape.
`LayoutDefaultsGateTests`' `everyGatedRowIsResolved` holds both
halves: it reds when a ROW gate this resolver does not answer
appears, and it pins that no container in the area declares a
gate at all — because the resolver has no `containerReason` arm,
so a container gate here would grey nothing, silently, and the
row-gate net cannot see one. A resolver returns the *reason*
rather than a Bool where the area greys with an explanation
(`LayoutDefaultsGates.InertReason`, rendered by
`LayoutDefaultsGateHelp`) — why-you-cannot is always inline, so
the grey and its sentence must not be two decisions that can
disagree, and a reason CASE keeps the whole resolver assertable
off the main actor.

**Config presence expands the surface.** Anything the user has
MADE — a layer, an imported binding, an override — is drawn on
arrival; a disclosure withholds only the OFFER to create, and
opens on arrival once the first one exists. A drawer of
*settings* opens only when asked, and its shut summary states
their current values, a value not in effect saying so; a broken
state the drawer holds the fix for opens it on arrival (#3261:
Modifier keys opens only while Hyper's remap is refused with a
Take Over, `ShortcutsOfferDisclosureTests` ▸
`modifierKeysOpenInTrouble`;
`docs/design-decisions.md` ▸ *A drawer of settings opens when
asked*). On Shortcuts ▸ Personal, draw each offer open with
its empty state and add control, and collapse only Lua
bindings, shut until a binding exists
(`ShortcutsOfferDisclosureTests` ▸ `personalOffersDrawOpen`;
`docs/design-decisions.md` ▸ *One page, three parts*).

**A row that writes through `SettingsModel.setAppWide` draws
`LiveSettingNote` (#3218):** under its card's title where the
whole card is live, under its own label where it sits among a
profile's rows, hidden where `init.lua` owns the row, and a card
that
would mix the two kinds is split, the live card last
(`LiveSettingNoteTests` ▸ `writersDrawTheNote`;
`docs/design-decisions.md` ▸ A setting that skips Save says so
where it sits; the split, the order and a live row through any
other door are review's). Never a second wording, save Never
dimmed's "and lens", and never colour.

**Add no window-wide switch beside `Simple | Advanced`, and no
depth switch inside either root** — new depth goes behind its
container's disclosure or its row's menu (#2654,
`docs/design-decisions.md` ▸ Settings is one surface; #2737, ▸
Simple is a second root). Draw a control Simple needs with the
component Advanced draws it with, never a Simple look-alike; a
control Advanced draws another way — the Screen menu over a
chip's menu — shares its choices and its one write
(`SpaceScreenChoice`, `SimpleSectionsTests` ▸
`placementHasOneDoor`), and a control Simple draws with another
face takes that face as a parameter of Advanced's own component,
as the Space card hands `SpaceModeMenu` its picture
(`LayoutMenuItemsTests` ▸ `cardHandsTheFace`). `SimpleSectionsTests` ▸ `noLookAlikes`
holds Simple's directory to no look tile, recorder, layout menu or
Screen vocabulary of its own; the rest is review's. Keep every
page Advanced's and store the root
only on the switch's pick (`SimpleRootTests` ▸ `pageFlipsRoot`,
`landingIsNotAPick`). Simple edits the loaded profile alone: a
new writer of `settingsRoot = .simple` beside `pickRoot` and a
fresh open settles the edit target as they do
(`SimpleRootTests` ▸ `simpleLeavesAStoredTarget`). A control
Simple starts or stops drawing changes `SimpleCoverage` in the
same change, since the save pill reads it to keep a row on Simple
(`SimpleSectionsTests` ▸ `coverage`, `appRowStays`). On Simple
the pill's rows a look pick reaches fold into its one look row
(`SettingsDiffRowSource.lookFolded`): its members are the keys
Core's one `ShelfLook.unpicked` would put back, and its ↺ is that
call; Advanced never folds (`SimpleLookRowTests`). Simple offers
no preview panel: each Space card's picture is its preview, drawn
from the one `simplePreviewSettings` so a hovered look reaches
every card, and lights its own Space (#2777, `SimplePreviewTests`
▸ `pictureReadsTheHover`). A docked column's width is answered by
the one `SettingsView.dockedPanelWidth`, which the save pill
centres against (`HomeSurfacingTests`). **Key no shell animation
on the page shown**: the shell's spring keys on the root alone,
and only a switch owes the converge of the root it lands on —
Home's cards or Simple's sections (`ShellMotionTests` ▸
`shellMountsTheMotion`, `pagesSwapAtOnce`) — a page case in that
key brings back a morph on every card click. **A row's
menu is never the only door to an editor a row opens**: it is
invisible at rest, so the row also draws a button, as every Space
row's Customize does (#2674, `SpaceCustomizeButtonTests`); a
choice inside a menu the user already sees may stay there. So a row
whose gate says the thing is already there is
`SettingTier.immediate`, never `.showMore`, and its gate is what
gives the tier meaning — `immediateRowsAreGated` pins that every
`.immediate` row carries one. Reading such a row as `.showMore`
hides a user's own configuration from them, which the Shortcuts
area shipped once. The argument is in `docs/design-decisions.md`.

**A GATED string's audience is decided by its gate, not by the
surface it renders on.** Weigh a string against *who can see
it*, not against where it sits: a sentence behind a
power-user-only condition has a power-user reader by
construction. #1071 shipped the first shell command in Settings
copy on that reasoning — the login switch's inert caption, which
cannot render for anyone who did not run the CLI to reach that
state. **A second one owes the same test**: name the gate that
makes its reader a CLI user, or the command does not go in.
This is not licence for ungated copy — an ungated caption is
read by everyone, and the GUI curates for them. The argument is
in `docs/design-decisions.md` ▸ Open at login.

**And the command is an ARGUMENT, never words in the frame** —
`CommandLiteralCatalogTests`. Spelled into the sentence it
reaches a translator, and both answers are wrong: translating it
yields a command that does not exist, keeping it verbatim trips
`english_residue` and `merge-keys` discards the correct work.
Interpolated, it is stripped before that check and never enters
a catalog.

**A live preview that takes a window count owes the arithmetic
a guard, not a source scan.** Layout Defaults' schematics
simulate the count the preview's slider supplies, and a
schematic that takes the count and draws a constant satisfies
every substring a scan can look for while answering nothing —
guard-prover shipped that mutation past the first cut of
`LayoutSchematicCountTests` — the general form of that failure
is [rule-authoring.md](rule-authoring.md)'s "Prove a new guard
reds". So each schematic's count-derived
quantity is internal rather than private and asserted directly,
and the source scan stays only for what arithmetic over
existing types cannot see: a NEW schematic that never took the
count. A suite reading those quantities is `@MainActor`, since
they are `View` properties and reading one off the main actor
traps the runner instead of failing an expectation. One residue
is knowingly unguarded and stated so it is not mistaken for
coverage: nothing pins that a schematic's `body` still *draws*
the quantity it derives, so a correct derivation feeding a
constant frame passes.

**A census-named row that draws no visible label authors its
label key as an `.accessibilityLabel` — and gives back whatever
that label displaced.** The App Rules value menus are the worked
case: neither draws a label of its own — each list's title says
what its one column is (#1608) — while the census names both
rows, by `app_rules.space` / `app_rules.float`. A card title is
no substitute for the modifier, and must not be offered as one:
it names the list, not the control, so the menu has nothing else
to be called. That one call site is
load-bearing three ways — VoiceOver has nothing else to
call the control, `SettingKeyLocaleTests` requires the key in
every locale, and search indexes it — and dropping it is silent
in all three until a locale prunes the key.
`AppRulesCensusRenderTests`' `facetsKeepTheirLabels` matches the
modifier's SHAPE over stripped source, because an earlier cut
accepted any mention of the key and went green when the
modifier became a `.help()`, leaving the menu with no
accessibility name at all.

The second half is not a nicety, and this instruction is what
produced the defect that forced it: **`.accessibilityLabel`
REPLACES the name SwiftUI derives, which for a `Menu` is its
current choice.** Both facet menus announced "Space, pop up
button" and never *which* space, for as long as they shipped —
a sighted reader reads the value off the menu's own label, so
nothing looks wrong, and every guard was green because the label
was exactly where it was required to be. So a control named this
way owes an `.accessibilityValue` carrying what it announced
before, keyed per control on that control's OWN value expression
(`AppRulesCensusRenderTests` ▸ `facetsAnnounceTheirValue`, which
a count of two satisfied with both values on one menu and the
other silent). Draw and speak it from one expression wherever the
cell is a word; where it cannot be — a cell drawn as a GLYPH a
screen reader reads as nothing, which is an override
tombstone's em dash on either App Rules list — author the
spoken variant beside the drawn one and keep the pair in step.
`AppRuleListsWiringTests` ▸ `tombstonesSpeak` holds that each App
Rules menu speaks its word; nothing scans that a pair stays in
step. Read the rule as: whenever you
name a control for VoiceOver, ask what naming it took away.

**A sentence with controls in it is one localized frame, not
connectives between fixed stack positions.** Author the frame
with positional specifiers, split on them, and emit the pieces
in the translation's order (`SentenceFrame`,
`SentenceFrameTests` ▸ `verbFinalOrderSurvives`) — a row
assembled from `"opens in"` and `"and"` keys placed by an
`HStack` cannot be reordered by any catalog, and this app ships
four verb-final locales. The keyboard preview's layout sentence
is the worked case; the argument is in
`docs/design-decisions.md` ▸ App rules.

**And the stack that lays such a frame out adds no spacing —
the frame's own literals carry it** (`SentenceFrameTests` ▸
`splitsInOrder` holds that the split hands them over with their
spaces intact). A per-segment gap reads as merely wide in
English, whose literals already carry their
spaces, and is wrong outright wherever the literal between two
slots opens with a particle that must hug the noun before it
(`は`, `에`): the gap tears it off, in exactly the languages the
frame exists for. So the spacing is the translator's too. A
source scan held this until #1022 retired the App Rules sentence
it was written over, and it never reached per-segment spacing
that is not a stack argument anyway (a `.padding`, a `Spacer`, a
`.frame`), so the whole obligation is review's: a frame laid out
with a gap between its segments is a defect a reviewer names.

**A capability unlocked in one list stays scoped to that list**
(#678). Once a profile carries a single shortcut override, the
override affordance is live on every row of that list — never
re-earned per row — and it turns nothing on elsewhere in the
app. `ShortcutsCapabilityUnlockTests` holds those two.
The third clause has no guard because it needs no code —
**never give an override resolver a display parameter**;
`KeyLayerOverride.resolved(onto:)` takes a base list and
nothing else, and a flag deciding which shortcuts fire is a
second config the user cannot see.
Container-level greying is census-driven there (the container
gate plus `exemptFromContainerGate`), but a ROW's grey
predicate stays wiring-owned even in a census-rendered area —
the census `gate:` names the owning setting, the exact
predicate (resolved shown-bar values, auto sentinels) lives in
the row builder. A Phase 3+ area copying the Bars shape copies
that split too; don't expect editing a row's census gate alone
to change on-screen greying — and the reverse obligation holds
in census-rendered areas: **retargeting a row's grey predicate
updates that row's census `gate:` in the same change set**, or
the declared owner and the wiring drift apart with every test
green. Until
the *other* areas render from the census, their hand-written
views stay the behavioral authority — so **a change to a
Settings row's placement, its `GreyOut`/`disabled` gating,
or its `L()` keys updates the matching `SettingKey` entry in the
same change set.** The census's gates were transcribed from the
live wiring once; nothing mechanical can re-derive them from
views, which is why the obligation sits here, where every
`Sources/KiwiDesk` edit loads it. The 4f guards
(`SettingKeyCensusTests`, `SettingKeyLocaleTests`,
`SettingKeyModelParityTests`) catch the model and locale halves;
placement and gating drift only a reviewer — or this rule — can
catch. Text stays key-only: `scripts/extract-keys` reads the
views' `L(key, english)` call sites, so a change that deletes a
view must re-author its keys through a scanner-visible shape in
the same change or the keys are pruned from every locale.

**A census row placed in a container a `SettingsDisclosure`
draws collapsed owes a catalog CHILD of that drawer, keyed on
its label key, and a `.searchAnchored` at its render site — or
its search hit lands with the drawer shut and the row
unrendered (#1250).** A census hit resolves to the catalog
control carrying its label key (`SettingsSearchIndex.row(for:)`),
and the drawer expands only for its own `childIDs`; an
anchor-less row lands on the destination root, which for a
drawer's interior is a page showing nothing it named. A drawer
declared WITH children joins the register in
`SettingsSearchDrawerAnchorTests` — whose
`drawerHitsOpenTheirDrawer` reads each registered container's
indexed `.showMore` census rows live and requires each to resolve
to a child exactly one of its drawers expands for — and a
drawer declared CHILDLESS joins `SettingsCatalogDrawerTests`'
register with the reason it carries none; each register is
pinned against the catalog by reflection
(`filledRegisterIsComplete`, `childlessDrawersArePinned`), so
a drawer in neither reds. Those suites read the CATALOG and
never the view: the `.searchAnchored` half is
`SettingsCatalogSiteTests`' (a declaration no view references)
and `SettingsCatalogArgumentTests`' (a mount counted once), and
neither register sees a mount deleted while its declaration
stays. `GeneralAdvancedControls`, the two
bars' Style children and the Gaps drawers' `GapEdgeControls`
are the shape. The census↔catalog join reads the label key and
no instance (`SettingsSearchJoinTests` holds that no two
catalog entries in one destination carry one census row's
key), so two census rows sharing a label key stay anchor-less
until the census row carries an instance the join can read,
never resolved onto the first declared; which rows the fill takes at
all is `docs/design-decisions.md` ▸ *A search hit lands on the
control only where the section hides it* (#277).

## Home, the shell (#678 turn 9)

Home (a card grid; `model.destination == nil`) is the only
navigator — there is no sidebar. The conventions a shell change
must keep:

- **One offer predicate.** Whether a destination is offered —
  the #18 stored-profile axis — is answered by
  `SettingsDestination.isReachable`, which the grid (through
  `HomeCardOrder.offered`), the `settingsNavigate` guard, search
  and the reveal all consult; a hand-negated copy is the drift
  #18's one-predicate rule exists to prevent
  (`HomeCardOrderTests`, `HomeSurfacingTests`). Gate no
  destination on the screen count: Screens shows on one screen
  too (#2690; `SettingsSearchTests` ▸
  `screensSearchableOnOneScreen`). The
  search panel shows NOTHING before
  a query (#1470): the field takes the window's arrival focus,
  so any row drawn before one pops over Home on every open
  (#1468), and `results("")` stays empty so a bare Return
  cannot navigate somewhere unnamed (`SettingsSearchTests` ▸
  `emptyQuery`; `HomeSurfacingTests` needles the query-only
  panel). A "recent destinations" list under the field is a
  second navigator.
- **A card is an answer**: subtitles derive from the draft
  (`HomeCardContentTests` holds the derivations), save AI's,
  which is fixed because KiwiDesk cannot read an AI app's state
  (`docs/design-decisions.md` ▸ The AI page sets an AI app up
  and never reports on it), and Shortcuts', which names its
  page's segments from `ShortcutsSegment`'s titles while its
  conflicts take the shout (#3184). Previews
  come only from renderers that already ask the real data, and
  only the Shortcuts conflict may shout — glyph + text, never
  hue alone. A profile card's picture rides the desktop plate
  (#786), drawn from the draft through the `schematicPalette`
  environment — never an init parameter — on the plate its
  appearance picks (#2859, #3041), except Home's cards, whose plate
  is dark in both modes (#3040): **a desk picture takes its plate through
  `deskPlate` / `platePaint`, the picture's one palette
  writer, and never names `SettingsTheme.previewPlate` itself**
  (`PlateGroundWiringTests`). **A picture reads the paint's
  values, never branches on its ground or picks its own
  fallback**: a plate view with no writer reads
  `SchematicPalette.unresolved`, and a value the light plate
  needs is an accessor on the paint. Every desk picture takes
  it, KiwiVision's scene included; only the look tiles
  (`LookPlate`, #1740) keep their own ground, whose overlay takes its
  light or dark ink from the one answer for what it stands on:
  `LookPicture.isLight` for a wallpaper (#3925), else
  `LookPattern.isLight` (#3927); the look picker's caption takes its
  ink and its shade from `LookCaptionShade`, and no drawing carries a
  shade of its own (#3976); and only Home's cards
  keep the dark plate (`PlateGroundWiringTests` ▸ `oneDarkHost`).
  **No view forces an appearance where the plate paint could read it** — a
  `colorScheme` write, `preferredColorScheme`, an AppKit
  appearance set; a file in the Settings trees that must joins
  `PlateGroundWiringTests` ▸ `appearanceWritesAreRuled`'s
  register with its reason (#2871). On the dark
  plate the fold floors against it; on the light one a failing
  ring darkens (`lightRingHex`, #3041) and bars keep the look's own
  colours, with no ink floor. The two
  card heights derive from the group partition.
  `HomeCardChromeTests` pins the heights pair, the plate's
  shape, silence and group parity and the stroke-above-clip
  order; `HomeCardPaletteWiringTests` the per-struct palette
  consults, the floor and the shared border-width remap;
  `PlateGroundTests` the ring over the bundled looks.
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
  answer it: a row asks `ConflictText.severity`, never `of` alone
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
  drawer's is the layout in play, #1440); what it may not be is
  a neighbour's rows, such as a seeded Go-to row opening the move
  offer. The macOS Desktops section's moves drawer
  (`MacOSDesktopsSectionTests`, `MacOSDesktopsPredicateTests`)
  and the Track drawer in Move windows (#1440,
  `ShortcutsTrackOfferTests`) are the instances; where a
  container's `.immediate` tier holds an offer (the Track
  drawer), its order list is the census rows carrying exactly the
  gate its `bound` consults (`ShortcutsCensusRenderTests ▸
  moveWindowsTier`), and a family joining that drawer takes that
  gate. A drawer over a `.showMore` tier carries no census gate,
  and its hold-open is a resolver reading of its own verbs
  (`ShortcutsGates.desktopMovesBound`).
- **A new surfacing branch or one-line wiring decision in the
  shell joins `HomeSurfacingTests` in the same change**, keyed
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
  share a property** (#1173). Hover shipped on the Home card's
  border, where the #760 marking then lived, so the two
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
  (▸ *In KiwiHub, rows fill and tiles ring*). The pointer still never
  replaces a marked stroke: selection's colour and weight win, and a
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
- **In KiwiHub, rows fill and tiles ring (#3210).** A list row — a
  Windows row, a Desktops line — takes the solid `paint.selection`
  fill for its selection, as native lists do. A tile — the app strip,
  a layout tile, a Desktops icon — takes a 2 pt `paint.selection`
  ring with no fill over its unselected inks, and the ring alone
  while it is also under the pointer
  (`KiwiHubTileSelectionTests` ▸ `tilesRing`, `rowsFill`). A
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
  `KiwiHubBadgeTests`). An item
  in use — a current view chip, the shown Desktop's title — takes a
  filled check circle in its own ink, never the accent, and a chip's
  name goes semibold over the width every chip reserves; the
  #3042 exception and the mark are review's, save the shown
  Desktop's check, which names no accent (`DesktopTitleHoverTests`
  ▸ `checkKeepsItsInk`). **A Desktop's title under the pointer is
  the owner's exception to the lift (#3484):** it rings its
  Desktop's card — a column with separate Spaces, a row with
  shared Desktops (#3602) — with a thin `paint.selection` stroke,
  lighter than a selected tile's 2 pt ring, and draws no ground of
  its own
  (`DesktopTitleHoverTests` ▸ `cardRings`, `rowRings`,
  `titleStaysPlain`). **In the shared-Desktop grid a row header
  draws the Desktop's own facts** — its title, ✓ and profile — from
  Core's `DesktopOverview.Row`, never from one column's card, and
  the geometry sizes the header from the same row (#3602,
  `DesktopOverviewRowTests` ▸ `sharedRows`,
  `DesktopsGridGeometryTests` ▸ `headerReadsTheRow`).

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
takes more than its row asks first, a whole layer or lens and the
"Layers edited" row (`SettingsRowRevertGroupTests` ▸
`onlyShortcutsAsk`) — and the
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
row left unfolded).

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

## Responsive width (#678 turn 17a)

The window is the user's to make narrow — tiled like any other
window (#678 item 18: `SettingsWindowController` stamps
`OwnWindowTiling.identifier` and
`OwnWindowTilingSeamTests`' map is the one copy of who may;
the engine-side obligation this creates — own windows
discriminate per window, and a new one is chrome by default —
is in [input-and-animation-pointer.md](input-and-animation-pointer.md), which
owns the `Events/` lane that enforces it), floatable if they
say so, and hand-draggable either way. What
it sheds as it narrows, and in what order, is
ruled: **preview (1200) → row layout (900) → chrome (820), and
controls never.** 720 pt is the hard minimum, below which the
window stops resizing. The argument is in
`docs/design-decisions.md` ▸ narrow windows; the obligations
that fall on a change here:

- **`SettingsWidthClass` is the one derivation.** The shell
  measures once and publishes the band through
  `\.settingsWidth`; a site that compares a width of its own
  is the drift the type exists to end, and a second literal
  720 anywhere is how the window comes to resize below its
  own narrowest band. Properties that share a threshold are
  DERIVED from each other (`docksSavePill` *is*
  `stacksRows`), never re-tested against the number.
  `SettingsResponsiveOrderTests` walks every supported width
  and holds the order as implications between them.
- **A capability may lose its layout, never its reachability.**
  An area offering a preview lands on exactly one of docked ·
  floating · offer (`SettingsPreviewForm`, total by
  construction; `SettingsResponsiveOrderTests`'
  `previewIsAlwaysReachable` walks every band against every
  answer) — a fourth state, no card and
  no offer, is one deleted `else` away and is exactly what
  "controls never" forbids. The detached card's close is
  per-mount `@State` cleared on navigation, never a stored
  preference: the panel is dropped by WIDTH, and an answer
  that outlives the window growing back is the collapse
  handle `DetailPanelTests` bans, wearing a different name.
- **A card the user can move is clamped by arithmetic**, not
  by a gesture bound — dragged past an edge at the minimum
  there is nothing to bring it back
  (`SettingsFloatingPanelTests`).
- **A gesture that moves a live preview owns no build of it.**
  The `@GestureState` goes in a view that takes the preview as
  an already-built child (`MovableCard`), never in one whose
  body constructs it: a gesture update invalidates its
  declaring view every frame, and `SettingsDetailPanel`'s body
  diffs the whole draft and redraws a schematic. The symptom
  is stutter under the pointer, which no suite can see — the
  residue that survived even this shape is #813. The same
  obligation binds any future surface that animates a preview.
- **Two controls in one strip are two accessibility elements.**
  A label on the row that CONTAINS a button either renames it,
  swallows it or is dropped, and all three are invisible to
  every locale guard — both keys are present, both render
  somewhere. The card's grip and its × are named apart, held
  by `SettingsFloatingPanelTests` on the modifier's shape.
- **The row axis has one application site.**
  `SettingsRowShape` is where a label meets its control; a row
  framing `settingsLabelColumn` itself keeps the wide
  arrangement at every width, which is invisible in review and
  in every other guard (`SettingsRowShapeTests`' `allowed` map
  is the one copy of who may). It swaps `AnyLayout`, never an
  `if`: both arrangements draw the same two children, so the
  identity survives and a menu stays open, a field keeps focus
  and the reflow animates instead of flickering under a drag.
  What the scan watches is a label FRAMED to a settings column,
  every spelling of it — a row laying its label out some third
  way (a `Grid`, a `Spacer`) is review's to catch, and a new
  column constant joins the needle list with its own site. One
  such spelling was already loose when the list was first
  written.
- **A component that changes KIND stays one view.** The save
  pill docks into a full-width bar below 900 through a
  parameter on `SettingsFooter`, not a second footer type —
  two views describing one draft is two places for them to
  disagree — and the shell, not the footer, decides which
  container it mounts in. Both mounts are needled in
  `HomeSurfacingTests`, because either one alone leaves a
  width band with no save affordance at all. Stated residue,
  since it is the one place this pass accepts what it forbids
  for rows: the two containers are different structural
  positions, so crossing 900 rebuilds the footer and drops its
  view state — an open unsaved popover closes, and a
  half-typed profile name in its naming alert is lost. Both
  need a resize mid-edit to reach, and the alternative is a
  footer mounted in neither place properly.

## The keyboard path (#678 turn 20a)

"Accessible with VoiceOver" and "usable without a mouse" are two
claims, and this tree has historically shipped the first while
believing it shipped both. The argument is in
`docs/design-decisions.md` ▸ usable without a mouse is a second
claim; the obligations a change here takes on:

- **A `.contextMenu` is right-click and nothing else**, macOS
  having no default key that opens a focused control's
  contextual menu. So a row offering one routes it through the
  ONE composition seam — `rowActions(id:_:)`
  (`ContextShortcut.swift`) — which takes the builder ONCE and
  applies right-click, VoiceOver's named actions and the
  focus-gated keyboard chord itself; a bare channel spelled
  beside the seam is how a crossed pairing or a stale mirror
  ships, and `KeyboardActionParityTests` bans it outside the
  seam file while pinning the seam's own composition (the one
  builder, the chord, the focus gate). The chord, the hidden
  anchor mechanism and the focus-gating argument are
  `ContextShortcut.swift`'s doc's to own — the user-facing copy
  is `docs/user-guide.md` ▸ Using Settings from the Keyboard,
  and the ruling behind the shape (a key on the focused row,
  after a visible `⋯` was rejected twice and a whole-chip
  `Menu` ate the drag) is `docs/design-decisions.md` ▸ the row
  menu's keyboard route. Two obligations ride along: a row
  joining the family must be able to HOLD focus (the
  assignment chip needed `.focusable()` — an `HStack` has no
  Tab stop of its own), and the chord's landing is a device
  fact — eye-confirm with keyboard navigation ON; the guard
  proves wiring, never behavior.
- **A control whose label is a sibling `Text` has no name.**
  VoiceOver derives a name from the label a control OWNS;
  a `Text` beside it in an `HStack` names nothing, and the
  control announces a bare value — a percentage, for the window
  count sliders. Name the control and hide the decorative twin,
  rather than leaving one value spoken as three elements.
  **And a control that is NAMED is VALUED in the same change
  (#812):** `.accessibilityLabel` replaces what SwiftUI derived,
  which for a `Picker` or `Menu` is the selection, so the label
  that names it is the modifier that silences its choice —
  `AnnouncedValueTests` scans every labelled `Picker`/`Menu`
  chain for the value beside it, against an exact census of who
  is labelled. A `.menu` picker under `labelsHidden` keeps no
  AX title (the dated observation is the design decision cited
  below), so `DropdownRow` takes the selected option's title
  from its site as a required argument
  (`AnnouncedValuePinTests`), an on/off control taking
  `ToggleRow` instead (#2032, `ToggleRowShapeTests`);
  `SettingsSlider` takes
  `label` and `spokenValue` as required arguments and re-earns
  the Tab stop and arrow keys a custom-drawn view has no claim
  to; `SettingsRowLabel`'s text is drawn, not spoken, since every
  control in the shape names itself. The argument is
  `docs/design-decisions.md` ▸ a name replaces the announcement.
- **A picture speaks as ONE description, read from the
  drawing's own predicates.** A schematic's `axLabel`, the
  keyboard board's `KeyboardBoardSpoken` sentence — one element
  whose label is the picture's meaning, never an element per
  mark and never a caption read beside it a second time; the
  spoken form consumes the same predicates the marks do
  (`KeyboardCensus.state`, `overwrittenReserved`), so it cannot
  disagree with them (`KeyboardBoardSpokenTests`).
- **A title component carries `.isHeader`.** A reader who
  cannot glance moves card to card by the headings rotor, so a
  new section, group, panel or area title joins the ones that
  declare it (`AnnouncedValueTests` counts them per site); nothing
  headless proves the rotor lists it — verify on device.
- **A dim is not a sentence.** A greyed row that announces only
  "dimmed" is a dead end: the dimming says an answer exists and
  withholds it. **Which channel carries the reason is derived,
  not chosen** (#815): `GateReasonPlacement` reads the census —
  a block gate keeps its `?` anchor, a row whose cause is in its
  own container needs nothing, a row gated from another
  destination owes a LIVE pointer naming that destination, and
  only what falls through all three draws the reason INLINE,
  outside the dimmed subtree, the way `LoginItemCard`
  already does. What SHAPE the remote
  pointer takes follows from the block: a `?` where there is a
  live label above the dimmed rows to hang one on (Colors &
  glass), a `CrossReferenceRow` under them where there is not
  (the per-space override editor, #841) — either way it must be
  reachable while the rows it explains are inert, so it is drawn
  outside the `GreyOut`, and hover text alone never discharges
  it. **A row whose gate's owners span destinations takes its
  channel per REASON**, from the owners that reason names
  (`SpacesGates.InertReason.isRemote`), since the per-key
  `channel` answers one arm only (#3123, `SpacesGateTests` ▸
  `reasonsAgreeWithTheCensus`). So do NOT caption every greyed
  row — a `GreyOut` inside a `ForEach` stamps its sentence under
  every child, and several of these greys are ordinary states.
  `GateReasonPlacementTests` holds the derivation against the
  sites that draw one and reds when the per-space editor's
  pointer falls back to hover text; `GreyOutAnchorTests` counts
  the `?` anchors, exactly, so losing one is a conscious edit.
  **A hint is not a proven substitute**: an
  `.accessibilityHint` on `GreyOut` was written and backed out
  because that modifier wraps whole blocks, so whether it
  reaches the controls inside — and whether its empty value
  displaces a hint a descendant sets for itself, as
  `ColorField`'s swatches do — could not be observed headlessly.
  `GreyOut`'s docstring carries the two failure modes; re-adding
  it needs an Accessibility Inspector session recorded first.
- **A destination has to be able to HOLD focus, which is not
  what "always drawn" means.** macOS gates keyboard focus for
  everything except text fields and lists behind System
  Settings ▸ Keyboard ▸ Keyboard navigation, which no app may
  set for the user and which was OFF by default as observed on
  macOS 26.6.1, 2026-08-11 — check it again rather than trusting
  this sentence, the default having moved across releases before. So a pop-up
  menu, a checkbox or a button accepts a `@FocusState`
  assignment only on a machine that has turned it on; where it
  has not, the assignment lands nowhere and focus falls to the
  window's first text field — the search field at the top,
  which is the "focus goes to the top" outcome the rule below
  exists to prevent, arriving by a different road. Deleting a
  space shipped exactly that way: the destination was correct,
  always drawn, needled, and reachable by nobody on a default
  Mac (owner eye-confirm, 2026-08-11).
  **Verify a focus destination with keyboard navigation ON, and
  read a green needle as saying only that a destination was
  named.** Nothing headless separates drawn from focusable, and
  `docs/user-guide.md` ▸ Using Settings from the Keyboard is
  where the user is told which setting this all presumes.
- **Every shape change states a focus destination**, and the
  destination must be a control that is always DRAWN. Binding a
  return to a conditionally offered affordance sends focus to a value no
  view claims, which lands at the top of the list — the exact
  behaviour the rule exists to prevent, and invisible to a
  source-needle guard, which is why the wirings in
  `KeyboardActionParityTests` are keyed on their use sites.
  The shell states two of these itself (push focuses the
  CONTENT PANE, return restores `nav.homeReturnFocus`); a
  sub-view the shell cannot see states its own, and a deletion
  reads its
  neighbour through the one `DeletionFocus.neighbour` rule
  (#816, PR #842) — BEFORE the mutation, or it names whichever
  row slid into the gap (`DeletionFocusRoutingTests` ▸
  `noPrivateCopy` bans a pasted copy, #3059). Naming a
  destination is a different
  claim from focus arriving there, and on a machine without
  keyboard navigation the two outcomes look identical.
- **A shell statement hangs on the view that OUTLIVES the
  transition, never on the one the transition builds** (#996).
  `onChange` does not fire on a view's first appearance, so a
  raise hung on the pane it focuses states nothing on the one
  navigation that creates that pane — #998's defect at the
  opposite polarity. That is why the arrival raise sits on
  `structuredShell` rather than beside the `.focused` it drives,
  which reads like the tidier placement and is the broken one.
  `KeyboardActionParityTests+Shell` pins the raise to that chain,
  and by DEPTH rather than by order: pinned only by its
  neighbour, the closure and that neighbour moved together and
  the guard stayed green (`guard-prover`, 2026-09-01).
- **A navigation states a focus destination only when the
  PLATFORM would have moved focus** (#991). macOS moves focus for
  a key press and not for a click, so stating a destination on a
  mouse navigation draws a ring the platform would not have
  drawn. Fix it at the navigation, never at the ring:
  `.focusEffectDisabled()` answers the user's own Full Keyboard
  Access settings for them, which
  `docs/design-decisions.md` ▸ *a focus ring is the platform's*
  forbids. **Refuse a positive MOUSE event, never require a
  positive key event**: VoiceOver presses a control through
  `AXPress` with no `NSEvent` behind it, and `currentEvent` is
  the last event RETRIEVED rather than one cleared after
  dispatch — so a test that must see a key press states nothing
  for a screen-reader user, whose cursor follows focus onto a
  view the navigation just destroyed. The predicate fails toward
  stating a destination for that reason. The input source is
  read in ONE place — the
  `destination` write every navigation path already passes
  through — because the risk is not that a READER forgets the
  condition (there are two, and `SettingsInputSourceSeamTests`
  counts them) but that a navigation path added later never
  records it. Store it rather than re-reading at the statement:
  both statements run after the dispatching event is gone, so
  asking at the use site reads whatever event is current then,
  which is the bug rather than the fix.
- **A refusal spelled on a CONTAINER's focus binding says
  whether its focus can land on a descendant** (#1309). A
  container's `.focused($x)` reads "focus is WITHIN me", so a
  click into a `TextField` inside it turns the binding true
  exactly as the container's own ring would — and a refusal that
  cannot tell them apart clears the field the user aimed at,
  which shipped as a dead hex field and, before that, as a
  deleted one (#1279). The choice is the CALLER's and is stated
  at the call, never inferred: `ClickBornFocusTests` derives the
  population the way `ArrivalRingTests.clickRefusalCensus` does
  and reds on a focusable control that rules neither value. A
  leaf passes `false`, which keeps #991's ring reachable for it
  rather than merely likely.

## Colour (#678 turn 16b)

Every surface, border and ink in the Settings tree comes from
`SettingsTheme`. The obligations that fall out of it:

- **A new colour goes through the theme.** A hex literal or a
  system colour beside a view is the drift the type exists to
  end. `SettingsThemeTokenTests` holds the only copy of the hex
  table (alphas included — `planeRing` is a construction that
  exists in dark only) and resolves each token under `.aqua` AND
  `.darkAqua`, so a token wired to one branch in both modes
  reds; `SettingsThemeWiringTests` puts every declared token in
  exactly one of two lists — wired at a named render site, or
  deferred with a reason — so a token nothing draws cannot ship
  quietly. Two lenses hold the pass-7 verdicts:
  `SettingsThemeContrastTests` computes WCAG ratios from the
  shipped tokens at the render's own alpha — its pairing list is
  hand-kept, so **a change drawing an ink on a surface it did
  not draw on before adds the pairing there in the same change
  set** (the board's ring pairs stay `ColorVision`-governed in
  `KeyboardRingSeparationTests` — one authority per pairing) —
  and `SettingsRawColorTests` bans
  fixed hues, RGB literals and fixed white/black outside its
  reasoned maps, with `SettingsFixedGroundTests` banning both
  hierarchical greys and ambient-inked controls on the
  FIXED-dark chrome families
  (stem-derived, so a §2.1 split cannot fall out of it) — on
  mode-varying surfaces `.secondary` still self-inverts and
  "prefer a concrete ink" stays a preference.
- **A plane's edge is `hairline`; a rule that is no plane's edge
  is `hairlineSubtle`** — between a card's groups or entries,
  between chips in a strip. `hairline` is the stronger in both
  modes (`SettingsThemeTokenTests`): in dark a rule at the edge's strength competes with the
  edge of what holds it, and in light the edge has to shape a white
  card on a pale page (#3040). No scan tells a rule from an edge, so
  this is review's.
- **A dark plane on a dark ground takes the `planeRing` seam**
  (16b's one non-swap construction): where a fixed-dark surface
  meets a mode-varying one — the plate, the save pill, the
  search panel, a drag lift whose black shadow dies in dark —
  the inset light line is the edge, drawn OVER any hairline,
  transparent in light by the token itself, never by a
  `colorScheme` branch. The light plate (#2859) is not a dark
  plane: its edge is its own token, `lightEdge`, carried in the
  resolved paint (`SchematicPalette.edge`), and `planeRing`
  stays the dark seam unchanged.
- **`Color.accentColor` is not the accent.** It reads the user's
  *system* accent and is unaffected by `.tint`, so in this
  window it renders the app's own decoration in a hue the app did
  not choose. Retired outright, along with the two `NSColor`
  window surfaces, by the lens in `SettingsThemeWiringTests` —
  which carries no exemption map on purpose.
- **A focus RING is the exception, and stays the platform's**
  (#833). `NSColor.keyboardFocusIndicatorColor` reads the user's
  system accent and ignores `.tint` exactly as
  `Color.accentColor` does, but here that is right: a focus ring
  follows their accent AND their "Increase contrast" and
  focus-ring settings, which is behavior, and the north star
  binds behavior to the platform. So **leave a `TextField`'s
  ring alone** — converting one to `.plain` to paint it kiwi
  removes the platform's indicator, and a control that does that
  owes an indicator of its own plus the contrast the platform's
  had — the search chip is the worked example, which took
  `.plain` for the chip shape and then owed itself an indicator
  (its accent at 0.55 measured 1.52:1 on `sunken` and had to go
  to full strength). The argument is in
  `docs/design-decisions.md` ▸ a focus ring is the platform's.
- **The accent marks control FILLS, never text naming a value.**
  A checked checkbox, a selected segment, a prominent Save.
  **A control style that colours its label from the tint owes a
  neutralisation a guard can count** — the menus pair it per
  call site, `.menuStyle(.borderlessButton)` →
  `neutralMenuLabel()`, and the menu-style pickers pair the
  same modifier, `.pickerStyle(.menu)` → `neutralMenuLabel()`,
  because macOS 27 draws a picker's label from the tint while
  the window is key where macOS 26 did not — a style the census
  does not count is one the next OS can turn green, and a
  `Picker` with NO style is the pop-up on macOS and counted
  nowhere, so a pop-up picker names `.pickerStyle(.menu)`
  explicitly (#1502, `SettingsLabelNeutralityTests`) — and a
  `.bordered` action button takes `settingsActionButton()`,
  which seals the style to `neutralButtonLabel()` by
  construction (#771) after per-call-site pairing shipped the
  same defect in a second style (#759). So treat the style as the unit, not the
  site: the fix is never a local recolour. A raw
  `.buttonStyle(.bordered)` is legal only in
  `SettingsBorderedSealTests`' `borderedExempt` map — the one
  copy of who may, whose entries name the source token that IS
  each reason, so an exemption whose grounds have gone reds —
  and a direct `.neutralButtonLabel()` on any other style stays
  enumerated in `SettingsLabelNeutralityTests`'
  `neutralisedDirectly`. A button with no `.buttonStyle` at all
  renders bordered on macOS and takes the tint identically
  while matching no needle — give an action button an explicit
  style, which is what brings it under the guards
  (`SettingsButtonStyleConventionTests`, whose arithmetic
  counts a seal as naming one).
- **A button carrying an accent FILL takes the second seal.**
  `.borderedProminent` picks its own label colour, and on macOS
  that is white — which `SettingsTheme.accentInk`'s docstring
  rules out on kiwi, and whose legal replacement
  `SettingsThemeContrastTests` measures. So an
  accent-filled primary action takes `kiwiProminentButton()`,
  which pairs the fill with `accentInk` by construction exactly
  as `settingsActionButton()` pairs the bordered rank with its
  neutralisation one rank down; both spellings count as naming a
  style in `SettingsButtonStyleConventionTests`. Read neither
  seal as a finished sweep: a site still on `.borderedProminent`
  is drawing white on the accent, and adopting the seal there is
  its own change and its own eye-confirm.
- **A button that opens a pop-up of its own takes the third
  seal, `settingsPopUpTrigger()`** — the Font and app pickers'
  triggers and the profile chip — so from outside it reads as the
  native pop-up beside it: a capsule with no edge on the chip fill
  ladder, still lifting under the pointer (owner ruling
  2026-10-17). It drops `chipEdge` for these triggers alone; an
  action button keeps the edge. The seal pairs
  `PopUpTriggerStyle` with `neutralButtonLabel()` by
  construction, and that style is spelled nowhere else
  (`PopUpTriggerTests`); it counts as naming a style in
  `SettingsButtonStyleConventionTests` and is banned on fixed-dark
  grounds with the others (`SettingsFixedGroundTests`).
- **`UpdateAlertButtonStyle` is the two update alerts' alone**
  (#3937): a full-width capsule with no edge, standing in there for
  both `settingsActionButton()` and `kiwiProminentButton()`, and
  pairing the accent with `accentInk` as the latter does. A further
  surface wanting it asks for its own ruling
  (`UpdateAlertLayoutTests` ▸ `styleStaysInTheAlerts`).
- **A state on the accent seal is a FILL swap, never an opacity
  over the ground.** A translucent state composites against
  whatever the button sits on, so one modifier pressed darker on
  the tour's page and lighter on the save pill and drained the
  label the seal exists to keep readable — the #1198 defect one
  layer in. Each state names its own opaque token, which is what
  lets the style promise a ratio it can measure;
  `KiwiProminentButtonStateTests` holds the spelling and the
  rest > pressed > disabled rank, and `AccentStateSeparationTests`
  holds the colour-vision floors. **A new site taking the seal
  adds the ground it sits on to that first suite's hand-kept
  list**, the same obligation the contrast suite's pairing list
  carries — a ground nothing lists is one the disabled fill's
  legibility is measured on by nobody.
- **Where the ground is fixed, the ink must be fixed too.**
  The hierarchical-grey ban below is one half of this; the
  control side is the other, and it bites hardest in the state
  nothing renders in a test — an inactive window. Owning the
  ink is NOT the test, which is the trap: `settingsActionButton()`
  states its own `SettingsTheme.ink`, and `ink`'s light value is
  byte-identical to `savePill`, so it collapses exactly as
  AppKit's own pick does. Both spellings are therefore banned on
  these families by `SettingsFixedGroundTests`'
  `fixedGroundsBanAmbientButtonInk`, along with the two
  neutralisations, which carry the same token (#1198;
  `docs/ui-patterns.md` ▸ the accent-fill exception carries the
  measurements, and is the one place they are stated).
- **A `.plain` control on a fixed-dark family states its own
  ink.** `.plain` draws none, so it is the one legal way through
  that arm — and a site that then names no `foregroundStyle`
  inherits the ambient `.primary` and reopens #1198 one control
  over. No needle can see that, which is why it is written here
  as an obligation rather than left to the guard.
- **A file family whose GROUND is a fixed-dark token joins
  `fixedGroundStems` in the same change set.** That list now
  governs two invariants, and `expectEveryStemMatched` only
  proves a DECLARED family still matches a file — a family that
  never joined is silently outside both bans. The list holds
  file stems, so what joins it is the family, not the token:
  a file that merely draws a fixed-dark plate as ONE element on
  a mode-varying ground is deliberately outside the model —
  widening the stems there would ban an ambient ink across a
  file whose own ground does move. **Whatever such a file draws
  ON that plate still states a fixed ink**, and only review can
  see it; `SettingsFixedGroundTests`' docstring names the
  shipped cases. A plate counts as fixed here: a picture reads its
  paint (#2859, #3041), so its ink is the resolved paint's, never an
  ambient grey, and Advanced's Layouts sketch files sit in the
  stems for it.
- **A warning takes `WarningBox`, never a `warningSurface` fill of
  its own** (#2982, `WarningBoxSeamTests` ▸ `oneFill`,
  `WarningBoxSeamTests` ▸ `sitesTakeTheBox`).
- **Prefer a concrete ink to `.secondary` wherever an ancestor
  may set a foreground.** `.secondary` and `.tertiary` are
  *hierarchical* — derived from the enclosing foreground, not from
  a fixed grey — so one container-level `.foregroundStyle` turns
  every caption beneath it into a translucent shade of that
  colour. A container-level foreground plus a tinted row is how
  the header and the empty-icon placeholder both shipped
  green-on-green for an afternoon.
- **No `foregroundStyle` with a secondary layer on a container
  holding a native bezel control** — a checkbox, a radio group, a
  switch, a pop-up (#3734). A checkbox paints its unchecked face
  with the secondary layer of a hierarchical style set above it:
  a window-wide `.foregroundStyle(.primary, .secondary)` drew the
  New Screen Setup window's unchecked box as a solid dark grey
  square (macOS 27.2, 2026-11-30). The others are unmeasured and
  take the same rule. Set the ink on each `Text`
  from `SettingsTheme` instead, and leave a native control's own
  label its system ink. A tinted panel's styles (the bullet on
  `panelGlassChrome` below) sit over a text field, which paints
  no secondary face, so they are outside this. The Update and New
  Screen Setup windows' ground, `updateWindowGround()`, is
  `SettingsTheme.card` and sets no style
  (`UpdateWindowGroundTests`); their folders spell no hierarchical
  style, and only a notes card holding no native control sets a
  two-layer one (`UpdateWindowInkTests`). Any other container is
  held by review.

## Source-scanning guards have scan ROOTS, and a new tree joins them

Several guards scan directories rather than the whole target, so
a GUI tree outside their roots is not partly covered — it is
silently exempt from a fail-open guard. **A new directory under
`Sources/KiwiDesk` that draws chrome joins `ChromeScanRoots` in
the same change that creates it**, and one that renders a
**schematic** joins `LayoutSchematicPlacementScanTests`' roots
as well. A moved or renamed directory reds rather than going
quiet: `ChromeScanRootsTests` checks the shared list once for
every guard reading it, and a guard declaring its own roots
carries its own root-coverage check.

`ChromeScanRoots` is the ONE list of which trees draw the app's
own chrome, and a guard that scans chrome reads it rather than
hand-listing the trees again — the membership test, and why the
list is shared at all, are its own doc comment's. A guard
scanning a different question (the placement scan watches the
trees that draw schematics, which is not the same set) declares
its own roots and says in the suite what makes them narrower.

The Onboarding tree is the worked case: it shipped a raw
`.green`/`.orange` status hero in the first window every user
sees, for as long as it existed, because the lens
stopped at `Settings/`.

`Shortcuts/` is the second, and it says the lesson does not
transfer by being written down once. It shipped the retired
`Color.accentColor` and a styleless `Button`, so on a Mac whose
system accent is not green the ⌃⌥K panel drew a pink chip and a
pink button inside a kiwi app (#1293) — every suite reading
`ChromeScanRoots` blind to one directory at once, which is what
sharing the list buys and costs. **Widen the roots BEFORE the
change that needs them, not after**, and expect the lens to red
on what is already there: doing it after lands new work on a
surface nothing watches, and the reds are the backlog arriving
rather than a regression.

## This tree draws glass through one modifier

`glassChrome(in:)` is the SwiftUI home for the Liquid Glass
branch, the way `GlassPlate.swift`'s docstring is the AppKit
one. Same platform feature, same `macOS 26` line, different call
— so a second `#available` spelled at a call site is how the two
halves of one idea come to disagree.

Obligations:

- **A surface adopting glass calls `glassChrome(in:)`**, never
  `.glassEffect` beside it, and gets the fallback and the clip
  for free. `GlassChromeSeamTests` holds both — the call's one
  home, and the clip OUTSIDE the availability branch, which the
  first cut got wrong: `glassEffect(_:in:)` draws in a shape
  without clipping to it, so the modifier built to stop the two
  halves disagreeing shipped them disagreeing.
- **A popover wears `settingsPopoverChrome()`**, the one Settings
  popover surface (#2503), or is ruled out with its reason in
  `SettingsPopoverChromeCensusTests`' `exempt` map — the one copy
  of who may — by #2399's test: a popover whose meaning rides in
  fills or hues stays on the material
  (`docs/design-decisions.md` ▸ the search results entry).
- **The fallback keeps today's design**, not a glass-adjacent
  approximation (owner, 2026-09-07). *Keep the old design* and
  *keep the design language* are different answers and the first
  is ours: a surface degrading to something nearly glass claims a
  finish the machine cannot draw. **A fallback carries a Fill
  only by ruling**: KiwiHub and the cue plates wear it flat over
  their material, minted by `KiwiShelf.frostFill(opaque:)` and
  drawn by `panelGlassChrome` alone, with no fade and no rim
  (#2569 ▸ amendment; `PanelGlassTests`, `PanelGroundTests`). A
  further fallback wearing a colour argues its own entry in
  `docs/design-decisions.md`; no scan holds a second reader of
  `PanelGround.frost` in this tree, so that half is review's.
- **Glass here carries a Fill only by ruling, and only as the
  `tint` parameter's `GlassPaint`** — minted by `GlassTint.paint`
  alone, nil for an untinted surface (bars-glass-tint.md ▸ A stored Fill
  becomes a colour on glass in ONE place). The ruled surfaces are
  KiwiHub and the cue plates while Core's pure
  `KiwiShelf.panelGround(glassDrawn:reduceTransparency:)` answers
  `.glass` (#2569), drawn
  through the one `panelGlassChrome`, which picks the Fill, the
  variant, the inks and KiwiHub's paint from `PanelGlass`'s ground
  under the live Reduce transparency (`PanelGlassTests`), each
  plate on an `ActiveGlassPanel` whose rim is glass's alone
  (#2569; input-and-animation-space-motion.md for Core's plates); otherwise
  they hand `tint` nil,
  as does every surface no ruling names. Never reach for
  `Glass.tint(_:)`: it is a **dimmer** — measured 2026-09-07, a
  neutral tint took a plate from luminance 144 to 134 with chroma
  rising, which is what AppKit's `tintColor` does ▸ #390 — so it
  neither lightens a plate nor colours it. A further tinted
  surface argues its own entry in `docs/design-decisions.md` (▸
  the shortcuts panel carries the ruling and its amendment).
- **The variant is a legibility decision, per surface**, and so
  is the fallback: both are required parameters, never
  defaulted, so the compiler holds that every call names them.
  Glass carrying text on bare glass draws `.regular` (the boot
  notice, and KiwiHub and the cue plates while they wear no Fill), a
  surface with nothing to read may take `.clear` (the dragged
  slider knob, #1527), and glass carrying a Fill draws `.clear` —
  the bars, and KiwiHub and the cue plates while they wear it,
  whose variant `PanelGlass` derives from it (#2569,
  `PanelGlassTests`). How the two variants differ per toolkit and
  macOS is measured in `docs/design-decisions.md` ▸ the shortcuts
  panel, never restated here. Moving either is a device sitting,
  not a tidy-up; `GlassChromeSeamTests` holds that both
  parameters reach the branch.
- **A tinted panel's text takes the hierarchical styles `panelGlassChrome`
  sets, never an ink by name.** While the panel wears the Fill, on
  glass or over its material (`PanelGlass.shelf`), it sets
  `KiwiShelf.panelInk(increaseContrast:)` as the `.primary` / `.secondary` /
  `.tertiary` styles beneath the glass, and the reading floor is measured on
  exactly those (`GlassPaintTests`). So content inside KiwiHub or a cue plate
  writes `.primary` / `.secondary` / `.tertiary`; a `SettingsTheme` ink or a
  system label colour spelled there draws the untinted panel's ink on the
  user's Fill, unmeasured. These inks are the look's hex, not
  `SettingsTheme`'s — the ground beneath them is the user's Fill, which the
  theme cannot know — so they are this section's exception to *Colour*'s
  first bullet, and only while the panel wears the Fill. A selected or
  hovered item takes `KiwiHubPaint` from the environment instead
  (`kiwiHubRowInk`): untinted, its theme tokens, which
  `SettingsThemeContrastTests` measures; tinted, the shelf's highlight, whose
  ink `PanelHighlightTests` measures, and hover pair, held to the reading
  floor by `GlassPaintTests` ▸ `hubInksHoldTheFloor` (`PanelGlassTests` ▸
  `rowsReadThePaint`). **A selection or hover fill there draws through
  `KiwiHubPaint.fill`** (#2721), along the panel's axis to the share
  `KiwiShelf.highlightFadeShare` solves for its own ink and for a
  filled row's hover lift, which the paint reads from the shelf
  (`HighlightFadeContrastTests`, `KiwiHubPaintFadeTests`); a ground
  drawn over a fade fill joins that solver, since the one share fades
  every fill (#3264); the scope
  switch, rows, chips and tiles take it, and a button chip on a
  `PanelGlass` surface draws through `ChipFace`, which fades it, never
  a style of its own (#2725). A divider in KiwiHub or a cue plate is a
  `PanelDivider`, which draws the paint's hairline tinted and the system
  separator untinted, never a bare `Divider()` (#2596,
  `KiwiHubDividerTests`, which scans `Jump/` and `CuePlate/`;
  `PanelDividerContrastTests`).
- **A panel held open over the settings draws them live**
  (#2604). KiwiHub reads its glass, Fill and tiles from its
  model's `settings`, which `AppDelegate.settingsReadersChanged`
  refreshes off Core's one `onSettingsChange`; a further surface
  that stays up over `TilingSettings` joins that fan-out rather
  than drawing a copy taken when it opened, and never assigns the
  hook a second time (`JumpPanelLiveSettingsTests` ▸
  `hookIsWiredOnce`). A cue plate is up for a moment and keeps
  the settings it was shown with.
- **A surface states its `.tint` BELOW its glass**, so the
  ground is not inside the tinted environment. Otherwise
  "untinted" rests on `glassEffect` not reading the environment's
  `.tint`, which nobody has measured, and no guard in this tree
  can see it either way.
- **Reduce transparency takes the OFF branch, read LIVE from
  the environment, in the one `GlassChrome` modifier** (#1374).
  The modifier `glassChrome(in:)` applies hands `glassGround`
  `enabled && !reduceTransparency`, so the setting lands on the
  caller's `fallback`, the same one its off state and the pre-26
  branch draw — measured opaque under the setting, 2026-09-13 —
  and the stored `liquid_glass` value is untouched. A panel
  wearing the Fill paints it at full alpha there, asked of
  `PanelGlass.ground(reduceTransparency:)` (`PanelGlassTests` ▸
  `reduceTransparencyMovesTheFill`). The glass
  BRANCH has that one gate; the Liquid Glass row reads the same
  value only to grey with its reason (#1418,
  `GreyOutParityTests`, `GreyOutAnchorTests`), a further reader
  of `accessibilityReduceTransparency` joins
  `ReduceTransparencySeamTests`' allowed map with its reason,
  and a second gate on the branch cannot. The bars' half is
  bars-glass-gate.md's, at `LiquidGlassGate`.
- **A hosted Core overlay view is an engine picture, not
  chrome** (#1645): a preview may host one — glass and tint
  included — rather than re-draw it, and the host draws no shape
  of its own over the marker. Which hosted views may carry glass
  is `HostedEnginePictureTests`' register, keyed by the view's
  name, since the SwiftUI scan above cannot see inside one.

## The Reduce Motion gate

**Every animation started under `Sources/KiwiDesk` names its
Reduce Motion gate IN ITS ARGUMENT** — `reduceMotion ? nil : x`,
or a binding that makes that choice — on both ways in: the
imperative `withAnimation`, and the `.animation(_:value:)`
modifier, whose animation is the FIRST argument (the value it
keys on is the second and gates nothing). One canonical form,
because the alternative spelling cannot be guarded: recognising
`if reduceMotion { … } else { withAnimation … }` needs a
proximity window, and a window wide enough to span the `else` is
also satisfied by an unrelated mention of the word — a function's
own `reduceMotion:` parameter was enough to make every ungated
call inside it unprovable (guard-prover, #989). The three sites
that used it were normalized. A model has no environment to
read, so it takes `reduceMotion` as a parameter from its caller
(`setAutoStart`) and names it at the call.

**Outside the Settings window the gate reads KiwiDesk's Reduce
Motion, never macOS's alone** (#3252): a view takes
`\.kiwiDeskReduceMotion` or its model's value, which its host reads
from `ReduceMotion.isOn` once at show and hands to the order-out as
well, so a fade and its order-out never disagree. Only a view the
Settings window alone mounts reads `\.accessibilityReduceMotion`;
a Settings-tree view mounted elsewhere too (a picker in KiwiHub, a
strip in the tour) reads `\.kiwiDeskReduceMotion`, which
`SettingsView` writes from macOS's setting
(`ReduceMotionHomeTests` ▸ `guiReadsTheHome`, `hostsAreWired`;
`ReduceMotionReachTests` ▸ `readersStayInSettings`). A new hosting
root states how it hands the value in `ReduceMotionReachTests` ▸
`hostsAreRegistered`, and one that writes it joins `hostsAreWired`. `docs/design-decisions.md` ▸ *Off reaches
every surface KiwiDesk draws on the desk* carries why.

**And `withAnimation { … }` — no parens — is the shape that
hides.** Swift defaults the animation, so that spelling is an
ungated call a paren-only needle cannot see AT ALL; one shipped
in `ShortcutsSection` and left that whole file unscanned until
the prover found it. The guard matches both spellings and
rejects the argument-less one outright.

The gate drops the MOTION, never the affordance: a caption still
appears and leaves, rows still land in their new order, a scroll
still reaches its target — arriving rather than travelling. The
user-facing statement of that split is `docs/ui-patterns.md` ▸
Interaction states.

**Half the invariant is no invariant**, which is what watching
one spelling cost: #989 gated and guarded every `withAnimation`,
and pointing the same needle at `.animation(` immediately
surfaced 44 ungated sites beside them — the layout schematics'
shared `LayoutSchematic.damping`, and six sites elsewhere
(#1069). A guard green on one spelling reads as
"every animation is gated", which is why the suite's
`entryPoints` is the census of the spellings that START motion,
and **a new spelling joins it in the change that introduces it**.
That obligation is held rather than asked for, as far as a
list can hold it: the spellings nothing scans —
`ReduceMotionCensusTests`' `uncensusedCalls` and
`uncensusedTypes` are the register — are pinned at zero
occurrences, so the first one to arrive reds and its author
gates it and moves the needle across, narrows the needle, or
rules the site in that suite's `ruled` map. What the author
must not do is drop the entry, which un-watches the
motion-starting use along with whatever fired. Both clauses
match through the one whitespace-tolerant walk rather than a
substring test: narrowing a needle to `symbolEffect(` to stop a
disabling spelling firing re-opens the fail-open the walk
exists for, since `.symbolEffect (…)` compiles (guard-prover).
Left to a sentence it would have gone the way of the first
census: one `.transaction { $0.animation = … }` in the
schematics' shared host re-animates every one of them for a
Reduce Motion user, and their own gated chains cover named
values only, so nothing downstream stops it.

**The obligation is `Sources/KiwiDesk`'s**, and a green guard
says that tree honours the setting rather than that the app
does. `Sources/KiwiDeskCore` draws the bars and the border cues
through AppKit and Core Animation, outside this guard's reach,
so **a Core animation is gated at its own site or it is
ungated** — nothing there is covered by being in a tree that
has a guard. An AppKit frame write carries no animation
argument to name a gate in, so Core cannot take the per-call
shape below; the bars take the other one tests.md sanctions —
one home, gated there, routed through by
`BarMotionSeamTests` ([bars-motion.md](bars-motion.md), #1078). The border
cues are the half no guard reaches, so an obligation is all
there is — and it is stated in the file that loads where it
binds, [borders.md](borders.md) ▸ a cue's animation names its
Reduce Motion read at its site, rather than here, where nobody
editing an overlay would meet it.

**A shared animation constant stays a plain VALUE; the gate is
spelled at each reader.** Sharing the TUNING is fine — as a
constant (`LayoutSchematic.damping`) or as a plain value
carried through an environment key (`\.schematicRestage`,
whose default is that constant) — but folding the ternary into
the shared accessor puts the gate one indirection past what a
source scan can follow: deleting it there ungates the lot in
one line while every call-site
binding still mentions `reduceMotion`, and the guard stays green
(guard-prover, #1069). So each reader must spell the ternary in its
own binding — `reduceMotion ? nil : restage` in a schematic's
`damping`. That is duplication the guard can SEE, which
beats an abstraction it cannot — the same trade #989 made in
rejecting the `if reduceMotion { … } else { … }` spelling. A
tuning carried through the environment takes a registered
writer as well, since an ancestor writing it re-paces every
reader beneath: `LayoutStoryWiringTests` ▸
`restageComesFromThePlayer` is the one copy of who may. A
model, having no environment, is the one caller that reaches the
flag through a parameter instead.

**A Core Animation step in this tree takes `reduceMotion` as a
parameter and lands at its end at once under it**, the gate
spelled at each call, since a layer animation has no argument a
`withAnimation`-style gate could name. Its spellings are ruled in
`ReduceMotionCensusTests` ▸ `ruled`, citing the test that pins the
gate (`LookPickerDropTests` ▸ `gatedStepsLand`, #3700).
Reach for one where a SwiftUI motion over a full-screen surface
measures as dropping frames: the look picker's SwiftUI drop lost
about every other frame at 120 Hz, a second `NSHostingView` for it
did not help, and the same drop in layers lost almost none
(device, 2026-11-27; the numbers are on #3700).

`ReduceMotionGateTests` holds it **per call, never per file**:
one gated call and one ungated call in the same file is exactly
what a whole-file needle passes, and five sites shipped ungated
at once because nothing watched them (#989). Its `allowed` map
is the one copy of who may skip the gate, and it is empty by
design — an entry there is a ruling that some motion must run
even for a user who asked for less. An activity indicator is
the case that looks like one and is NOT — `WaitingDot`'s own
doc comment rules what that mark keeps and what it drops, and
`OnboardingProgressRow` never had a claim, the pips it fills
being a static state it draws either way.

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
`longSwipesTakesTheRowColumns`). **A setting row
wears the one setting glyph, `ShortcutSettingRow.settingGlyph`, in
the key rows' ink, never a topic glyph of its own**
(`ShortcutSettingRowSeamTests` ▸ `settingRowWearsTheGlyph`).
**A Shortcuts row that mounts a `KeyRecorderField` lays out
through `ShortcutKeyRow`**, so a refused chord's Steal / Go to
sits under the row, across its width, and the title stays beside
the well; a
title with lines under it aligns through `.shortcutLineTitle()`,
and a new mount joins `ShortcutKeyRowSeamTests`' register with
its host (#3258; `ShortcutKeyRowSeamTests` ▸ `registerIsComplete`,
`rowsTakeTheDoor`). The line draws the field's re-checked offer
(#34), never the one stored at the refusal
(`ShortcutKeyRowOfferTests` ▸ `stealFollowsTheHolder`). **A
recorder's lasting captions go to its row through
`\.recorderCaptionSlot`, never into its trailing column**, where
a long one widens the column into the row's label (#3553): a new
line is a `RecorderCaption` case drawn by `RecorderCaptionLines`,
and a row mounting a `GestureChordRecorder` sets the slot and
draws the lines at `GestureListRow.textIndent`
(`RecorderCaptionSlotTests` ▸ `recordersPublish`, `hostsDraw`,
`gestureMountsAreHosts`). In a key
sequence line the pill's title is the one part that gives way: it
truncates at its tail with the full name on hover, while the
chord, the icons, the reach column and the remove keep their size;
a new container on that line joins `KeySequenceIndentTests` ▸
`titleGivesWay` (#3425).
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
`controllerPassesTheRepeat`); the argument is
`docs/design-decisions.md` ▸ *A KiwiHub list wraps on a fresh
press and stops on a held key*.

**Under a query a KiwiHub side's keys land only where the side
does not dim** (#3135, #2309, #3624): a step filters on the one
predicate the side dims by, and a step from a dimmed selection
lands on the nearest undimmed item in its direction, wrapping
through `JumpList.stepped` (`DesktopsSearchTests` ▸ `matchOnly`,
`DesktopsSearchSettleTests` ▸ `offStopSteps`). Each side rules its
own click: the strip and the View side refuse a dimmed item, and
the Desktops side takes one, a click there being an act on a place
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

## The palette and look libraries are Core's (#2875, #2952)

**A `Sources/KiwiDesk` file reads and writes palettes and looks
through `KiwiCore`'s doors (`KiwiCore+Palettes.swift`,
`KiwiCore+Looks.swift`) and never holds a `PaletteStore` or a
`LookStore`, under any name**, so an alias cannot write past a
door; a read the GUI needs joins those doors
(`PaletteDoorSeamTests`, `LookDoorSeamTests`, whose `readOnly`
list names the two store spellings that hold no store). **Whether
a typed palette or look name may be saved or renamed is asked of
the one `paletteNameVerdict` / `lookNameVerdict`**, which the write
doors refuse through, never a combination of reads beside it
(#2953, `LibraryNameVerdictTests`; the buttons' asks,
`PaletteDoorSeamTests` ▸ `actionsTakeTheDoors` and
`LookDoorSeamTests` ▸ `buttonsAskTheVerdict`).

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
⌘Q, ⌘H and ⌘W are the one exception: read a ⌘ still held from the
opener as held, and any other stale modifier as let go (#3951,
`JumpActKeyTests` ▸ `heldFromTheOpener`). A new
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
the key is in `JumpKey.picks`, is Esc or is a built-in ← →, the footer's
`now`, ⌃ counted, otherwise; both sets come from one
`noteModifiers` call, and every footer mount passes both
(`JumpFooterReadingTests` ▸ `readsAsThePanel`, `mountsPassBoth`).
**The side switch is the last hint on every side**, lit wherever
`JumpKey` reads Tab as a side step, so a hint added after it takes
its light. A line fits on every state in
`JumpFooter.fittingStates`, a state the model can reach joining it
(`JumpFooterReadingTests` ▸ `modelStatesAreFitted`), and the
Windows line sheds by `JumpFooterSlot.Role`, never by position
(`JumpFooterLitTests`). **Under ⌘ alone, Windows and an opened
Desktops Space draw `JumpFooter.commandLine` instead: light a hint
for ⌘Q, ⌘H or ⌘W where Core's `jumpActRefusal` lets it act, and
keep the line fitting in every shipped language** (#3951,
`JumpFooterActTests` ▸ `lighting`, `fits`). The argument is
`docs/design-decisions.md` ▸ *The footer lights one hint*, as
amended by #3667, and the opener latch's #3677 amendment.

## A sideways strip fades, follows and keeps its scroller (#2901)

**A Settings strip that scrolls sideways is a `SidewaysStrip` handed
a `StripRun`, and one that takes keyboard focus hands it the focused
item as a `StripFollow`** — the bars' own arithmetic, never a fade or
a follow of its own (#2987, `SidewaysStripTests`, whose `allowed` map
is the one copy of who may hold a sideways scroll view). A bare
`scrollTo` stops the item at the viewport's edge, which is where the
fade draws. The container owns the scroll, so a tick never
re-evaluates the host. A strip whose items vary in width builds
its run from the sizes they report through `onGeometryChange` into
the one `StripRun.measured`, which takes a followed run's lengths
bare and its depth their drawn height (#3263, #2990,
`SidewaysStripMeasuredTests`, which lists every measured strip) —
`LayerStripEditor`'s chips and the Spaces preview's
`SpacePreviewChipRow` are the worked cases. The first-launch tour's
rows are outside this paragraph: scroller only, centring the
applied tile themselves.

**A strip that scrolls sideways in Settings or the first-launch tour
keeps the platform's scroller**, which a mouse user drags to reach
what the strip cuts (#2901 ▸ Ruling, whose text names Settings; the
tour follows it for the same reach). Never hide it by argument, and a
hide above a strip names `axes: .vertical` alone, since Apple documents
the modifier as reaching nested scroll views (not measured here;
`StripScrollerTests`). The scroller gives reach and, on a
`SidewaysStrip`, the fade stays the cue: under *Automatically* a
trackpad shows the scroller only during a gesture
(`docs/design-decisions.md` ▸ The platform's own indicator does not
work), so a tour row cut at its edge is the only cue there.

**A vertical scroller hidden by ruling spells
`.scrollIndicators(.never, …)` or `showsIndicators: false`, never
`.hidden`**: measured on macOS 27.2, 2026-11-17, `.hidden` keeps an
AppKit scroller while a mouse is connected (#3413,
`ShortcutsPanelScrollTests` ▸ `hiddenIsHeld`, whose `allowed` map
is the one copy of the `.hidden` sites left).

**A page whose fixed control swaps the content below it in place
lays out at one width whether that content scrolls or fits**: its
vertical `ScrollView` takes `legacyScrollerGutter` and its content
the bound it writes, so a legacy scroller's width is held on a
segment that fits and the columns hold still across segments
(#3491, `ShortcutKeyColumnTests`); the bound follows a resize a
layout pass late, which is accepted. A page reached only by
navigation takes none. In Settings and the tour the scroller style
is read only through `ScrollerStyleWatch` (`StripScrollerTests` ▸
`clearanceHome`).

**A strip's content in those two trees clears an overlay scroller
through the one `StripScrollerRoom`, inside the `ScrollView`**, handed
that strip's content width and viewport (`StripScrollerTests` ▸
`clearance`, `clearanceHome`), a room it must always keep passed as
its `floor` (#3042), never a bottom padding of its own
beside it, which review holds in Settings since those needles do not
see one there, and `StripScrollerTests` holds in the tour's rows. A
new sideways strip in the tour joins that suite's `tourHolders`. As
measured on macOS 27, 2026-11-05, an overlay scroller draws over the content's bottom edge, a legacy one grows the scroll
view by its own height, and a strip that fits hides either. A macOS
release re-measures `overlayHeight`.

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
its `SideNarrowing`, never a sidedness comparison of the GUI's own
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

## A screen is named through one door (#3502)

**Copy that names a connected screen takes
`ScreenLabel.displayName`, `SettingsModel.screenLabel(_:)` or
`ScreenLabel.named(_:at:)`, never a `Display`'s `name`**, so a twin
reads by its position ("Twin (left)") wherever it is named. A stored
value and an identity readout (Settings ▸ Screens' fingerprint row)
keep macOS's name. A surface that holds only a stored name or
fingerprint words it through `SettingsModel.screenWords(where:)`,
which names a screen only where exactly one connected screen
matches. `TwinScreenWordsTests` and `JumpRowScreenTests` hold the
surfaces this was written over; a new surface is review's. **Copy
that names a screen's area takes `SettingsModel.areaName(_:on:)`**,
a stored screen or area key takes `SettingsModel.perScreenName(key:)`,
and a surface with no model `perScreenName(screen:key:splits:area:)`
— its stored name, else its stored split's position — never "Area
n" of its own (#3612; `PerScreenAreaNameTests` holds the picker, a
new surface is review's). A split pane's own name line, inside a
card whose band names the screen, takes the bare
`SettingsModel.areaLabel(_:on:)` that `areaName` builds on, and the
pane's label and hover keep `areaName` (#3697,
`ScreenAreaNameTests`).

## SwiftUI traps

- **Every child of a `ViewThatFits` carries an id distinct from its
  siblings'**, so candidates built from more than one `ForEach`
  come from one list with one id space, or SwiftUI stops the
  process ("child view IDs must be unique", #3271). A new fit
  ladder with more than one candidate list takes a hosting-view
  render test, as the Windows footer's does
  (`JumpFooterRenderTests` ▸ `windowsFooterLaysOut`).
- **A field that keeps its typing local commits through the one
  `commitsOnSave`** (#2584) — Return, losing focus, and a commit
  request, which `commitFocusedField()` posts and the focused field
  answers before the post returns; a field with a focus state and
  a text field that commits only through its own confirm is named
  in that census's exemptions. A reader of the draft that a value
  still being typed must reach — a Save, the quit and close gates,
  the discard gate, a copy to the sync folder — asks for the commit
  first, and the request goes out once per chain of calls, so a gate
  and the leave it calls may both ask (`CommitsOnSaveOnceTests`).
  ⌘S lives on the Settings root, mounted
  and enabled whatever the draft, since a typed value can be the
  one edit (`CommitsOnSaveCensusTests`, `SaveCommitsFocusedFieldTests`).
- **Such a field takes an outside change of its value through
  `FieldBuffer.follows`, never a bare `!focused`** (#3098): a
  focused buffer still showing what it last took follows, or a
  live change stays hidden and the blur writes the old value back
  (`FieldBufferTests` ▸ `sitesReadTheVerdict`, a sweep).
- **An `NSViewRepresentable` hosting editable AppKit text writes
  SwiftUI's value into the view only through a check that drops
  the view's own late echoes, and keeps the selection when it
  writes** (#2768). An update can carry a body some keystrokes
  behind the view's own typing (measured in the Lua binding
  editor popover, 2026-10-29); a bare `string =` then moves the
  caret and scrambles fast input. The representable also hands
  its coordinator the current binding on every update
  (`LuaSourceEditorCaretTests`).
- **A row drawn `.equatable()` so a draft write can skip it
  observes nothing, and its body draws only the value it compares**
  (#2783): read what the body draws once, at init, into one
  synthesized-`Equatable` value. A `Binding` it holds stays boxed out
  of SwiftUI's sight, and it must find its rows when called, since a
  skipped render keeps the last binding that drew
  (`NavRowRenderSeamTests`, `NavRowEqualityTests`).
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
- **A text view that offers search takes ⌘F itself, never
  through a main-menu Find item** (#3286): a Find item would
  join the chords a key panel hands to the main menu. The view
  answers ⌘F, ⌘G and ⇧⌘G with its find bar's own actions, as
  `LicenseTextFinding` does (`LicenseSheetTests`).
- **Cursor changes use `NSCursor.set()`, never push/pop.** A view
  removed under the pointer (a link that deletes itself, a row
  rebuilt by rename) never delivers the balancing
  `onHover(false)`, and hover interleaved with a drag gesture pops
  the wrong entry — a cursor stack cannot balance. Bit the spaces
  drag handle and the link-hover modifier.
- **Keep `body` a shallow container.** A long modifier chain with
  conditional `background` / `overlay` closures, or
  `+`-concatenated string literals inside one `body` expression,
  can exceed the type-checker's budget — and the failure is
  machine-dependent: it compiles locally but dies on the slower CI
  runner ("unable to type-check this expression in reasonable
  time"), so the local verify gate does not catch it. Extract
  chained subviews into private computed properties / funcs and
  hoist concatenated strings into constants. Bit
  `KeyRecorderField`.
- **An `NSAlert` whose Cancel is the default runs through
  `CancelDefault`** (#2826), never a hand-moved Return: NSAlert
  gives Escape to Cancel through that button's key equivalent, so
  `cancel.keyEquivalent = "\r"` silently takes Escape away
  (measured 2026-10-31). The door moves Return and watches Escape
  for the alert's life, as a sheet or app-modal
  (`CancelDefaultTests` ▸ `noHandSpelledDefault`,
  `sitesTakeTheDoor`).
- A view `.disabled()` on a `.menu` `Picker` is **unreliable** —
  it blocks selection but won't grey. Never make it the sole gate
  on a side effect; guard the setter too, and grey the picker
  rather than the row so a `?` affordance stays live.
- **An `NSMenu` that greys a row for a reason of its own turns
  auto-enabling off, and then every row states `isEnabled`.**
  AppKit re-enables at display time any item whose target
  responds to its action (observed on macOS 26.6.1,
  2026-08-12), so a row that WORKS cannot be dimmed while
  `autoenablesItems` is on — which is what the quick menu
  needs during boot (#802) and what a Space chip's Layout menu
  needs for its Keep row (#68, #1518). The cost is the other half
  of the switch: a nil-action row is no longer disabled for free,
  so an unstated `isEnabled` ships an enabled-looking context
  line — and a **submenu parent** is one of those rows, its nil
  action being what opens the child.
  **The flag is per `NSMenu` and does not inherit**, so a builder
  that nests menus turns it off on every one it constructs, not
  only the outermost: a nested menu left on auto-enabling
  re-enables at display time exactly the rows the switch was
  thrown to keep dim. `QuickMenuBootRowTests` holds the quick
  menu's rows and `BarMenuTests` ▸ `menuShape` the bar menus'
  flag at every level; `LayoutMenuEnablementScanTests` pairs each
  constructed row in a `QuickMenuBuilders.checked` file to its
  own `isEnabled` statement (never a per-file total, which a
  `guard-prover` round forged) and derives the flag count from
  the `NSMenu()` count, so a nested menu there that skipped it
  reds.
- **A borderless `Menu`'s title must fit before AppKit draws it.**
  AppKit draws that title itself, in the control font, and ignores
  a SwiftUI `.frame`, `.truncationMode` or `.font` on the label
  (rendered 2026-11-17, #3415). A title that must fit a width
  arrives pre-fitted, measured in the drawn font, as the App Rules
  scope cell's does (`AppRuleScopeFit`; `AppRuleScopeCellTests` ▸
  `measuresTheDrawnFont`); a truncation modifier on such a label
  is dead code.
- **Modifiers on a bare `ForEach` apply PER CHILD, never to the
  run.** A container that hands a `ForEach` straight to its
  chrome (a background well, padding, a border) stamps that
  chrome onto every child — the Motion drawer shipped every
  toggle, a caption and a lone divider each in its own sunken
  well. Wrap the content in a `VStack` (or another single view)
  before applying the chrome; `SettingsDisclosure`'s interior
  states the mechanism at the seam.

## The CLI's local verbs (#1685)

**A verb the CLI answers without the app joins `CLIRoute` and
owes no API record** — a record is for a command the socket or
Lua dispatches (core-boundaries.md). `runCLI` switches on the
route and shell completion reads it, so a local verb is never an
`if` ahead of that switch, and it never takes a spelling a socket
command has, save the ruled `help` (`CLIRouteTests`,
`CLIHelpSeamTests`).

**A CLI path that outlives its reader ignores SIGPIPE at an
entry no test calls, and writes only with a throwing write**
(#2852, #2870). The disposition is process-wide and the test
targets share one process, so an ignore in a function a suite
drives — `runCLI`, `CLIEventStream.subscribe` — would hold for the
rest of the run and blind every guard that needs a real SIGPIPE;
the ignores sit in `CLIWatch.run`, `MCPServer.run` and
`runSocketCommand`'s subscribe branch (`CLIBrokenPipeTests`). Once
SIGPIPE is ignored a non-throwing `FileHandle.write(_:)` to a
closed pipe raises an exception instead, so such a path writes
with `write(contentsOf:)`. A socket the CLI opens fails a send to
a gone app through `SocketClient`'s `SO_NOSIGPIPE`
(`SocketClientBrokenPipeTests`).

**`preview` renders the look tile's `LookPlate` headless**
(#1740): keep that view and what it draws free of `NSApp`, an
environment object and a live model, or the gallery's previews
stop (`CLIPreviewTests`). Its App Bar art reads `AppIconCache`
and `AppFont`, which therefore stay free of the same. Its verb, usage line and PNG size are
read by the KiwiDesk-Looks CI, so a change there moves that repo
in step (`CLIPreviewContractTests`).

**`look-schema`'s verb, usage line and output keys are read by
the KiwiDesk-Looks schema sync** (#3892): it probes the usage
line to tell a build that has the verb and merges the output into
its `schema/keys.json`, so a change to the verb, a top-level key
or a rule's spelling moves that repo in step
(`LookSchemaContractTests`). Derive each style rule from the
constant its setter clamps or parses with, never a literal
(`LookSchemaTests`).

## Strings

- **A shortcut row's title is a verb phrase saying what pressing
  it does: "Show ‹panel name›" for a panel, using the panel's
  VoiceOver name; "Open" for a window** (#2245,
  `JumpSideNameTests`, `ShortcutsPanelNounTests`), save the window
  switcher's last-app opener, "Show recent apps", named for the app
  strip it lands on (#4097), a further one being a ruling of its
  own. The pairing of a row with its panel's name
  is [config-vocabulary.md](config-vocabulary.md)'s ▸ shortcuts
  panel. Renaming a row leaves the verb INSIDE its panel ("Jump")
  alone.
- **A surface narrating the boot count reads
  `BootCountText.line(for:)`**, the one author of that sentence
  (#1715). Every surface naming the count says it word for word,
  the quick menu's count row included (#2874), so a reader of
  two never meets two numbers; a surface writing its own "N of
  M" is the drift the owner's wording pick closed.
  `WhatsNewRelaunchTests` ▸ `grantReadsTheOneAuthor` holds the
  grant screen, the narration and the quick menu; a new surface
  is review's.

Nearly every `L()` call site in the repo is in this tree, so the
authoring rules apply here even though the catalogs live in Core:

- Every user-facing string goes through `L("key", "English")`
  (issue #9). English is the source of truth, inlined at the call
  site.
- **The AI page's setup prompt is not this carve-out** — it is
  never drawn, only copied for an AI app's model, and is ruled
  in [localization.md](localization.md) ▸ Call sites.
- **One carve-out, and it is CLOSED: the four modifier
  abbreviations the tour draws.** `OnboardingModifierNames` draws
  `ctrl` / `opt` / `shift` / `cmd` under `⌃ ⌥ ⇧ ⌘` with no catalog
  keys at all. Treat that list as exhaustive — **a new verbatim
  user-facing string is a ruling, not a judgement an author makes
  at the call site**, and there is no test to apply: the obvious
  one is false. (An earlier draft of this bullet offered
  "is the token the same in every catalog, checkable against
  `key_recorder.help_press`" — and that key, which carries each
  locale's FULL modifier names, is translated in `es`, `it` and
  `pt-BR` ("Opción", "Controllo", "Comando"). The check returns
  *this is narration, it takes a key*, which is the opposite of
  what it was written to establish.)
  So the honest scope, stated rather than derived: the four are
  drawn verbatim because an abbreviation of a modifier reads
  alike across the languages KiwiDesk ships, and in the three
  catalogs that DO localize the full name the app therefore names
  one key two ways — the tour's `opt` against the editor's
  "Opción". That split is known and accepted, not overlooked.
  The argument is `docs/design-decisions.md` ▸ the tour teaches
  the tier; the translator-facing half is `docs/translating.md`.
- A value interpolated into a sentence (a name, a count) MUST use
  the `L(key, english, args...)` overload with **positional**
  `%1$@` / `%1$d` specifiers — never `+`-concatenated fragments.
  A translation cannot reorder pieces stitched together in Swift,
  and many languages need to.
- **That holds when the pieces are sibling VIEWS, not just
  string fragments.** `HStack { Text(prose); <the value> }` is
  the same defect with a layout container doing the stitching:
  the value can only ever land at one end, so every key must be
  authored dangling, and a translation still cannot move it.
  Nothing catches this — `extract-keys` sees one well-formed
  key, the specifier-drift and content guards see nothing wrong
  with it, and it reads as ordinary SwiftUI. It shipped for four
  cross-reference captions until `CrossReferenceRow` was made to
  render its link AT a positional specifier, by which point
  `ja`, `ko`, `zh-Hans`, `zh-Hant` and `ru` had each ended their
  translation on a colon or a bare preposition, having no way to
  write a sentence. So: a value that belongs INSIDE a sentence
  is interpolated into it, whatever kind of thing renders it.
  `CrossReferenceRowSlotTests` holds the cross-reference family;
  a second family of stitched sentence owes its own guard, since
  that one is scoped to `CrossReferenceRow(` call sites.
- Replacing a SwiftUI control with an AppKit one **re-earns what
  the control gave away free** — focus, keyboard activation,
  VoiceOver, and `isEnabled`, which `.disabled()` sets in the
  environment and which no `NSView` inside an
  `NSViewRepresentable` reads on its own. `LinkedCaption` and
  `LinkedCaptionHitTests` are the worked example, and the first
  cut of it shipped none of the four.
- A frame interpolating a **count** is authored so nothing has
  to agree with it — put the number last behind a label ("Keys
  taken: %1$d"), in the English too. The argument, and what the
  app's two-form picking can and cannot express, is
  [localization.md](localization.md) ▸ a frame interpolating a
  COUNT; it is repeated here because that file never loads while
  you are authoring a call site in this tree.
- **A sentence that names another control INTERPOLATES that
  control's label key; it never spells the label out** (#818,
  `InterpolatedLabelTests`). Repeated here for the same reason
  as the bullet above — the obligation binds the English author,
  and every call site in this class is in this tree. Quoting is
  a hand-kept mirror across ten catalogs with nothing checking
  it, and it had already drifted in five of them: `es` named the
  boxed style "En casillas" against a picker reading "En caja",
  `it` a colour row "Elemento sotto il puntatore" against a row
  reading "Elemento al passaggio mouse". Interpolated, the
  anchor is held by `placeholder_drift` in every locale. Two
  authoring rules fall out. **Spend each specifier once** — the
  drift guard compares a multiset, so a repeated `%1$@` makes a
  stylistic second mention mandatory in every language and fails
  a translation that pronominalises it; carry the second mention
  with a common noun instead. And **do not name a place
  deictically** ("below", "above") unless the thing is on this
  page: `app_bar.icon_source.help` said its colour rows were
  below while they rendered on another page, then Power User
  only.
- **Never hand-edit `Resources/Locales/*.json`.** `en.json` is
  regenerated from real call sites; the other catalogs are
  translation-owned and edited only through `scripts/*-key(s)`.
- A cosmetic English edit (typo, punctuation) keeps translations;
  a **meaning** change runs `scripts/drop-key <key>` in the same
  change set.

The tooling, the content guards and the "Core names, the
GUI narrates" seam (#96) are in
[localization.md](localization.md).

Naming a `KeyBinding` for display has one door; the obligation
and its guard are in [localization.md](localization.md) ▸ *Core
names, the GUI narrates* (#2111).
