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

# GUI: strips of choices and sideways strips

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## A strip of choices, and the line that says what it follows (#4152)

**Build a strip on Bars & Pocket, Gaps & Borders, KiwiVision or
General, or in Layout Defaults, as a `ChoiceStripRow`**, which stacks
from three choices on, and pass
`stacks` for a pair any catalog cannot fit on the label column.
On Bars & Pocket every one passes `AppBarOptions.stripsStack`
(`ChoiceStripFitTests`, `LayoutStripFitTests`,
`DrawnPagesFitTests`). The *Custom…*
popover's unit strip has no label row and stays a
`SegmentedPicker`.

**A row that says what its value follows passes a `FollowStatus` and
never draws a caption or a ↺ of its own**: it keeps the line's height
whatever it says, and its "own" is the stored entry, never a
comparison of values (`FollowStatusTests` ▸ `equalPins`;
`ChoiceStripFitTests` ▸ `statusLinesFit` for the words).

## A sideways strip fades, follows and keeps its scroller (#2901)

**A Settings strip that scrolls sideways is a `SidewaysStrip` handed
a `StripRun`, and one that takes keyboard focus or shows a pick hands
it the item to keep in view as a `StripFollow`**, which it also stands
on when it first draws (`LayoutStripArrivalTests`) — the bars' own arithmetic, never a fade or
a follow of its own (#2987, `SidewaysStripTests`, whose `allowed` map
is the one copy of who may hold a sideways scroll view). A bare
`scrollTo` stops the item at the viewport's edge, which is where the
fade draws. The container owns the scroll, so a tick never
re-evaluates the host. A strip whose items vary in width builds
its run from the sizes they report through `onGeometryChange` into
the one `StripRun.measured`, which takes a followed run's lengths
bare and its depth their drawn height (#3263, #2990,
`SidewaysStripMeasuredTests`, which lists every measured strip) —
`LayerStripEditor`'s chips and KiwiVision's
`KiwiVisionLensStrip` are the worked cases. The first-launch tour's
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
layout pass late, which is accepted. A page that computes a row's
fit from its width takes the modifier too and only computes from the
bound, or its rows overflow beside a legacy scroller (#4152,
`SpaceRowFitTests` ▸ `rowsLeaveTheGutter`). Any other page reached
only by navigation takes none. In Settings and the tour the scroller style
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
