---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop*.swift"
  - "Sources/KiwiDeskCore/Events/ProcessIdentity*.swift"
  - "Sources/KiwiDeskCore/Events/OwnWindowTiling*.swift"
  - "Sources/KiwiDeskCore/Events/KiwiEvent*.swift"
  - "Sources/KiwiDeskCore/Events/AXReadCoalescer*.swift"
---

# Input: focus reports and window identity

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **The notification path resolves a window from the tracked
  map before asking the app (#1084).** `AXHelper.windowID(of:)`
  is `_AXUIElementGetWindow`, a synchronous MIG round-trip into
  the observed app, and it runs on the thread that delivers the
  `CADisplayLink` callback. Every frame KiwiDesk applies emits a
  move/resize notification, so paying that call per notification
  makes a resize starve its own frame clock: 42 stalls in ten
  seconds of held resize, worst 607 ms, ~37% of main-thread
  samples blocked in it — against 1 stall at 134 ms once the
  arms resolved from `elements[pid]` instead (device,
  2026-08-29). Since #1088 the focus and title arms take the
  same route — a browser storms title changes on that thread,
  every page load and every command — and a new arm on this
  path takes it too: the id from `EventLoop+WindowIDResolution`,
  and every read of the element OFF the main actor through
  `AXReadCoalescer` (#618's shape), delivered after the read
  with the observer and the registration re-checked there.
  The ask is logged (`notify: … asked pid …`) and the focus
  delivery names its read (`focus: w… liveness read …ms off
  main`), so a device trace tells the two paths apart.

  Two properties the map does NOT have, both paid for in
  regressions the same night, so a router owes an answer to
  each:
  - **Liveness.** Asking filtered destroyed elements for free —
    they answer nothing. The map still names a window whose
    entry the destroy sweep has not reached, and the frame read
    that follows answers `.zero`, which folds into state and
    drags the overlays with it. The move/resize arms buy it
    back by dropping a zero frame at delivery
    (`NotificationWindowIDTests`); the focus arm reads a frame
    for exactly that verdict and drops the same way
    (`FocusArmRouteTests`); the title arm drops a FAILED copy —
    `nil`, never the empty string a window can really carry
    (`TitleArmRouteTests`). A new arm states which of the two
    it drops on, or a dead window's stale reading folds into
    state again.
  - **Uniqueness.** The map is keyed by id, so nothing forbids
    two ids pointing at one element, and `Dictionary`'s
    iteration order is undefined — "the first match" is a coin
    flip per notification, and the wrong side moves the wrong
    window. Resolve only an UNAMBIGUOUS match and hand an
    ambiguous one back to the app, which is the party that can
    settle it. A re-key removing its old key first
    (`EventLoop+Tabs.applyTabRekey`) is what keeps ambiguity
    rare; it is not what makes the lookup safe.

  What the hop changes, each held by the suite that drives it.
  **An arm that acts only on a TRACKED window drops a MISS
  rather than asking**, through the one `trackedWindowID` — the
  title arm, registered per window at `track`, so a miss is a
  released window; and the destroy/minimize arm, whose own
  tracked gate an asked id could pass only under a non-equal
  element the map never holds, and whose miss is the COMMON
  case since the focus-change reconcile sweeps a closing window
  first. A consumer of `.windowTitleChanged` that comes to need
  an untracked id owes the title arm its ask back
  (`TitleArmRouteTests`, `NotificationWindowIDTests`). The focus arm keeps the ask for
  a miss, because #21's classification needs the panel's id.
  **The focus read is keyed per APP and rides its own per-app
  lane** (`AXReadCoalescerFocusTests`): `kAXFocusedWindowChanged`
  is a single-valued stream, so a per-window key lets a
  re-report of X dispatch behind Y's read and land LAST, and a
  lane shared with the frame storm parks the report behind
  queue depth × a stalled app's messaging timeout, past the
  wall-clock ledgers its consumers read. **Every gate on a
  focus report is judged at DELIVERY, never at receipt**
  (`FocusArmDeliveryTests`): the #1322 provenance, because two
  apps' reads ride two queues and a slow app's report can land
  after a fast app's activation; and a report older than the
  last focus KiwiDesk COMMANDED is dropped, since the blocking
  read used to serialize the notification ahead of the next
  hotkey and a stale report landing after `focusWindow` dropped
  the scrolling raise —
  `focusWindow` stamps `EventLoop.lastCommandedFocus` for a
  command onto ANOTHER window, after the #1345 refusal, so the
  z-order closing re-asserts (same target) and a refused command
  supersede nothing. **A report the app has since superseded is
  dropped too** (#1930): every report asked for — the focus arm's
  and the activation's — takes a ticket from
  `FocusReportOrder`'s one counter, and one delivered after its
  app EMITTED a newer one is stale. Emitted, never asked: a newer
  report the arm then dropped (a dead element, a shadow, a panel)
  supersedes nothing, or it would discard the activation report
  it raced (`FocusReportOrderTests` ▸
  `droppedNewerReportSupersedesNothing`, `newerReportDropsTheWaitingOne`).
  The gates judged at delivery live beside `reportsFromActiveApp`
  in `EventLoop+FocusReport`, and a new one joins them there.
  The report-reacting re-asserts
  (`+PlacementBounce`, `+AccessibilityReturn`,
  `+MenuBarRevealReturn`, `+FocusEvents`' sibling arm) write no
  stamp BY RULING: each runs inside `handleWindowFocused`,
  restores the focus the report displaced and is bounded by its
  own door, so a stale report meets the arm it would have met
  anyway; a NEW door that moves state focus onto another window
  outside a report stamps, or argues here why not. Priced
  residue: the create fold's spawn focus stamps nothing, so an
  older same-app report landing after ⌘N is corrected by the
  new window's own queued report one read later — in scrolling
  a double pan; stamp at the fold's consumer if a device sitting
  shows it. The #160
  float recheck rides the title delivery, pinned by
  `NotificationArmNeedleTests` because its next read is a
  direct AX call no fixture can answer; that suite also holds
  the whole `Events/` tree to the resolver — its `allowed` map
  the one copy of who may spell `AXHelper.windowID(`, its
  `allowedSeam` map of who may call `resolveWindowID(` directly,
  the blind spot the route suites' log-line channel has — and
  pins the `focusWindow` stamp, which no behavior suite can
  see.
- **Every `.windowFocused` the loop emits comes from the app
  macOS activated last, and a new emitter in `Events/` asks
  `reportsFromActiveApp` or states why it cannot.**
  `AXFocusedWindowChanged` is per-APP: a non-activating panel (the
  `AXSystemDialog` the Claude desktop app's overlay is) empties
  its app's focused window while up and flips it back to the
  main window on close without the app ever becoming frontmost
  (measured, #1322), so the flip is app-internal, and honoring it
  parked the anchor on a window without the system focus until a
  click. The gate reads `lastActivePid`, which the activation
  channel keeps and `stop()` forgets, with `frontmostPID` — nil
  until `armMachineSeams` wires it from the one frontmost chain,
  a wiring `ClickProvenanceWiringTests` needles — standing in
  before the first activation; it DROPS rather than
  holds, and with no reading at all the report stands (fails
  OPEN). Since #1088 the gate is read at the report's DELIVERY,
  after the off-main liveness read (the bullet above says why).
  `FocusReportProvenanceTests` drives the real branch and
  `FocusReportEmitterCensusTests` is the census of emitters. Stated,
  not held: an app that does activate is re-reported by
  `appActivated`'s own focused-window read, which is what closes
  the ordering race on a real cmd-tab — that read may name a lazy
  app's OLD window, and #465 then converges it.
  The #3876 sheet signal emits none and skips the gate: it opens a
  plated window by command, from a report the app sends while
  behind, so KiwiDesk's own close mark stands in for provenance
  (`SheetFocusSignalTests`, `PlateSheetMarkTests`).
- **A pid LaunchServices cannot name is never an identity
  (#1785).** A process an app starts as its own LaunchServices
  child (Orion's second profile) is listed with pid -1 — even
  looked up by its real pid — and its activation announced under
  its parent's pid or none, while the WindowServer and AX know
  its real one (device, 2026-09-29). So a pid ≤ 0 is never read
  as the active app, and an activation announced without one is
  attributed to the unlisted process of its bundle
  (`EventLoop.process(of:)`), which the launch follow and both of
  `appActivated`'s reconciles — the app just left, the process
  itself — key on as a named activation's would; a Core read of
  the frontmost app takes the one `frontmostPIDProvider` chain,
  never `frontmostApplication` beside it; an activation of an app
  with such a process reports no focus of its own, since its
  announced pid's focused window is the parent's even when the
  user chose the child's; **among sibling processes the gate
  counts a report only while LaunchServices calls THAT process
  active, asked by its real pid** (`ProcessIdentity.isActive`),
  a record missing at that moment being no reading, so the report
  stands — a click on the child is announced under the parent,
  which LaunchServices marks active for 25–190 ms first, and the
  inactive profile keeps reporting focus for its real window, 54
  such reports in two sittings that each provoked a placement
  re-assert (device, 2026-09-30); an announced pid naming a
  process's app is the one `EventLoop.names(_:appOf:)`, which the
  gate and the #292 preflight both take; every AX focused-window
  read goes through `focusedWindowID(pid:)`, which names a
  shadow's front-most tracked sibling; and **a focus report
  naming a shadow is dropped at the arm, never mapped onto its
  host** — the twin takes its process's focus as the process
  DEACTIVATES, so the report says where the user left
  (`ProcessIdentityTests`, `ProcessIdentityWiringTests`,
  `FocusedCommandGuardTests` ▸ `allowsOnSiblingForeground`,
  `ProcessIdentitySeamTests` ▸ `focusArmDropsTheShadow`,
  `announcedPidHasOneReading`, `ShadowWindowFocusTests`).
