---
paths:
  - "Sources/KiwiDeskCore/State/StateCoordinator+EffectiveMembers.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+FloatFocus.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Intents.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+Pocket.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyReach.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+StickyMarks.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ScreenCovering.swift"
  - "Sources/KiwiDeskCore/App/StickyReachOverride.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Sticky*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceMoveBlock.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMoveRefusal.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ScreenMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+ShouldRetile.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+Drag.swift"
  - "Sources/KiwiDeskCore/Commands/ResizeRefusal.swift"
---

# Sticky and native-fullscreen windows

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **The sticky render verdict is DERIVED, never handed in
  (#1225).** `StateCoordinator.stickyRenderSpace(of:)` and the
  three derivations over it — `effectiveTiledMembers`,
  `effectiveMembers`, `floatingFocusCandidates` — read
  `workspaces.activeSpace` themselves. They used to take it as an
  argument, and across 25 production call sites not one wanted a
  different Space: a caller passing something else was never
  configuring the predicate, it was lying to it. #1214 handed each
  display's own shown Space in and every screen's bar was told a
  global-sticky window rendered on it, twice over (the glyph strip, then the
  `+n` tint) before the argument came out. So a new consumer takes
  the verdict as it is, and a site that believes it needs a
  counterfactual frame — "this row as it would look if that Space
  were active" — states what reads the answer, because the one
  site that had that shape was computing a row no layout ever drew
  (`AppliedEffects.RemovedWindow.tiledSlot`, whose contract still
  scopes it to the `focusLost` path where the two coincide).
- **Sticky Desktop reach is a CARRY, never a membership (#1145).**
  `KiwiCore+StickyReach.swift` MOVES every enabled sticky window onto
  the current Desktop of the screen it RENDERS on — from the switch
  handler's one snapshot, and again from the settle as the net — because
  the bridge MOVE is the one membership write macOS applies cross-app
  ([os-private-apis-bridge.md](os-private-apis-bridge.md) owns why the ADD is not
  one). Keep the carry ledgerless: where the WindowServer shows the
  window IS the state, so a pass must stay idempotent for the settle to
  repeat, quit owes no undo, and a change that adds a membership record
  to reconcile is the #1205 shape and is refused. Three more
  obligations. A carry is scoped to the screen the window RENDERS on —
  #445's `stickyRenderSpace`, screen-sticky its home screen and
  global-sticky the active space's — so it lands where the retile draws the window and never crosses
  screens because some OTHER screen switched; the eager pass therefore
  runs AFTER the switch handler activates the arriving Space, and a
  screen on a fullscreen or system space is no carry target (#670). A
  verb that changes who is carried (the toggle, the pin, a profile or
  Settings apply) calls the refresh so its windows come to the user NOW;
  a site that merely marks the visible focused window sticky owes no
  refresh, since a carry onto the Desktop it is on moves nothing. And a
  carried window's vanish at the switch is the event loop's to distrust,
  not this machine's ([accessibility-removals.md](accessibility-removals.md), the carried
  arm) — what this machine owes that arm is the in-flight stamp,
  written by this file alone (`StickyReachDispatchSeamTests` ▸
  `ledgerHasOneWriterFile`): per dispatched move, and from
  `switchDesktop` for every window a switch WE dispatch will carry,
  before any notification (#1213, `StickyReachDispatchStampTests`;
  why the stamp must precede the notification is the carried arm's)
  — and, for a GESTURE switch nothing of ours dispatched, the
  `stickyReachAwaitsCarry` verdict the gate's third arm reads: the
  enabled set AND the compositor hosting the window on the Space
  the handler last filed for a display that now shows another, so
  the destroy that precedes the handler defers and the handler
  finds the window to carry (#1215, `ReachAwaitsCarrySeamTests`;
  the arm itself is accessibility-removals.md's).
  `StickyReachCarryTests` drives the handler, the settle and the
  verdicts through the fake bridge; `StickyReachOverrideTests` the pin.
  **Carry a sticky window only where Lua, the CLI or its pin turns
  the reach on, and a pocket window in neither phase** (#4233): out,
  it holds the global scope and may keep a pin, so the carried set
  excludes it by `pocketPhase(of:)`, never by scope. Give no window
  kind a carry of its own beside that answer, and add
  no Settings row for the toggle
  (`StickyReachCarryVerdictTests` ▸ `startsOff`,
  `StickyReachCarryVerdictTests` ▸ `pocketWindowStays`).
- A **native-fullscreen window keeps its `space.windows` slot
  but leaves both tiled-member derivations** (#670) — a layout,
  navigation or z-order consumer of the tiled members routes
  through `localTiledMembers` / `effectiveTiledMembers` rather
  than re-checking `isFullscreen` at its own call site; a walker
  whose domain is WIDER than the tiled members — one that parks
  floats, or reads `space.focused` — states its own check
  deliberately and says what it decides from it. macOS moved
  the window to its own Space, so a frame-set, navigation step
  or raise aimed at it fights the fullscreen app or yanks the
  user into its Space. Nothing scans for a fresh open-coded
  `!isFloating` partition, so each new site owes the routing
  deliberately — three shipped without it in this rule's own
  change set. **`resize` is such a walker, and it refuses a
  native-fullscreen focus ONCE, ahead of every path, cued**
  (#1298). Full screen is a fact about the WINDOW, never the
  layout — no layout places it, so no store a resize path
  writes is about it — so put the guard in `resize()` before
  the float branch, never per path: a per-path answer is how
  three paths WROTE for such a focus (bsp's no-slot sign
  fallback, stack's `inMaster` fallback, scrolling's
  focus-blind slot write) and moved the NEIGHBOURS while the
  float route refused silently. The refusal is
  `windowIsFullscreen`, never `layoutHasNoResize`, and it
  DRAWS — a pill reaches a native full-screen Space (owner,
  device, 2026-09-07). `resize()` is the keyboard, CLI and IPC
  entry to the `writeCapped*` writers; the MOUSE entry is
  closed by the drag pipeline's slot gate — `handleDragEnd`
  resizes only a window `calculatedFrames` placed, which a
  full-screen one is not — so a new input path to those
  writers, or a relaxation of that gate, owes the same
  refusal. `FullscreenResizeCommandTests` holds the two float
  arms; `FullscreenResizeTiledTests` holds the tiled ones — the
  four writing paths each with a control proving it WRITES when
  the focus is not full screen, monocle's `default:` arm (grid
  rides the same one) with a control proving it cues
  `layoutHasNoResize` there — and the drop gate, with a control
  proving the drop writes. A fullscreen flip
  is a membership change and retiles (`shouldRetile`), and the
  **fullscreen-space verdict comes from `NativeSpaces.isUser`**
  — never from the nil Mission Control number, which cannot be
  told apart from "SkyLight unavailable", where the
  single-space fallback must keep bars and settles running.
  A Desktop move refuses a full-screen window, named or focused, since
  its macOS Space is its own (#2888,
  `DesktopMoveNamedWindowTests` ▸ `fullScreenRefuses`).
  A door that files a window into another Space owes the same
  refusal (#3119): a verb or a drop asks `spaceMoveRefusal` ahead
  of its target, a gate that greys asks the pure
  `spaceMoveBlock`, and a door filing past `moveWindow` — the
  Space Bar spring — asks it beside its sticky arm
  (`MoveToSpaceFullScreenTests` ▸ `namedRefuses`,
  `MoveToSpaceFullScreenTests` ▸ `barRowGreyed`,
  `SpaceMoveDoorSeamTests` ▸ `springAsks`).
  A verb filing a window into the Space a SCREEN shows owes the
  refusal of a screen on a full-screen or system Space, asked
  through `screenShowsUserSpace(on:)`, never a
  `NativeSpaces.currentSpaceIsUser` read of its own (#3117,
  `ShownUserSpaceSeamTests` ▸ `liveReadIsPinned`,
  `FullscreenStandDownTests` ▸ `screenMoveRefusesFullScreen`), and
  files through the one `moveToScreen(_:window:follow:at:)`, never
  its checks one by one, as a row swap's move-over does (#3756;
  review's, since nothing counts its callers).
  `FullscreenLayoutExemptionTests` pins the membership half and
  `FullscreenStandDownTests` the verdict and the gated surfaces;
  the argument lives in `docs/design-decisions.md`. **The
  `windowIsFullscreen` refusal closes the class, not one
  cause**: a focus
  `activeSpace.focused` names that `effectiveTiledMembers`
  drops is floating (its own branch) or full screen (refused),
  and never an elsewhere-rendering sticky — `stickyRenderSpace`
  reads the active Space for `.global` and the home display's
  shown Space for `.display`, which `activeSpace(on:)` answers
  with the active Space whenever it lives there, so an ACTIVE
  home keeps its own sticky (#1301,
  `ActiveHomeStickyMembershipTests` ▸
  `activeHomeKeepsItsSticky`, with the hidden-home drop as its
  control). A new way for the active Space to drop a member it
  can hold as `focused` owes one ruling in `resize()` ahead of
  every path — a refusal like full screen's or a branch like
  floating's — never a per-writer answer, so the writers'
  `tiled.contains` stays a construction net rather than a served
  case.
