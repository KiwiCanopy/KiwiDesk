---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tracking*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Apps*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+RaiseStandDown*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchRestore*.swift"
---

# Hidden apps

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **A hidden app contributes NO live windows, and the read is
  `appIsHidden` rather than anything in the AX list (#913).**
  ⌘H — and an app hiding itself as its last window closes,
  which is Discord's red X — leaves every window in `kAXWindows`,
  un-minimized, at its last frame, and sends no AX notification
  at all (probed on device 2026-08-21, macOS 26.6.2), so a
  reconcile that only reads the window list keeps tiling windows
  nobody can see. Four obligations.

  **The drop reaches the sweep with an empty `live`** — the one
  path in `reconcile` that does so without reading the window
  list, which does not weaken the abort-before-sweep rule
  in [accessibility-boot-scan.md](accessibility-boot-scan.md),
  because an abort holds a PARTIAL list while "hidden"
  is a total answer about the app. **Adoption refuses a hidden
  app at `track`**, the one door every caller comes through —
  attach's scan, reconcile's sweep, and the created and
  deminiaturized arms — because a rule enforced at three of
  four doors is not a rule; a new adoption site takes that door
  rather than restating the refusal beside itself. **A hidden
  app is still WARMED** though never adopted: #662's promise is
  that a following reconcile warms what attach skipped, and
  both hidden paths return before that warm, so an app hidden
  across boot would meet its first unhide with a cold AX tree —
  which for an Electron app is an empty window list. And **the
  drop reports `.windowHidden`, never a destroy**: the window
  was not closed, so the public `window_destroyed` reason must
  not say it was, and the close-return raise must stand down
  rather than race the frontmost app macOS itself picks
  (`HiddenAppRaiseTests` holds the event classification; since
  #935 the hide is one arm of
  `EventLoop.closeReturnRaiseStandsDown`,
  whose raise site `CloseReturnStandDownWiringTests` pins — a needle,
  because no decision line names which site asked the predicate).

  Do not re-base the drop on the WindowServer's on-screen
  census: it omits a window on another Desktop exactly as
  readily, so it would untrack every window parked on a Desktop
  the user is not standing on (`docs/design-decisions.md`
  ▸ *A hidden app holds no tiles* argues the choice). Note too
  that the backstops differ by direction — `healSweep`'s gate
  opens on that same on-screen census, so it can only ever
  catch a missed UNHIDE, while a missed hide is caught by
  `appActivated`'s reconcile of the app just left.

  **A hidden app's windows are not counted alike everywhere,
  and that is deliberate.** `KiwiCore.readAppWindowCensus`
  (`Commands/KiwiCore+LaunchRestore.swift`) counts them as UP,
  and its docstring argues why at length for #673: it answers
  "what will `activate()` bring back", where a hidden app's
  windows are exactly what is about to reappear, while this
  bullet answers "what occupies a tile", where they are not.
  Do not route Open-or-Focus through `appIsHidden` to make the
  two agree — that re-breaks #673.

  `HiddenAppWindowTests` pins the drop, its `.windowHidden`
  reporting, the warm-while-hidden, the hide/unhide arm and its
  observer guard. The `track` refusal is pinned in
  `HiddenAppTrackNeedleTests` (`SourceScan`), because no behavior
  test can reach it without live AX.
  What `HiddenAppWindowTests` cannot reach is the pair of
  workspace notifications that fire that arm at all: it drives
  the arm directly, with `registersWorkspaceObservers` off so no
  live observer outlives the test, and stays green if either
  registration is deleted. Keep those pinned in
  `HideObserverWiringTests`.
