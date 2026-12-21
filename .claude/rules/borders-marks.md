---
paths:
  - "Sources/KiwiDeskCore/Borders/StickyMark*.swift"
  - "Sources/KiwiDeskCore/Borders/StickyStyle*.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Borders/SizeLimit*.swift"
  - "Sources/KiwiDeskCore/Borders/PopRoom*.swift"
  - "Sources/KiwiDeskCore/Borders/SymbolImage*.swift"
  - "Sources/KiwiDeskCore/Borders/PocketMark*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Marks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark.swift"
  - "Sources/KiwiDeskCore/Borders/FloatingStyle*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderManager*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+SizeLimitPill*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfPill*.swift"
---

# Borders: the sticky and overflow marks and the refusal pill

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

## An overflow mark follows its window like the sticky mark (#2235)

The "+n" on a run's edge window is a third overlay family, and
**it rides every channel the sticky mark takes, through the one
door per channel in `KiwiCore+Marks.swift`** — `updateMarks` for a
sync (the settle passes' `reassertOrder` included), `followMarks`
for the tick and the AX echo, `oweMarkOrder` for a carry — plus the
WindowServer bounds and restack through its own `WindowServerWatch`
consumer, its frame decided by `FollowSource` like the sticky
mark's. A channel the sticky mark gains is added through that door,
or as a twin spelling in the same file, or is ruled sticky-only
with its reason; `MarkFamilyParityTests` reads the members off the
source and holds the doors, the ruled single-family syncs and every
other member twinned file by file. **What it draws is derived from
`TilingEngine.runCovers` in the one `overflowMarkSpecs`, synced at
the tail of every `updateBars()`**, since it wears KiwiShelf's look
and the shelf repaints from many sites with no pass, and it stands
down on the stand-down set that same bar pass took, never a second
reading (`OverflowMarkPanelSeamTests`, `OverflowMarkWiringTests`).
Its overlay is keyed by the run END,
never the anchor, so a scroll step re-anchors one panel rather than
minting another. It stays on its window's Desktop, spanning only
while that window is carried — the off-transition's re-home is
`StickyOverlaySpanTests`' needle, its on-screen effect review's —
and its panels order in nowhere in a `makeTestCore` twin
(`ordersPanels`).

## A cue that pops past its resting size takes room for it

**A cue that scales its plate past the resting size hosts the
plate in a room `PopRoom.panelFrame` grows by the peak of the
scales it plays, and pops about the plate's centre through
`PopRoom.transform`** (#2033, the sticky mark's pill after it).
A panel sized exactly to its plate clips the pop at its edge, and
a view's layer keeps AppKit's corner anchor, so an unshifted scale
grows the plate up and to the right. A cue whose plate also
RESIZES while it pops sets the room for the whole resize at once
and animates only the plate inside it: the pop's matrices are
built for one size, and a room animating beside the plate gives
its margin at neither end. `SizeLimitPillPopTests` and
`StickyMarkPopTests` (which reads the transforms the expand
actually added) hold the two cues; a third owes the same clause,
and review is what notices one — no scan finds a new pop. The
principle is the moving ring's room (#1937,
[borders-ring-panel.md](borders-ring-panel.md)) one level
down: a surface that changes size while it moves takes its room
once and moves inside it.

## A refusal pill says at its door whether VoiceOver hears it

**Both `flashRefusalPill` doors take a required `announce:`, and a
pill that speaks does so through the one `BorderManager.announceRefusal`
seam, which both `makeTestCore` twins pin inert** (#2480). A pill is
drawn for the eye alone, so a refusal that is ONLY a pill — the
Hyper key with nothing to do, whose beep it replaced — leaves a
VoiceOver user with nothing; a cue whose cause the GUI already
announces (KiwiVision's reach) passes `false` rather than speaking
twice. The argument is required so every caller writes the choice
down; an announcement posted beside a door, rather than through it,
is review's (`HyperBarePressCueTests`, `RefusalCueSeamTests`).

## A refusal pill wraps before it cuts

**A window's refusal pill wraps at word breaks up to
`SizeLimitPillPlate.maxLines` lines and truncates only past them;
its height is measured by the label's own cell, never a separate
text measure, and its hold grows by a second per extra line**
(owner, 2026-11-08: a Tile refusal on Calculator showed half its
words). A shelf pill keeps one line, because its band is one pill
deep. Setting the label back to one line, or measuring the height
apart from the cell that draws it, cuts the sentence again
(`SizeLimitPillWrapTests`).

## A symbol name reaches AppKit through `SymbolImage` (#3284)

**An AppKit site — in either tree — building an image from a
symbol name it did not spell goes through `SymbolImage.named`**,
since the name may be a `ComposedSymbol` (for example
`StickyStyle.displaySymbolName`), which `NSImage(systemSymbolName:)` answers with nil. A
site taking only names it knows are plain symbols joins
`SymbolNameDoorTests`' `allowed` map with its reason. Where a
composed glyph sits and how its badge draws is
`ComposedSymbol.layout`'s, which the GUI's SwiftUI twin reads too;
the SwiftUI half of the rule is
[gui-shortcuts.md](gui-shortcuts.md)'s.

## A state's colour paints its symbol, never the glass or a disc

**A template symbol's tint is read through `Glyph.symbolHex`,
never `Glyph.color`** (#2671, #2831): the pocket mark's colour is
drawn into its own image, opaque, so it takes no tint, while a
sticky or floating colour inks its symbol through
`StickyMarkPlate.paint`, which draws no disc. The mark's glass
stays untinted (`OverlayGlassTests` ▸ `stickyMarkTogglesGlass`), and
every Space Bar state badge keeps the count badge's own disc, its
symbol in the state colour or the disc's `contrastingGlyph` on
Automatic, in `applyStateBadge` (`PocketMarkColorTests`,
`SpaceBarStateBadgeInkTests`). Draw the on-window pocket in a mark
colour through the one `PocketMark.image(size:hex:)`, which
outlines the pocket in the colour itself, draws the slices with no
outline and inks only the stitch with `contrastingGlyph` (#2704).
The mark draws frosted glass on an `ActiveGlassPanel`, which wears
the key-window rim, and every window mark sits at the one inset
corner, the pocket's included (`StickyMarkCornerTests`); each Space
Bar state badge takes its own corner of the glyph
(`SpaceBarPocketBadgeCornerTests`).
