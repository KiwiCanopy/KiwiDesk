---
paths:
  - "Sources/KiwiDeskCore/Bar/GlassBox.swift"
  - "Sources/KiwiDeskCore/Bar/GlassPlate.swift"
  - "Sources/KiwiDeskCore/Bar/GlassHosting.swift"
  - "Sources/KiwiDeskCore/Bar/GlassTint.swift"
  - "Sources/KiwiDeskCore/Bar/GlassBackdrop.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+Follow.swift"
  - "Sources/KiwiDeskCore/Bar/BarMotion+PocketFlight.swift"
  - "Sources/KiwiDeskCore/Bar/SwitchPlateView.swift"
  - "Sources/KiwiDeskCore/Bar/*BoxGlass.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarItemView+Paint.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Style.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+Panel.swift"
  - "Sources/KiwiDeskCore/Bar/SpaceBarOverlay+FrontAppBox.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Drag.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+Panel.swift"
  - "Sources/KiwiDeskCore/Bar/AppBarOverlay+GroupGlide.swift"
  - "Sources/KiwiDeskCore/Bar/ShelfOverlay+Plate.swift"
---

# What glass hosts, and how it travels

Part of [bars.md](bars.md), which holds the family's shared rules
and its index.

- **A steady-state bar render reparents nothing into a glass
  subtree.** A view moves only on a host CHANGE, and the arm that
  changes the host is the one that names it — the Space Bar's
  `prepareGlassHosting` creates the hug run and picks the
  segment's host in the same arm, with no fallback — while a
  z-order need is met by the positioned insert at that change,
  never by a per-render re-add: the segment is laid out after the
  last item, so it and the items never overlap (#1315,
  `SpaceBarFrontViewChurnTests`, whose add count is the one
  clause that sees a wrong hug host, since `hugRun` re-hosts any
  stray). A same-parent re-add fires no AppKit hook and is a
  reorder, so a guard against one counts inserts at the PARENT or
  pins subview identity, never a view-side callback (#1314 too).
  The tint wraps once and is never re-wrapped on a render
  (`GlassFillOnTopTests` ▸ `settledTintStays`).
- **Seat a glass-hosted box's stroke stack in its
  `GlassBoxHost` above the glass, never inside the glass's
  content**, which the glass's key-window rim draws over (#2595).
  The stack is each item's `strokes` — the border, the outline
  clip (the drop ring rides in it) and `aboveOutline`, which holds
  whatever draws over the outline — so its order is the same
  hosted or not. It follows the item's own move, through the one
  `GlassBox.seatStrokes` its `viewDidMoveToSuperview` and `init`
  call, so a host-changing arm names only the item's move. The
  item frames its riders in its own coordinates and the host
  sizes none of them (`GlassBoxRider`); the item answers its own
  presses, since its riders take none. A new stroke on a box, or
  a view that must draw over the outline, joins that stack in
  both items; a view an item adds after `init` goes into
  `aboveOutline` or below a named sibling, never a bare
  `addSubview` on the item, whose place would then depend on
  whether the item was ever hosted (`BoxStrokeAboveGlassTests`).
- **A view a glass hosted leaves it only through
  `GlassPlate.release`, and a bar tears its per-item glass down
  BEFORE the frame pass that places the items it hosted** (#1730).
  Hosting turns `translatesAutoresizingMaskIntoConstraints` off;
  a hand-back that does not restore it is laid out at its
  intrinsic size in the corner, and so is an item still inside a
  glass when a frame pass that frames only the container's
  subviews runs — `GlassPlate.setContent` releases what it
  displaces for the same reason (`GlassHandBackTests`;
  `GlassHandBackSeamTests` reds a glass `contentView =` write
  outside `GlassPlate`, in either Sources tree).
- **A glass and its backdrop never animate their own frames; a
  pair that travels fills one host that carries the motion**
  (#2095). The glass renders a frame behind its gradient, so a
  pair gliding by its own frames trails a crescent ahead of the
  box. A glass pair that travels is minted, laid out and taken
  out through the one `GlassBox` — laid out through its one
  `place`, which writes the pair to the host's CURRENT bounds
  before the host moves — and a drag moves the host
  too (`SpaceBarGlideWiringTests` ▸ `boxGlassTravels`,
  `boxGlassFillsItsHost`, `AppBarBoxHostTests` ▸
  `glideMovesTheHost`, `ShelfPlateGlassHostTests`). **Write the
  pair to each size the host takes in `GlassBoxHost.setFrameSize`,
  never trusting autoresizing to carry it** — a hosted glass stayed
  at a fused plate's width when the shelf shrank (#2388, device
  2026-10-18) — **and leave a hosted glass that already fills its
  host within `GlassPlate.fills` alone before a glide**: Auto Layout
  rounds it to the backing, and rewriting that rounding is what
  stranded it (`ShelfPlateGlassHostTests` ▸
  `hostResizeFillsThePair`, `roundedGlassIsNotRewritten`). The
  host's writer joins the pair's writers below: it takes no motion
  input and starts no motion of its own, only the follow it
  copies from the host (`GlassPairMotionSeamTests` ▸
  `hostLayoutOnlyCopiesTheFollow`). The pair's own frame writers,
  `GlassPlate.update` and `GlassTint.apply`, take no motion input
  and start no
  motion (`GlassPairMotionSeamTests`), so a call site cannot make
  either travel.
- **Write every frame of a glass pair — in `GlassBox`,
  `GlassPlate` and `GlassTint` — through the one no-motion
  writer, `BarMotion.writeStill`, and let a gliding host's glass
  follow the host's own animation through
  `BarMotion.followHostResize`** (#2878 ruling amendment, owner
  2026-11-14). A plain glass write inside the host's animation
  group is stepped by AppKit on the main thread a frame behind
  the host's render-server animation, whatever the glass's
  `autoresizingMask` (device 2026-11-14: the glass trailed by up
  to 60 pt and cost about 67 ms of main thread a glide). The
  follow lays the glass out at once and copies the host's bounds
  animation onto every pair layer at the host's size, all or
  nothing behind `BarMotion.followTargets`' shape check, since
  most of those layers are the glass's private tree: every pair
  view and the glass's content among them, one with no view
  backing it, and each anchored at its origin and standing at the
  host's bounds origin. Where the check fails it adds nothing and
  the landing settle below repairs the frame
  (`GlassBoxFollowTests`; `GlassPairMotionSeamTests` ▸
  `frameWritesAreStill`). Force the glass's layout only while
  its host carries a bounds animation — a plain place, a glide
  that only moves the box and a host carrying another animation
  leave it to AppKit's own pass (`GlassBoxLayoutGateTests`); the
  shape check reads the laid-out layers, so it gates the follow,
  never the layout (#2878 amendment 3). Judge the follow's cost per Space switch,
  A-B-A on the device against the build before the change:
  neither the median main-thread busy nor the count of turns of
  100 ms or more rises, the trail stays 0 pt and no settle snap
  fires; re-run it when the glass's tree, the follow or the
  settle changes (#2878's cost-measure amendment, owner
  2026-11-14, which keeps that day's numbers). A frame write
  `GlassBox`, `GlassPlate` or `GlassTint` needs on a layer no
  view owns widens `writeStill` to take the layer; it never goes
  in raw.
- **A glass flown by keyframes outside `GlassBox` — the brief
  pocket's plate, `SwitchPlateView.fly` — keys its host's bounds
  and position once and takes no per-frame write: its corner
  radius is set once, at the pocket end's value, before the keys**
  (#4016, `BriefPocketPlateFlightTests` ▸ `glassKeysTheFlight`;
  `BriefPocketPlayFlightTests` ▸ `playKeysAndTicksWriteNothing`).
  A frame write mid-flight is #2095's crescent again, and a public
  `NSGlassEffectView.cornerRadius` write lays the glass out (device
  2026-12-23: 14 layouts a play after the flight). Its glass
  follows through the same `followHostResize`, which must take a
  keyframed host animation as it does a basic one
  (`glassKeysTheFlight` reads the follow on the glass). A glass
  minted in the same turn has no private layers until its first
  display, so force the window's display after `layoutStill`
  before the follow, or `followTargets` refuses and the plate is
  placed every frame instead. Its `NSImageView` icon draws in a
  sublayer sized at layout, which keyed bounds never resize: lay
  the icon out at its largest side, key its position and
  `transform.scale`, hold the last key, and clear the keys when
  the plate is placed again (`BriefPocketPlayFlightTests` ▸
  `iconFollowsTheFlight`). Judge its cost per play, A-B-A on the
  device against the same bundle placing every frame: the busy
  median falls, the turns of 100 ms or more do not rise, every
  play keys its flight and is seen moving mid-flight, and beside
  one control run that both strips the follow and forces one
  layout, the tail shows no glass layout and `followTargets`'
  presentation sizes trail the host's by nothing mid-flight;
  re-run it when the flight, the follow or the tick's writes
  change (#4016's rulings keep the numbers).
- **Write a glass's content to the glass after every resize of
  the glass, through the one `GlassPlate.fitContent`** — called
  by `GlassPlate.update` and by `GlassBoxHost.setFrameSize`,
  which writes its glass directly — never trusting the glass's
  own layout to carry it (#2426; `GlassBoxContentFitTests`). A
  glass resized another way calls it too. It starts no motion
  (`GlassPairMotionSeamTests` ▸ `contentFitStartsNoMotion`).
- **Settle every box `GlassBox.place` glides, in `place` itself,
  through its host's one landing** (`GlassBoxHost.settleAfterGlide`,
  then `GlassBox.settle`): during an animated host move Auto
  Layout can leave a growing glass at its old size, and the next
  `place` then keeps it there, so a Space chip drew one switch
  behind for good (#2425, device 2026-10-18: a window moved out of
  the shown Space and back). The landing waits out the longest bar
  glide on the host's `afterLanding` timer, never a transaction
  completion, which never fires when begun inside a layout pass
  (`BarMotion.playWalk`); only the host's latest glide settles, so
  a superseded landing writes nothing mid-glide
  (`GlassBoxContentFitTests` ▸ `glideLandingSettles`,
  `supersededLandingWritesNothing`; `GlassPairMotionSeamTests` ▸
  `settleStartsNoMotion`). Keep the settle as the follow's
  fallback (#2878) — for a glass off the measured shape, and for
  a host moved without a bounds animation (the design round of
  2026-11-14 named a handle's hover, since retired with its glass
  (#3361), and the `AppBarOverlay+GroupGlide` landing as possible
  ones, unmeasured)
  — and retire it only after a device sitting through those paths
  shows it never changes a frame (owner, 2026-11-14); retiring it
  re-runs the follow's per-switch cost measure above.
