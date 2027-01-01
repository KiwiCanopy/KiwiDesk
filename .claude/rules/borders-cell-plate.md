---
paths:
  - "Sources/KiwiDeskCore/Borders/CellPlate*.swift"
  - "Sources/KiwiDesk/SpaceOverview/SpaceOverviewSurface.swift"
  - "Sources/KiwiDeskCore/Borders/OverlayStandIn*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+OverlayLeads.swift"
---

# Borders: the cell plate

Part of [borders.md](borders.md), which holds the
family's shared rules and its index.

## A cell plate stands in its window's cell (#3808)

`CellPlateOverlay` draws one panel per plated window. **Which
windows plate, and where, is the engine's verdict, never the
overlay's**: the overlay draws what `updateCellPlates` hands it
from the pass, in the retile's tail, and decides no floor of its
own; `redressCellPlates` hands the plates on screen a changed look
(#4359, [state-and-layout.md](state-and-layout.md)) or title (#4586,
[bars-titles.md](bars-titles.md)) where no pass runs. [state-and-layout-plates.md](state-and-layout-plates.md)
(*In a layout that plates*) owns that verdict, the parking, the
opening and the plate-motion hold; it does not load under
`Borders/`. What binds here:

- **The panel stays on its window's Desktop**, never every
  Desktop (`StickyOverlaySpanTests` ▸
  `cellPlateStaysOnItsDesktop`).
- **A plate's buttons press through the window actions' doors,
  `pressClose` and `pressMinimize`** (#3854), never a seam call
  or an AX write of their own: the doors refuse KiwiDesk's own
  window and cue a refused press (`CellPlateButtonsWiringTests`,
  `CellPlateButtonsTests`).
- **A plate's buttons read Reduce transparency and Increase
  Contrast through `LiquidGlassGate` in their draw, and redraw on
  the pair's own observer**, which leaves with the window or the
  view: a face drawn otherwise — a glass view, a face cached at
  `dress` — owes the same solid stand-down and trigger
  (`CellPlateButtonsGlassTests` ▸ `solidFallback`, `flipRedraws`).
- **The Space overview draws a window without a picture as a cell
  plate** (#4528). Both take the fill and its ink from
  `CellPlateFill`, never deriving either beside it; for a Fill of no
  colour each names its own ground, black on the desk and the
  overview's panel colour there. Both take the buttons' size and
  place from `CellPlateButtons` and the red and yellow from
  `CellPlateButtonFace`. `CellPlateButtonsPicture` owns the rest, the
  zoom button's green, the grey and the rim, and draws a window's
  three for the overview, never pressable, in colour on the selected
  panel alone;
  the desk plate stays at the two it can press (#3854,
  `SpaceOverviewSurfaceTests`, `CellPlateButtonsPictureTests`).
- **Play an opening at `BarPanel.belowShelf`**, above every
  window and under the shelf, since a raise landing mid-flight
  out-orders any order, and drop it to `.normal` at its landing.
  Write a plate's level only in `show` and at `make`
  (`BorderOrderCensusTests` ▸ `cellPlateOrderSitesAreCensused`). Its ring holds through
  `holdRingThroughLanding` until the window shows, never on the
  cell the plate grows out of.
- **Its motion names its Reduce Motion read at its own site**,
  as every cue's does ([borders.md](borders.md)); the file is a ruled entry in
  `BarMotionSeamTests`' `allowed` map.
- **A plate moving cells in a relayout rides the windows' spring,
  never a curve or duration of its own** (#4069): take the spring
  from `AnimationEngine.windowSpring` in the pass that moves the
  windows, never from a setting, since a pass may run at another
  pace; step it through `CellPlateSlides` on the plate's own
  screen's clock; and drop the slide wherever the plate is placed
  or played instead, or the next tick drags it back. The opening
  and the cover keep their eased `flight`. It rides the spring's
  position and size, not the window size channel's step or rate
  (`SizeStep`), so under a size rate a plate edge may still part
  from a neighbour's. Its panel resizes through AppKit each tick,
  as its eased slide did; it is no follower, so the SkyLight move
  ([borders-ring-panel.md](borders-ring-panel.md)) does not bind it (`CellPlateSlidesTests`,
  `CellPlateWiringNeedleTests` ▸ `movedPlateSlides`,
  `placeDropsTheSlide`, `windowsRideTheSharedSpring`).
- **`sync` stacks a plate over its window only in a pass** (#4586),
  and an opening's landing is the one order outside it: a caller of
  `sync` outside a pass hands `restacks: false`, and the plate it redraws
  owes the order to the next pass (`owesOrder`), whose marks re-stack
  after it and which lifts it over a window raised meanwhile. An
  order outside a pass can cover a mark, and costs a WindowServer
  call for every new title (`CellPlateOrderTests`).
- **Its panels order in nowhere in a `makeTestCore` twin**
  (`ordersPanels`), and it orders its panels out in its own
  `isolated deinit` (`OverlayPanelDeinitCensusTests`).
- **An overlay following a plated window rides the plate, decided
  in `FollowSource` by its `standIn` input** (#3814): a sync takes
  the plate's frame over every other input, a tick and an echo
  stand down, and a WindowServer bounds read takes
  `boundsFrame`'s answer unchanged. Every overlay reads the plate
  through the one closure `wireOverlayLeads` hands it, over
  `KiwiCore.overlayStandIn(of:)` and the engine's `plateStandIn`,
  which reads the plates the overlay draws (`standingPlates`) —
  never a plate read of its own; a mark stacks above the plate's
  panel (`OverlayStandIn.panel`), and a plate ordering owes the
  marks a stack (`onOrdered`). The ring takes the frame alone and
  stacks with its window, so its outer stroke stays visible
  beside the plate (`PlateOverlayFollowTests`,
  `OverflowMarkPlateTests`, `CellPlateWiringNeedleTests`). A new
  window overlay takes the same input. The stand-in is the
  settled plate's frame, never a play's flight — the residue
  #3814 records: an opening's overlays wait at the old cell until
  the hold releases, and a cover's move onto the cell as its hold
  releases, ahead of the plate's flight. Following the flight is
  a change of that record first.
