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
- **A control's BOUND that claims what the engine fits is Core's
  (#1382)**, as a preview claiming engine behaviour asks the
  engine ([gui-pictures.md](gui-pictures.md)). The Windows on screen
  stepper greys ▲ where one more slot would fall under the
  minimum window size; that count is
  `KiwiCore.scrollingColumnCap`, which picks the screen, reads
  its size through the one bounds hook and hands the draft's own
  carve — outer gaps, the bar strip, the resolved gaps and
  orientation — to `TilingSettings.scrollingColumnCap`, because a
  GUI division of `visibleFrame.width` by the minimum drifts from
  the layout on the first gap or bar the card cannot see, and a
  raw `NSScreen` frame is the bounds source neither routing guard
  can see. Every count↔share step the row takes is `ScrollSize`'s
  too, so the GUI carries no rounding policy of its own. A new
  bound of this shape takes a Core door beside it, pinned like
  `ScrollingColumnCapTests` and `ScrollingColumnCapDoorTests`;
  the row names only the space.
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
- **Defer per-control "why" to contextual help** (the planned `?`
  affordance, #94) rather than bloating labels or captions with
  glosses that would later duplicate it. A caption's job is to
  label what's shown, not to teach — with two carve-outs, named
  here so the rules are not read as contradicting:
  `LiveSettingNote` (#3218,
  [gui-census-rows.md](gui-census-rows.md)), and **a schematic's
  caption also carries whatever its one frame cannot denote.**
  That is [gui-pictures.md](gui-pictures.md) ▸ *A schematic draws
  ONE frame*, and it is not licence to gloss: it applies where
  the picture is the explanation and the missing piece is motion,
  not to a row whose control could take a `?` instead.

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
(`PaletteDoorSeamTests`, `LookDoorSeamTests`, each `readOnly`
list naming the store spellings that hold no store). **Whether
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
