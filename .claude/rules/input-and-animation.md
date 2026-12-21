---
paths:
  - "Sources/KiwiDeskCore/Keys/**"
  - "Sources/KiwiDeskCore/Events/**"
  - "Sources/KiwiDeskCore/Animation/**"
  - "Sources/KiwiDeskCore/OS/HyperKeyRemap*.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier+Hold.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceSlide.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeFloating.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatMove.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceTransition.swift"
  # The mouse gestures live in Tiling/; a grab feeds the drag
  # pipeline these rules govern (#4007).
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+ModifierGrab*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd*.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+LateFlick*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/DragCrossingCoordinator*.swift"
  - "Sources/KiwiDeskCore/Tiling/MouseResize*.swift"
  - "Sources/KiwiDeskCore/Tiling/ModifierGrabGeometry*.swift"
---

# Input & animation

Canonical for this subsystem (AGENTS.md §5 indexes it). When
editing here:

- Hotkeys use the **Carbon API** (`RegisterEventHotKey`); the one
  keyboard tap is `KeyboardTap` below (`docs/design-decisions.md` ▸
  *Left and right modifiers are told apart by one keyboard tap*).
  Mouse presses are read through `NSEvent` monitors, save the
  keyboard tap's listen-only mouse-down, which ends a modifier
  tap's count and so must be read on the tap's own thread, in
  order with the modifier changes, and the mouse-down that closes
  an open key sequence (#1871), which must be decided on that
  thread with the keys; both stay on the keyboard tap, never the
  pointer tap. A press that must be SWALLOWED goes through the
  pointer tap below.
- **A gesture reader learns Hyper only from the one `HyperHold`,
  at its chord build (#3407).** Hyper is a Carbon F18 layer, never
  an event flag, so the scroll tap, the pointer tap and the touch
  reader each pass `hyper: hyper.isHeld` at the chord build, and
  the hold is the keybinding manager's, handed to every reader by
  `KiwiCore.wireHyperHold` and from each front to its factory
  (`HyperHoldFactoryTests`). `HyperLayer.isHeld`
  reads and writes that box, so the watchdog and the disarm reach
  it through `hyperReleased`; never keep a second copy of the
  hold, and never a process-wide one, which parallel suites would
  share (`HyperHoldWiringTests`, `HyperHoldSeamTests`). When a
  hold ends mid-gesture the next event decides, as for a lifted
  modifier: add no re-evaluation on the tap thread.
- Use **one `DisplayLink` per screen** (mixed refresh rates).
  Never drive animations from a single global timer.
- Env levers for device QA of this subsystem are **listed and
  explained in [tests.md](tests.md)**, which owns that table.
  Named here only because that file is scoped to `Tests/**` and
  so will not load while you are editing this directory. One
  thing from it is repeated because it changes what you are
  looking at rather than merely adding output:
  **`KIWIDESK_NO_WS_TRACKING` kills a production fast path**,
  forcing the overlays onto their AX fallback for the whole run
  (#596). `KIWIDESK_STRAND_LOG` is inert by comparison — it only
  logs (#47).
- **A drag, scroll gesture or hold-glide step is user motion
  (#804)**, and the motion gate reads mouse quiet and buttons
  through seams `makeTestCore` pins — state-and-layout-passes.md ▸
  Window motion says whose it is.
