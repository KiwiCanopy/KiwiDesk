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
  - "Sources/KiwiDesk/NewScreenSetup/**"
  - "Sources/KiwiDesk/ProfileFailure*.swift"
  - "Sources/KiwiDesk/AppDelegate+Look*.swift"
  - "Sources/KiwiDesk/AppDelegate+OnboardingLooks*.swift"
  - "Sources/KiwiDesk/CLIPreview*.swift"
---

# GUI: the settled Settings conventions

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## A slider edge Core also clamps is derived (#1359)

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
  second wait, or that of a row in no well, in a `NeedsCaption`. A dependent row with a census key
  that takes a well declares its parent as `wellParent`, directly
  after it in its order list, never on a row inside a drawer, whose
  content is one well already; a card drawing from that list groups
  through `SettingWells.groups` (`SettingWellCensusTests`, whose
  `orders` and `handDrawn` lists a new list or a hand-drawn site
  joins). A new well site
  joins `DependentWellWiringTests`, its needle covering the well's
  whole content and its placement, never the head alone (#4214);
  which rows take one is `docs/ui-patterns.md`'s. A literal leading
  padding left in Settings joins `DependentIndentScanTests`'
  register with what it indents instead.
- **A feature you switch on draws as a `BehaviourCard`** (#4152 ▸
  Ruling 9): its checkbox is the card's face, and its options sit
  behind the card's one options row, drawn from the drawer,
  summary and reason its adopter hands it, never a disclosure or a
  `?` of the adopter's own (`BehaviourCardWiringTests`). Hand
  `offReason` exactly while you grey the options and `holdsNothing`
  when the summary reads unset, each from the one value that
  decides it. A new card's switch joins
  `SettingsSearchJoinTests` ▸ `cardSwitches`
  (`BehaviourCardWiringTests` ▸ `everyCardIsRegistered`); which
  features take one is `docs/ui-patterns.md`'s.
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
- **The live preview leads** its editor. The detail panel and
  its floating card retired with nothing in their place (#4152 ▸
  Ruling 5, 2b), so a page that shows a picture puts one of at
  most 96 pt at the head of its card. Draw none larger, save
  Layout Defaults' live preview, and keep that one inside its fold
  (owner, 2026-12-25; `LayoutPreviewFoldTests`). Mount a picture in
  the page's own column, never in a second one beside it.
- **A preview a section's selection steers reads that selection
  on `nav`, and machine state at the preview, once per render** —
  never from an environment the section applies, which a view
  outside the section's subtree cannot see: one preview
  drew every layer at once for as long as it shipped, unable to
  see `\.keybindingLayerName` (#1127). Give the
  selection one coalesced reading on `SettingsNavigation` and
  have every reader take it — a reader spelling the landing
  itself is how the `layoutModeTab` pair came to answer two
  different defaults. Which answer a value takes is decided by
  what it IS: a selection is navigation state and parks on `nav`;
  a live preference read would go stale parked there, so it is
  taken fresh (#798 — the second instance, where the environment
  would have answered the EMPTY default and narrated a dormant
  chord as dead). A per-render read is not the N+1 #1105 bans:
  that rule forbids one read per ROW, and a preview is one
  surface. `ShortcutsLayerPickTests` guards the layer's one
  reading; a further preview taking a section-owned value adds
  its own use sites there, and a guard of its live read.
- **A picture whose object is NOT the draft goes in a sheet, and
  writes nothing** (#859). Choose the container by whose object the
  picture is — draft → the page's own preview, anything the user
  is not editing → a sheet off the thing that names it, save that
  a page with no draft whose rows write at once previews its own
  live values (KiwiVision's Default chip, #2103 — a lens's
  chip is a draft like any other) — and keep the sheet
  read-only, a sheet that grows a commit being a dialog wearing
  the wrong chrome — save Compare and Copy, whose two Keeps run
  through the closures its row hands it (#2324 ruling 14), and
  the sync sheet at Save,
  whose one Save runs through the closure the shell hands it
  (#2450), and the switch-to-Shared prompt, whose answer runs
  through the closure the Shared look row hands it (#2820), and
  Clear History…, whose one clear runs through the closures its card
  hands it (#4167 ▸ Settings; a further one is a ruling too). A read-only sheet also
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
  reason — the Layouts chooser and its live preview stay off
  it, since they restage as feedback on a changing draft. A
  story's phase and pace reach a schematic from the player
  alone: no other `LayoutSchematicView(` call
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
  entry teaches a gesture rather than a rest
  state, so its picture may move while hovered, and never by
  itself: no play on appear, on a click or on a landing (owner,
  #3281). Otherwise it
  rests on its key frame, and always under Reduce Motion, never a
  bundled clip, with the gate named per call
  (`ReduceMotionGateTests`). `GestureAutoplayWiringTests` holds
  hover as the only trigger. An entry's sentence, picture,
  surface and pace live once, on `GestureItem`
  (`MouseTrackpadPageTests` ▸ `entriesAreTheItems`). Whether it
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
  `LiveSettingNote` (#3218,
  [gui-census-rows.md](gui-census-rows.md)), and **a
  schematic's caption also carries whatever its one frame cannot
  denote.** That is the one-frame bullet above, and it is not
  licence to gloss: it applies where the picture is the
  explanation and the
  missing piece is motion, not to a row whose control could take
  a `?` instead.

Shared control conventions (help affordance, control choice, row
tiers) are elaborated in `docs/ui-patterns.md`; the durable
product/UX rulings behind them in `docs/design-decisions.md`.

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

## A Space's settings open under its row (#4152)

**Open and close a Space's settings through
`SettingsModel+OpenSpace`, and keep which one is open on `nav`,
never in a view's `@State`**: Simple's link and a rename both reach
it. `config`'s `didSet` closes a Space that leaves the draft, so a
new way to remove one needs no call of its own; a rename reads
`openSpace` before it changes the list (`OpenSpaceTests`). A row
that opens in place on a scrolling page holds its line through
`OpeningRowScroll`, whose second scroll asks whether the row is
still open (`LuaWellDoorsTests` ▸ `scrollsTwice`).
