---
paths:
  - "Sources/KiwiDeskCore/AX/FloatDetection*.swift"
  - "Sources/KiwiDeskCore/AX/WindowFacts*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+WindowTraits*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileOffMain*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tracking*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+TransientRetrack*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FloatVerdict*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+PanelButton*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+DrawWait*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+UntrackedFocus*.swift"
  - "Sources/KiwiDeskCore/Events/DrawWait*.swift"
  - "Sources/KiwiDeskCore/Models/AutoFloatReason*.swift"
---

# Float detection and the ignore predicate

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **Float detection reads one plain input, `WindowFacts`, and
  every live producer builds it through `WindowFacts.read`
  (#1883)** — `track`, the float recheck and the list read, held
  by `WindowFactsSeamTests`. A fact detection comes to need joins
  that value rather than being read beside it, because the
  recorded real-app dumps `AXDumpCorpusTests` replays can carry
  only what the value carries. A dump lacking a fact a rule reads
  leaves that rule's column "not decidable", never guessed, and
  the expected table is KiwiDesk's own: AeroSpace's recorded
  verdicts are never read (`AXDumpCorpusTests` ▸
  `readsNoVerdict`). A row starts `.frozen` — today's verdict,
  unjudged — and changing one is a ruling on that app, made in
  its own change, that marks the row `.ruled` with its issue;
  never an edit to make the suite pass. A dump KiwiDesk records
  itself goes under `AXDumpsKiwiDesk/`, never `AXDumps/`, which a
  refresh replaces whole (`AXDumpCorpusTests` ▸
  `oneRowPerDump` reads both).
- **Every reader of the ignore predicate states the title-bar
  button the #2072 escape decides on** — an accessory app's
  raised window with a button is admitted, not ignored, and so
  is Ghostty's among the layer-scoped bundles (#2067,
  `GhosttyButtonEscapeTests`) — and Ghostty's window at the
  modal-panel level with or without one, since its quick
  terminal never takes that level (#2200). An accessory app's
  buttoned `AXSystemDialog` takes no escape, since the process drawing a
  launcher is not stable across releases (#2239). A buttonless
  one on a raised layer is ignored for a regular app too,
  Ghostty's aside, since an app's policy flips while its
  Settings are open (#4082); widen a regular app's ignore past a
  raised, buttonless `AXSystemDialog` only with a ruling on the
  issue (`SystemDialogEscapeTests`). The condition is the one
  `FloatDetection.needsTitlebarButton`, handed the one
  `isRaisedSystemDialog` reading of the window's subrole, which
  every reader asks (`TitlebarButtonWiringTests` the census);
  `FloatDetection.shouldIgnore` and `isBuiltInIgnoredPanel` take
  both with no default, so a new caller decides them, and the
  untracked-focus classifier reads it from the report's element.
  A reader of the visible-panel distrust asks the one
  `EventLoop.showsIgnoredPanel`, which leaves out the gate's
  admitted ids and hands the scan an untracked window's button
  and subrole readers, never `FloatDetection.hasVisibleIgnoredPanel` beside it
  (#2344, `VisiblePanelWiringTests` the door,
  `VisiblePanelButtonTests` the verdict; `CommandBarIgnoreTests`,
  `AXDumpCorpusTests`). The escape
  stops at the screen-saver level (#2069), whose arm takes no
  button, arms the ignored-panel distrust for any app, and
  refuses ADOPTION only: a tracked window rising to it is judged
  through the one `FloatDetection.judgedLayer`, since its sweep
  removal would read as a close (`ScreenSaverLayerWiringTests`).
  A fixed size (#2070) is judged at adoption: a recheck never
  floats a tiled window on a disabled zoom button alone, since a
  sheet can grey it for a moment. The latch is keyed on the
  reason, so every fact folded into `.fixedSize` — Cancel in
  place of close (#2653) among them — is judged at adoption
  only; a fact that must float a tiled window on a recheck takes
  a reason of its own. Judge a raised layer at
  adoption too (#2572): a recheck may keep a raised-layer float
  floating, but must never float a tiled window — or one whose
  verdict a changed guess forgot — on `.raisedLayer`, and
  structure keeps outranking a Float rule, whose label would
  take a raised window's overlay status (#300,
  `RaisedLayerLatchTests`). Never let a recheck float a window on a
  failed read: an empty role or subrole looks like a panel, so the
  verdict stands until a read answers (`FailedFloatReadTests`).
- **A window let go because it became ignored owes a second
  reading and a way back on screen** (#4082). Queue the removal
  recheck on a tracked window's first ignored reading, since
  nothing else may read the app again (`RaisedDialogReleaseTests`),
  and where the ignore gate or `detach(as: .unmanaged)` releases
  a window, call `EventLoop.onWindowLetGo` before dropping the
  element, so a parked one can still be written
  (`LetGoWindowTests`). A new release path for a window that
  stays open and unmanaged calls it too; a shadow's hand-back
  does not, a contentless shell being nothing to bring back.
- **#309's invisible-helper refusal stays a raised-layer rule.**
  A layer-0 window announced at no drawable size waits until it
  draws, at most `DrawWait.cap`, then is adopted, and is left out of
  the float raise (state-and-layout-focus-handover.md, #2840, #3828). Ask that
  wait through `EventLoop.awaitsDraw`, and judge "drawn" in it and
  in the poll through the one `EventLoop.drawnBounds` and the one
  `FloatDetection.drawsVisibly`, never a size test or a second
  reading of their own. Set a window's deadline once: a handover
  never restarts it, and the entry past it is the window's spent
  mark, never `transientRetried`, which is #675's. Keep the poll to
  WindowServer reads, with no AX message, and hand a settled
  window to its app's reconcile, whose `track` judges it
  (`DrawnSizeSeamTests`, `ArrivalAdoptionTests` ▸
  `undrawnAtTheCapIsAdopted`, `handoverKeepsTheDeadline`).
  Refusing such a window at adoption outright is a ruling, since
  KiwiDesk parks windows off-screen there.
