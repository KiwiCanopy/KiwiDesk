---
paths:
  - "Sources/KiwiDeskCore/Borders/FollowSource*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderManager*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderRingLayers*.swift"
  - "Sources/KiwiDeskCore/Borders/AppKitBorderOverlay*.swift"
  - "Sources/KiwiDeskCore/Borders/LookCardRingsView*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderSheen*.swift"
  - "Sources/KiwiDeskCore/Borders/SheenRimView*.swift"
  - "Sources/KiwiDeskCore/Borders/BorderStyle*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Borders.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverlayLeads.swift"
  - "Sources/KiwiDeskCore/Tiling/WindowStroke.swift"
  - "Sources/KiwiDeskCore/Tiling/DragVisual.swift"
  - "Sources/KiwiDeskCore/Borders/BorderGeometry*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+TilingToggle*.swift"
---

# Borders: the focus ring, its frame and its drawing

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

A new `BorderStyle` field owes a look ruling (#1739) — styling
joins `LookKeys.styling`, anything else `LookKeys.leftOut` with its
reason; the obligation is [bars-fields.md](bars-fields.md)'s and
`LookKeysCensusTests` reds an unruled field.

## One type owns "which frame does an overlay render"

`FollowSource` holds both decisions — `renderFrame` for a
*reported* frame (which also corrects a #677 size pin, below),
`syncFrame` for the steady-state rebuild — and the ring and
the mark call the same code for each. Do not re-implement either
beside a call site, and do not bolt a guard on next to one: that
is the drift the type exists to prevent, and it is invisible in
review because each manager reads fine alone.

**A new decision INPUT is what the compiler can enforce.** Adding
an input changes the signature and drags both managers through the
change. Adding an enum *case* does not — exhaustiveness fires
inside `FollowSource`, never at a call site, so wiring one manager
and forgetting the other still builds green. That is why
`syncFrame` is a whole-choice hoist (one body, called from both)
rather than a case on `applies`: `sync` asks a different question
and returns a frame, not a bool.

## The frame writers, in descending authority mid-animation

While *our own* animation drives a window, the commanded per-tick
frame is the leading truth — every other channel trails it, by
100–300 ms on slow-AX apps (Electron/WebKit). So:

| Writer | Mid-animation |
|---|---|
| `follow(.animationTick)` | always applies — it *is* the truth. One correction (#677): when the animation's target re-asks a size the app has twice refused, the tick renders the commanded origin at the learned answer (`SizePin`, computed by `TilingEngine.animationSizePin` — from the confirmed bound, or provisionally from the first refusal's candidate, because a render self-corrects at settle while geometry must stay confirmed-only), because the window performs our position sets and refuses the size — `FollowSizePinTests`. A second (#3809): on an ask KiwiDesk made itself, draw each axis at `min(commanded, observed)` at the commanded origin, the pin outranking it, only through `FollowSource.followed`, which the instant lead shares; a new window overlay takes `followedSize` beside `commandedFrame` in `wireOverlayLeads`, never a size read of its own (`FollowWindowTests`, `FollowWindowWiringTests` ▸ `ownAskFollowsWindow`, `FollowWindowCensusTests` ▸ `overlaysTakeTheSize`). Which asks are a user's is [state-and-layout-resize.md](state-and-layout-resize.md)'s (*A door running a user's resize retile*) |
| `follow(.axEcho)` | stands down (#594), and also while WindowServer-tracked (#285) |
| `reconcile` (WS bounds re-read) | stands down (#594) |
| `sync` (`updateBorders()` / `updateStickyMarks()`) | geometry stands down (#596); create, recolor and retire still run, and so does re-order where [borders-ring-panel.md](borders-ring-panel.md) says it does (#1925) |

`sync` is the easy one to miss, because it reads as a rebuild
rather than a move — its spec frame is `state.windows[id]?.frame`,
written only by AX echoes, so a retile burst or focus change
landing mid-flight snapped the overlay back to the pre-motion
frame (~31 pt on device) until the next tick dragged it forward.
Since #881 the steady state has a second input: a just-issued
`applyInstant` target leads the echo-fed spec while its echo is
pending (`syncFrame`'s `commanded`, stamped by the applier,
cleared by the first self-echo or the echo grace) — monocle
park's instant switch has no ticks, so without it the ring
drew a whole switch behind. The stash restore waits on the same
lead for its answer (#2881, state-and-layout-floating.md), so a new
`clearInstantTarget` site also ends that wait.

Whatever holds the frame must also resolve **`screen` from the
same rect**: it selects the backing scale, so a held frame paired
with the spec's screen rasterizes the ring at the wrong display's
scale during a cross-display move.

## Every window the anchor may yield has a ring slot

**The ring's slots take the active Space's own windows plus the
one `StateCoordinator.anchorVisitors(of:tiled:)` set, the same set
`focusAnchor` admits from outside the Space** (#2259). An anchor
with no slot draws no focused ring, and with unfocused rings off
every other ring goes dormant: that was a floating sticky window
the anchor admitted and the slots did not. A new class of window
the anchor may yield joins `anchorVisitors`, never the anchor or
the slot list alone (`BorderTravelerFocusTests` ▸
`floatingVisitorGetsFocusedRing`).

## Tiling off hides the rings only on its tick (#3008)

A Space with tiling off keeps its rings unless the
`tiling.off_hides_borders` tick resolves on — the profile's own
value, else the app-wide base, read through
`TilingToggleSettings.offHidesBorders(base:)` (#3089); then
`desiredBorderSpecs`
returns none for it, through the one named
`KiwiCore.tilingOffHidesRings(on:)` — never a read of the tick or
the toggle beside it. Sticky and floating marks stay: the tick
names the focus border.

## The focused ring consults the own-key-window seam

While the process holds an own key or modal window that is NOT
the focus anchor, the anchor is stale and the focused ring
stands down — the anchor draws an unfocused ring instead
(#933). A path deciding which ring is the focused one takes
that answer from the one `EventLoop.ownKeyWindow` seam. Since
#935 that seam returns ONE reading with three facets: the ring
reads the broad `number` — any own key window but a
`floatsOverWindows` panel stales the anchor — while the #929 close-return raise reads the narrow
`isDialog` facet. One closure resolves both, so the two
stand-downs can never disagree about WHICH window is key —
only about the ruled class. The why (Sparkle's alert flow, why
a number rather than a Bool, and the split's argument) lives
on that seam's own doc; the guard is
`BorderOwnKeyWindowTests`. **A non-modal own panel floating above
the normal level — KiwiHub — is looked past** by the ring and
KiwiVision's plate through the reading's `floatsOverWindows`
facet, a plate ordered under a `.floating` panel landing behind
the windows; the #929 raise and the #1532 reveal payment still
read the window (#2373, `FloatingOwnPanelConsumerTests`), and
hover focus stands down while one is key, since a focus moved
away closes it (#2378, `HoverFocusStandDownTests` ▸
`floatingOwnPanelStandsDown`).

## The ring's drawing has one home (#3777)

**Draw a ring's stroke, glow and sheen only through
`BorderRingLayers`, chosen by `KiwiCore.borderSpecs`** — the
panel's `AppKitBorderOverlay` and a look card's
`LookCardRingsView` alike; a second drawing, a SwiftUI sketch
included, drifts from it the day either changes.
`LookCardRingsTests` holds the card's rings to the look's glow and
unfocused rule; that no other host draws a ring is review's.

**A new input of that drawing joins `BorderRingLayers.Drawing`**,
which `draw` compares before it touches a layer: a ring that only
moves asks for the same drawing every frame, and an input left out
of it changes nothing on screen until the size does. A
`BorderGeometry` field joins by itself (`BorderRingRedrawTests`).

## The sheen is one ramp, painted by the surface that owns the stroke

`border.sheen` (#1644) reaches the focused ring and the shelf's
highlight and border. **A surface paints it
from `BorderSheen`'s colours** — `SheenRimView` for a view, the
shared `BorderSheen.draw` for a context, a Settings picture
through `SheenPaint` — never a ramp of its own, and reads the
leaf as its only gate: the sheen is not glass, so it takes
neither `LiquidGlassGate` nor the platform floor. **While the ramp paints, the surface clears its flat
stroke or fill**, or a translucent colour stacks twice
(`BorderSheenSurfaceTests`). **The ramp's flat band stays the
configured colour**, which carries #578's contrast; only the ends
move (`BorderSheenFlatBandTests`).

## Every window stroke is the border's

**A stroke KiwiDesk draws around a window takes its width and
corner style from the focus border, and stores none of its
own** (#1742), save a line whose width a ruled design fixes —
the drag markers', which take the corner style alone through
`TilingSettings.windowStroke` (#2797); a new marker surface reads
the same. Do not re-add a per-stroke width or radius, in the
model, a verb or a look — the split drifted three times, each
fix a fan-out to keep the stores agreeing (#754, #1739), and the
store it drifts in is the defect. `WindowStrokeTests` ▸
`dragVisualStoresNoStroke` pins the stores and
`WindowStrokeTests` ▸ `dragPathReadsTheStroke` the drag's render
path. The product
ruling is `docs/design-decisions.md` ▸ One width and one corner
style for every window stroke.
