---
paths:
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+GroupGlide.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+BoxGlass.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Content.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Panel.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Drag.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarManager.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Glide.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontGrow.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Render.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+BoxGlass.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Place.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Plate.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Frames.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Views.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfManager.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+Fade.swift"
  - "Sources/KiwiDeskCore/Bar/GlassBox.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Shelf.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+Morph.swift"
  - "Sources/KiwiDeskCore/Borders/PocketPlateOverlay+Light.swift"
---

# Glides, joins and fades

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **Key the App Bar's item views, their box glass and the members
  still gliding by WINDOW, never by position** (#1831): a group's
  fold or release is then a glide of the same views, and each
  glass stays paired with the window it hosts, so no view moves
  between glasses (#1315). On a boxed glass run only content
  crosses: a folded member leaves its glass at once, and a
  released one travels bare (`glidingIn`) until the latest
  glide's landing re-renders it into its glass — the host change
  that arm names. `AppBarGroupGlideTests` holds the mapping,
  ▸ `glassRunMovesContent` the pairing and ▸
  `landingLeavesNoGlass` that no render mints a second glass. A
  render that folds or releases runs its item frames AND its
  glass hosting on the one plate glide the shelf re-places the
  section on, both passes taking the one groups-or-not choice
  (`AppBarGroupGlideDispatchTests`).
- **A bar joining or leaving a fused shelf never budges its
  neighbour: on a new slot the neighbour's run, items, box glass
  and float break SNAP, and the shelf's glide of the section is
  the one motion** — a piece gliding inside a section the shelf
  re-places starts displaced and counter-glides. Save a fold or a
  release, which rides the shelf's glide (#1831).
  `AppBarLandingTests` ▸ `newSlotSnapsTheItems` and
  `AppBarLandingTests` ▸ `newSlotSnapsTheBoxes` hold the App Bar;
  a new piece in the run owes the same snap, which is review's.
- **Stand what a glide or fade will read from and COMMIT it
  through the one `BarMotion.standCommitted`, before the group
  that reads it** (#1838) — a section's glide start in
  `standGlideStarts`, a shelf's transparent first show.
  The animator starts a frame glide from the layer's last
  COMMITTED presentation, never from a frame written in the same
  pass: a start stood at 569 glided from 0 until the
  `CATransaction.flush()` behind it (device, 2026-09-30), the
  content jumping aside first. Compute where a start is through
  `ShelfOverlay.glideStart`, never beside a call site: content that keeps its
  offset inside
  the section glides from the old frame, size included; content
  re-anchored in its slot starts at the new size placed where it
  was drawn, since the old bounds would clip it; and a slot that
  did not change moves the section not at all — its row
  re-centring inside the whole strip is its own render's, and a
  start that held it slid the section in from the side (device,
  2026-10-01). `ShelfSectionGlideTests` holds the three; that the
  start is flushed is review's, since no headless render reads
  the animator's from-value. **Stand nothing where nothing joins
  and no start differs from where its section stands** (#1942):
  the flush lays out every bar view synchronously, so the one
  `standWrites` list decides both whether to stand and what to
  write (`ShelfStandSkipTests` ▸ `unchangedSlotSkips`). The
  glide's length is the user's
  `animations.expand_duration`, `BarMotion.shelfGlide` set in
  `updateBars()` (`ShelfGlideSettingsTests`).
- **A section joining a fused shelf grows out of the section it
  joins and a leaving one shrinks back into it, its content held
  where its slot lays it (#3386)**: its frame origin less its
  bounds origin stays its slot's on every frame, so a write of a
  section's frame on the strip moves both through the one
  `BarMotion.setFrameHoldingContent`, its origin read from the one
  `ShelfOverlay.restingOrigin`, and every path that adds a section
  root to a strip writes that origin, since a leaver removed before
  it lands keeps a stale one (`ShelfJoinerInPlaceTests`); **a shelf
  shown at
  rest on an edge of its own fades in and out, plate included**
  (owner ruling, #1838) — a revealed one takes the reveal's motion
  ([bars-motion.md](bars-motion.md)). The fade-out keeps the panel until it lands,
  a show meanwhile fades it back, the shelf reports leaving
  exactly once, and `ShelfManager` retires it only then
  (`ShelfFadeTests`). The Space Bar's front-app segment, joining
  or leaving a SHOWN bar, grows and shrinks the same way inside
  its section, its content collapsing toward its leading edge: it
  grows out of the run's end on the plate glide and shrinks back
  into it (`SpaceBarOverlay+FrontGrow`), its glass cutting, its
  windows dropped as a target at once, and snapping where no glide
  plays; each leave is stamped and only its own landing — through
  the overlay's `afterFrontGlide`, never a timer beside it —
  hides it, and a drawn segment is always opaque; a focus change
  inside the glide snaps the segment, accepted; the first show
  after a hide lands it (#1903,
  `FrontAppGrowTests`; the motion itself is review's and the
  device's, since no headless render reads the animator).
  Never hold a strip reserved for a shelf that is fading
  out:
  the windows take it the instant the switch lands and the fading
  shelf draws over their edge.
- **A Space switch DISSOLVES the App Bar's row, both rows fading
  from the first frame, the old over `BarMotion.dissolveOutShare`
  of the glide** (holding the new row back left the boxes empty
  between; owner, device 2026-10-01) — keyed on the Space
  `AppBarManager` hands
  `show`, never a close within a Space, never the first show
  after a hide, which LANDS its run and items rather than sliding
  them in (`AppBarLandingTests`). A section wanted again before its
  leave lands leaves `leavingViews` and stays on the strip
  (`ShelfFadeTests` ▸ `reWantedSectionStays`).
  On a boxed glass run each box dissolves as ONE unit with its
  tint, the fade on the `GlassBoxHost` the pair is minted in and never
  on the glass — a glass's own alpha shows the tint behind it
  bare (device, 2026-10-01 and 2026-10-08) — and no box resizes,
  since its content re-lays every frame (#1842,
  `AppBarDissolveTests`). A box glass never leaves the
  `GlassBoxHost` it was minted in: a drag moves and fronts the
  host, and a box leaves only through `GlassBox.drop`, since the
  host is found through
  the glass and a glass moved out leaks it and fades bare
  (`AppBarBoxHostTests`). A bar
  manager hides its display's overlay and never drops it — a bar
  coming back is the same section re-shown — retiring only a
  display that left (`BarManagerKeepTests`); its `hide()` tears
  nothing down and a hide of a hidden section writes nothing,
  since the shelf draws a leaving section until its leave lands
  (`ShelfFadeManagerTests` ▸ `hiddenSectionKeepsItsViews`,
  `hiddenSpaceBarSectionKeepsItsViews`,
  `refreshKeepsTheLeavingSection`); and a shelf fade-out already
  running is never restarted by a later refresh (`ShelfFadeTests`
  ▸ `repeatedHideKeepsTheLanding`) — both were how a lone shelf's
  appear took the fused join arm and flew in. A leave stamps its
  views, and a landing removes only the views whose latest leave it
  owns (`ShelfFadeTests` ▸ `leaveInsideALeave`) that still sit on
  its own strip (`ShelfSplitDriverTests` ▸
  `splitKeepsTheMovedSection`). Schedule a landing through the
  overlay's `afterGlide`, never a timer beside it, so a test drains
  it by hand rather than on a clock (`ShelfFadeTests` ▸
  `reWantedSectionStays` reds on a landing scheduled past it).
  Retire a departed display's bar overlays AFTER `syncShelves`, and
  never one `ShelfManager.leavingPlacements` names: the shelf sync is
  where a departing display's shelf is told to leave, and an
  overlay dropped mid-fade re-joins as a new section when the
  display re-enumerates inside the glide (`ShelfFadeManagerTests` ▸
  `managerRetiresOnceLeft` the reading, `ShelfRetireWiringTests`
  the one door and its place after the sync). The Space
  Bar's chip
  glide stands down when its slot changed, the shelf gliding the
  section then (`SpaceBarInactiveContentTests`).
