---
paths:
  - "Sources/KiwiDeskCore/Borders/**"
  # The settle passes (borders-ring-panel.md) are driven from App/,
  # not Borders/; the family lists them so the two keys' clause
  # loads where someone would re-merge them.
  - "Sources/KiwiDeskCore/App/KiwiCore+Borders.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BorderSettle.swift"
  - "Sources/KiwiDeskCore/App/DropSettleBurst.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Settle.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverflowMarks.swift"
  - "Sources/KiwiDeskCore/Layouts/OverflowMark.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Pocket*.swift"
  - "Sources/KiwiDeskCore/Borders/Pocket*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Marks.swift"
  # The state change's ring hold is armed from App/ (#2676).
  - "Sources/KiwiDeskCore/App/KiwiCore+StateChange.swift"
  # The one WindowServer stream every overlay hears through
  # (#2275), and its consumer order, live outside Borders/.
  - "Sources/KiwiDeskCore/OS/WindowServerWatch.swift"
  - "Sources/KiwiDeskCore/OS/SkyLightWindowEvent*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServer.swift"
  - "Sources/KiwiDeskCore/App/DeferredTasks.swift"
  # The marks' panel move is wired once here (#2531).
  - "Sources/KiwiDeskCore/App/KiwiCore+Bootstrap.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverlayLeads.swift"
  # The window stroke (borders-ring.md) is derived and stored beside the drag
  # markers, where a per-stroke store would be re-added.
  - "Sources/KiwiDeskCore/Tiling/WindowStroke.swift"
  - "Sources/KiwiDeskCore/Tiling/DragVisual.swift"
  # KiwiVision's plate stacks with the ring and rides its triggers.
  - "Sources/KiwiDeskCore/Vision/**"
  - "Sources/KiwiDeskCore/App/KiwiCore+Vision*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+DeadEndCue*.swift"
---

# Focus ring & sticky mark overlays

Canonical for this subsystem (AGENTS.md §5 indexes it), as a
family: this file holds the rules that bind every overlay edit, and
each sibling in the index below holds one topic and loads only for
the files its `paths:` name. Two
overlay families — the focus ring (#278) and the sticky mark
(#414) — track the same windows through the channels the
table in [borders-ring.md](borders-ring.md) lists,
so they share their decisions rather than mirroring them.

The *product* rulings about these overlays (who gets a ring, why
the ring draws on an AppKit panel, why a fullscreen window gets
none) live in `docs/design-decisions.md`. This file is the
engineering side: which input owns an overlay's frame, and when.

**A ring or a mark stands aside on a window filling its screen
through the one `KiwiCore.screenFillers(of:)`** — a full Maximize,
KiwiVision's Full fill through the same verdict (#3064), and a
maximizing Monocle's tiled members (#2448, #3062, #2976) —
never the bars' Hidden reading, which reaches no overlay, nor a
Maximize or mode check beside it; a new kind of filling window
joins that helper (`MonocleMaximizeChromeTests`). A reader routing
beside it is review's, since nothing scans for one.

## An overlay stays on its window's Desktop unless carried

**A ring panel joins every Desktop only while its window is
carried, decided per ring from `stickyReachCarried()` and handed to
`sync` on its `Spec`** (#2149, `BorderDesktopSpanTests`,
`StickyOverlaySpanTests`). A spanning ring stood on screen through
every Desktop switch's slide until the switch handler hid it; a
single-Desktop ring slides away with its window. A carried window
changes Desktop under its overlays (#1145), so its ring spans, and
its sticky mark with it (#4233, `StickyMarkOverlay.setSpans`) — a
single-Desktop panel strands
either on the origin (device-observed 2026-09-01). Two
obligations:

- **Re-home a ring through `BorderOverlay`, and only where it must
  move Desktops** — it stopped spanning, since dropping the flag
  leaves a shown panel on every Desktop (device, 2026-10-10), or it
  returns from dormant on a screen showing another Desktop than the
  one it was last ordered on, read from `DesktopMemory.shownSpaces`,
  which the switch handler files at its HEAD. Never move a LIVE
  ring by the Desktop: its window may still be leaving with the old
  one, a slow app's vanish trailing the switch. The re-home owes an
  order-out and an order of its own; a reorder event or a settle
  pass never re-homes, and no WindowServer read decides it
  (`BorderDesktopSpanTests`).
- **A new overlay panel that follows a window states which kind it
  is** — on the window's Desktop, or on every Desktop because a
  carry moves its window — and `StickyOverlaySpanTests` gains its
  clause.

## The ring draws on the `.transient` panel, never a raw window

**A ring renders through `AppKitBorderOverlay` in both draw
orders, and a new drawing path for a window overlay keeps
`.transient`** (#1917). On macOS 27.0.1 (measured 2026-10-02) a
raw SkyLight window stays composited over the Mission Control
overview at its desktop frame, pinned to its target's Space or
not, with no window call found that hides it; `.transient`
does. Do not bring a private
drawing backend back for a crisper front order —
`BorderMissionControlTests` reds a non-AppKit ring or a panel
without the flag, and whether the flag still hides is a device
check no test can make.

**Every panel Core builds keeps `.transient`, not the ring's
alone** — the shelf, the Space slide stage and the drag ghost
included (#3995). A panel that must show in Mission Control joins
`OverlayPanelTransientCensusTests`' `allowed` map with its reason.

## Never gate an overlay pass on the global animation count

`AnimationEngine.activeCount` is a poor proxy for "is *this*
window moving?", and the per-window predicate (`syncFrame`,
`isAnimating`) is always available. Two concrete reasons:

- A global gate discards a whole pass because of one window,
  stranding every window that did settle.
- The count has an **absorbing state**: an animation that never
  settles keeps the count above zero forever, and the settle
  signal dies with it — see
  [input-and-animation-animation.md](input-and-animation-animation.md), which owns
  that mechanism. Note what this does *not* mean: ungating a
  consumer does not rescue it, because the arming path is behind
  the same signal. The fix belongs in the engine and is there:
  #599 removed the known cause, and #611's watchdog force-settles
  an animation that outlives its age bound rather than letting it
  hold the count above zero for the session
  (`AnimationSettleWatchdogTests`). Netted is not the same as
  impossible, and the absorbing state is still the reason not to
  use the count as a per-window proxy.

This is scoped to using the count as a **proxy**. Waiting on it
for a genuinely global precondition is correct and stays —
`scheduleZOrderRestore` and the deferred focus raise both do,
because a raise issued while any frames are still landing arrives
late on slow apps.

## A cue's animation names its Reduce Motion read at its site

The cues honour the setting, and nothing holds them to it. The
bars next door were routed into one home so a scan could watch
them (#1078, [bars-motion.md](bars-motion.md) ▸ the bars start
motion in one home); the cues were left where they are, deliberately — they
already stand down, so a conversion would remove no defect and
buy churn. What that leaves is an obligation with no guard
behind it, which is exactly why it is written down:

**A cue that starts an animation names its Reduce Motion read at
the site that starts it**, and the read is `ReduceMotion.isOn`
(input-and-animation-animation.md, #3238) — read in the overlay
(`StickyMarkOverlay`, `SizeLimitOverlay`) or handed in as an
argument (the dead-end bump takes one from
`KiwiCore+DeadEndCue`). A new cue that names it in neither place
ships ungated, and no suite in the tree will say so; review is
the whole net.

One thing IS held, and it is narrower than it looks: the overlay
files that animate today are ruled entries in
`BarMotionSeamTests`' `allowed` map, which scans all of Core —
so a FOURTH file here that starts motion reds until someone
rules it, and a ruling whose file stops animating reds too. What
that map cannot see is a second ungated starter added to one of
the three already in it, which an entry exempts wholesale. So
the obligation above is the net for the inside of those files,
and the map is the net for the next one.

## Exercising the fallback path

`KIWIDESK_NO_WS_TRACKING=<anything>` keeps `WindowServerWatch`'s
`isActive` false for the whole run: the subscription never
attaches and never watches, because a live one keeps feeding the
ring's frames, which heals
the very drift the fallback path exists to expose. The startup log
line names the lever, so a QA run cannot mistake it for a real
WindowServer failure. Device QA procedure is in
[tests-device-checks.md](tests-device-checks.md).

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [ring](borders-ring.md) | the frame an overlay renders and its writers, a ring slot, tiling off, the own-key-window seam, the ring's drawing, the sheen, a window stroke |
| [ring-panel](borders-ring-panel.md) | how a ring's panel is ordered, moved, sized, held and settled: the settle passes, an instant lead, the switch path, the arrival after a switch, a state change's hold, a suppressed echo; a mark panel's stacking and moves |
| [marks](borders-marks.md) | the sticky and overflow marks, a cue's pop room, the refusal pill and its announcement, a symbol name reaching AppKit, a state's colour; a mark panel's stacking and moves are [ring-panel](borders-ring-panel.md)'s |
| [cell-plate](borders-cell-plate.md) | the cell plate, its opening, slide and stand-in |
| [pocket](borders-pocket.md) | the pocket plate, its handle, drop and place, riding the bar pass |
| [vision](borders-vision.md) | KiwiVision's plate, its ordering, fades, mask, lenses and blur |
