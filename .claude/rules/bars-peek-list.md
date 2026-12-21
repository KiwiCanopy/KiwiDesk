---
paths:
  - "Sources/KiwiDeskCore/Bar/BarPeek+Morph.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeek+Menus.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekMorph.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekPanel*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekBody*.swift"
  - "Sources/KiwiDeskCore/Bar/BarPeekContent*.swift"
  - "Sources/KiwiDeskCore/Bar/BarWindowRow.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+OpenList.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceBarClick.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketInside.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+PocketEmpty.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BarPeek.swift"
  - "Sources/KiwiDeskCore/Borders/OverflowMark*.swift"
  - "Sources/KiwiDeskCore/Borders/PocketPlateOverlay.swift"
---

# A list peek: click, keys, rows and check

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Whether a click holds a list open is asked of the one
  `BarPeekSource.clickGrowth`** (#2563, #2571 ▸ Ruling): `.fromPill`
  for the overflow mark, `.outOfItem` for every other list but a
  collapsed chip's, nil for a peek the hover opens — read by the
  peek, the items and the click routing through it or
  `opensOnClick`, and carried by the panel's `Morph.growth`, whose
  one `Morph.continues` answers whether a show redraws the list or
  replaces it — never a second peek, a check of the source's case or
  a reading of which morph reference is set (`BarPeekMorphTests` ▸
  `clickGrowthTable`, `BarPeekGrownPanelTests` ▸
  `kindsReplaceEachOther`, `secondPillTakesOver`,
  `secondItemOpensAfresh`). A shelf item whose source opens on click
  conforms to `BarPeekListAnchor`, or the peek refuses to grow its
  list. Its hover opens
  nothing; a click opens and holds the list, and while it shows no
  other item's hover swaps or closes it (`OverflowMarkClickTests` ▸
  `hoverOpensNothing`, `otherHoverLeavesIt`; `BarPeekActionTests` ▸
  `listHoverOpensNothing`). Its item's click closes it, save the
  second press of the double-click that opened it, through the one
  `BarPeek.clicked` (`BarPeekActionTests` ▸ `clickShowsAtOnce`,
  `doubleClickKeepsTheList`). Its item draws the open state through
  `BarPeek.holdsOpen`, told through `BarPeekListAnchor` only once
  the peek's transition has settled, since telling it re-reads the
  pointer: it stays lit and a `+n` keeps its number
  (`SpaceBarOpenListTests`, `AppBarGroupClickTests` ▸
  `groupClickOpensTheList`). A bar list's panel takes the keyboard
  and fades as it retracts (`BarPeekGrownPanelTests`). The overflow
  mark reports no hover to the peek and only lights itself. Its list
  closes on the peek's own closes plus its
  header — never the second press of the double-click that opened it
  (`BarPeekMorphTests` ▸ `headerClosesPastTheDoubleClick`) — any
  key, its mark moving on screen (read off the mark's placed frame,
  never the frame a channel hands it), a Desktop switch and
  KiwiVision turning on or off, the last two through the one
  `BarPeek.dismissHeld` (`OverflowMarkClickTests`).
  The morph is the panel's opening motion (`BarPeekPanel+Morph`):
  the panel takes the list's resting frame, which holds the pill,
  and `BarMotion.playMorph` clips the panel's `stage` inside it, so
  the panel is never resized per frame and the glass moves by its
  host; the mark only hides its own panel and never draws a list. A
  mark the sync drops is hidden BEFORE its list closes, so the list
  fades rather than shrinking into nothing (`OverflowMarkClickTests`
  ▸ `goneMarkFades`). A bar item's list grows on the same motion
  from `BarPeekMorph.seed` — the item's size at the gap's near
  edge, never on the item the panel would cover — and hides nothing
  (`BarPeekPanel+Grown`, `BarPeekSeedTests`). The
  panel is key-capable for a click-held source alone, keyed a turn later
  through the peek's `schedule`, so Escape and the arrows reach its
  rows without activating KiwiDesk (`OverflowMarkClickTests` ▸
  `keysOnTheList`). **A key-capable panel in Core takes no chord
  and hands none on**: Core cannot reach `MainMenu.performPanelChord`
  (gui-windows.md ▸ a non-activating key panel), so `performKeyEquivalent`
  swallows every chord while it is key, a ⌘Q aimed at the app
  beneath never quitting KiwiDesk (`OverflowMarkClickTests` ▸
  `chordIsSwallowed`); `PanelChordTests` ▸ `coreKeyPanelsSwallow`
  holds every key-capable Core window to that override. A list a key
  opened alone walks with that chord's ⌘ still held, since its own
  keys land before the chord lets go (#2974, `PocketListKeyboardTests` ▸
  `commandHeldWalks`). It walks with KiwiHub's ↑ ↓ alternatives too,
  read at each press through the one `BarPeekPanel.listKey`, which
  matches through `KiwiHubKeys.key(forPress:)`, KiwiHub's own
  lookup (#3398, `PocketListHubKeyTests`); a key the list answers
  joins `KiwiHubKeyRefusal.panelKeeps`, so no alternative shadows
  it (`PocketListKeyParityTests` ▸ `listKeysAreKept`). Its
  landings run on the peek's `schedule`, which both `makeTestCore`
  twins pin.
- **Every peek row is its window's button, picked through the
  one `pickBarRow` a window menu row takes, which does what
  clicking that window's bar item does** (#1946 amendment 2) —
  on the release inside the row, a drag off it cancelling
  (#2044), and judged when performed, never greyed, since the
  peek reads no compositor on hover. A Space Bar row takes its
  glyph's `focusFromSpaceBar`, a window the raise gate refuses
  taking the chip's plain switch there and nowhere beside it; an
  App Bar row carries no Space and takes its item's
  `selectFromAppBar`, so a traveler is focused where the bar
  draws it rather than on its home Space (`BarPeekSeamTests` ▸
  `oneBarRowPick`, `BarPeekClickTests` ▸
  `refusedRowTakesThePlainSwitch`, `BarPeekAppBarRowTests` ▸
  `travelerRowActsAsItsItem`). A pocketed window's row — the
  pocket plate's list (#2678) — takes `focus_window`, which takes
  it out, ahead of both arms (`PocketPlateTests` ▸ `rowTakesOut`). A left click on a click-held list
  opens it at once — a fading one included, no dwell and no
  cool-down — pops no menu and moves no focus, a row being the
  pick (#2571, retiring #2063's click cycle); `BarPeek.show`
  re-reads a list already showing in place. VoiceOver's press and
  "N more" open the native menu at the anchor
  (`BarPeekActionTests` ▸ `secondShowReReads`,
  `clickReopensADismissedPeek`, `BarPeekClickTests`,
  `BarGlyphClickTests` ▸ `glyphClickFocusesNothing`,
  `BarPeekSeamTests` ▸ `oneBarRowPick`). A collapsed chip is the
  one list anchor that is no glyph (#1945): its press closes the
  peek at the panel's one point and its click and VoiceOver's
  press stay the chip's switch, so its list reads at the hold
  and the check alone (`SpaceBarCollapsedPeekTests` ▸
  `pressOnTheChipCloses`). The panel takes
  the mouse but is non-activating and key only for a grown list
  (above), and hidden from
  accessibility (`BarPeekTests` ▸
  `panelTakesClicksWithoutActivating`) — save an empty Pocket's
  state, which no menu twins, so it speaks: its text one element,
  each row a button landing through the peek's one `land` door on
  a `SettingsLanding` (#2941, `PocketEmptyPeekTests`) — and a
  key-opened list, which no menu twins either, each row a button
  (#2974, `PocketListSpeechTests` ▸ `rowsSpeak`). The argument is
  `docs/design-decisions.md` ▸ A bar item's hover peek.
- **A list peek marks the focused window's row with a check**
  (#2063), read through `barFocus(on:)` ([bars-areas.md](bars-areas.md)), in
  `BarPeekBody.Metrics.checkColumn` PAST the titles' wrap width
  on every row, checked or not, so no title re-wraps — beside a
  wrapped title's first line in the row's ink, the checked row's
  hover target covering it (`BarPeekCheckTests`); a label's peek
  reserves no column. A shown peek re-reads its content at the
  relayout's tail (`BarPeek.syncToAnchor`), so the check follows
  a focus moved while it stays open (`BarPeekClickTests` ▸
  `clickOpensTheList`).
