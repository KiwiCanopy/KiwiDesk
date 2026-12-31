---
paths:
  - "Sources/KiwiDeskCore/Animation/**"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+AnimationPace*.swift"
  - "Sources/KiwiDeskCore/OS/DisplayLink*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+AppWideLive*.swift"
  - "Sources/KiwiDeskCore/Tiling/AnimationSettings*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+RowPan.swift"
  - "Sources/KiwiDeskCore/Tiling/RowPan.swift"
  - "Sources/KiwiDeskCore/Layouts/ScrollPan*.swift"
---

# Animation: the engine, springs and settling

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **An animation length is app-wide, and is read with its switch
  in one place (#3237).** A reader pairing a profile's
  `animations.on_*` switch with an app-wide length goes through
  `AnimationSettings`' `expandSeconds(at:)`, `revealSeconds(at:)`
  or `windowMS(at:)`, never `appWide.animation*DurationMS` beside
  its own switch check, so a gate that joins the length (#3238's
  Reduce Motion) reaches every reader at once. The window engine's
  two cached lengths are written only by
  `KiwiCore.syncAnimationEngine`, reached from
  `animationPaceChanged` on every change of the live app-wide
  values; the engine's own stored defaults are the app-wide
  defaults until the first change, so a default moved on one side
  is moved on both (`AnimationPersistenceTests`).
- **A Reduce Motion gate in Core reads `ReduceMotion.isOn`, and
  `ReduceMotion.kiwiDesk` has one writer (#3238).** The home ORs
  macOS's setting with KiwiDesk's own Off, so a gate that reads
  `NSWorkspace` itself plays motion while the speed preset says Off
  (`ReduceMotionHomeTests` ▸ `oneRead`). The flag is a mirror of
  `appWide.animationReduceMotion`, written only by
  `appWideLiveChanged`, so a second writer would let the two
  disagree (`ReduceMotionHomeTests` ▸ `gatesAreWired`). The GUI
  tree's side is [gui.md](gui.md) ▸ The Reduce Motion gate.
- **The spring integrator must stay inside its stability bound
  (#599).** `Spring.step` is semi-implicit Euler, which amplifies
  instead of damping once the step is large relative to the
  spring's response — so a 60 Hz tick diverged for every duration
  below ~80 ms, and the position ran away to infinity. It
  substeps to stay under `maxStableStep`; do not "simplify" that
  loop away. **If you re-derive the bound, use the real
  condition** — `k·h² + 2·c·h < 4`, i.e.
  `ωh < 2(√(1+ζ²) − ζ)` — not either term alone; `k·h² < 4` is
  the undamped special case and `|1 − c·h| < 1` is necessary but
  not sufficient. The shipped `1/max(ω, c)` is conservative
  against that for every ζ > 0, and **its margin — including the
  minimum, where that minimum sits, and the two shipped springs'
  values — is computed and asserted by
  `SpringStabilityMarginTests`**, which also proves the halving
  is load-bearing by showing the looser `2/max(ω, c)` lands
  outside the bound at the damping the engine ships. Read the
  numbers there rather than from this paragraph. What the numbers
  are *for*: the engine's spring and `DeadEndBump`'s sit on
  opposite sides of which term `max` selects, so neither can
  stand in for the other. Substepping rather
  than a duration clamp because there is one `DisplayLink` per
  monitor at mixed rates and a spring outlives a cross-display
  move — 120 Hz was always inside the bound, which is why this
  reproduced on some machines only.
  **Why it mattered far beyond one janky window:** a diverged
  animation never satisfies `settled`, so it never leaves the
  engine, `activeCount` never returns to zero and `notifyIfIdle`
  stops emitting `onAllAnimationsEnded` — killing the deferred
  focus raise, the z-order restore and the overlay re-sync for
  the rest of the session. Anything new that waits on that signal
  inherits the same exposure, so keep the integrator honest
  rather than gating each consumer — and read the #611 bullet
  below, which is the net for whatever gets past it.
- **Force-settle non-convergence rather than waiting it out
  (#611).** The bullet above is the one *known* way to wedge the
  settle signal; the watchdog in `tick` is the net under it, so
  the next one — a pathological Lua-supplied spring, an
  integrator change — costs one window a jump instead of three
  subsystems for a session. Past `max(5s, min(12 × response, 60s))`
  of motion an animation snaps to its target and leaves the engine
  through `FrameAnimation.forceSettle`, the same exit a clean
  settle and the non-finite net take. Keep it one recovery shape:
  that is the shape already proven to release the signal.

  Three things about it are load-bearing, each with its own
  guard — and the inverse is guarded twice, because a watchdog
  that fires on healthy motion is worse than none:
  `healthyMotionNeverTrips` sweeps the real `animate` path, and
  `slowestHealthySettleIsPinned` covers the same ground with no
  `NSScreen` — the first returns vacuously on a headless host,
  so the second is what keeps the inverse guarded there:
  - **Both terms of the bound**
    (`bothTermsOfTheBoundBind`). Not for the reason it is
    tempting to give: the floor is *not* slack for a slow-AX
    app, because a blocked app costs wall-clock and ages an
    animation by at most one tick's worth. It is a margin
    argument — each term is the thin one at the end the other
    covers, so keeping both is what holds the worst case clear
    of the slowest healthy settle. Neither term alone would fire
    on today's measurements, so this is headroom against a
    future change to the clamp, the mapping or the integrator
    rather than a live fix. **The ratios are computed and
    asserted by `slowestHealthySettleIsPinned`** — do not
    transcribe them back into this file. A ceiling caps the
    multiple, or a spring built with a large response opts out
    of the watchdog entirely (`hugeResponseStillTrips`).
  - **Age is simulated, never wall-clock**
    (`ageIsSimulatedNotWallClock`). `step` accumulates
    `Spring.integratedSpan(dt)`, so a stalled `DisplayLink`
    ages an animation by what it moved rather than by how long
    the display slept. That span deliberately does **not**
    share `Spring.step`'s other refusal (an unusable
    `maxStableStep`): such a spring integrates to a standstill
    without settling, and ageing it anyway is the only reason
    the watchdog can reach it
    (`aFrozenSpringIsStillRescued`).
  - **`retarget` restarts the clock only on a changed target**
    (`retargetResetsAge`, `unchangedRetargetKeepsAgeing`). A
    live make-room drag retargets its siblings for as long as
    the user holds the mouse, so a new target must reset; a
    retile loop re-issuing the *same* placement must not, or it
    blinds the watchdog to the one wedge it could plausibly
    meet in production.

  Two known holes, both accepted rather than overlooked. A storm
  of genuinely *different* targets defers the bound indefinitely
  — indistinguishable from a long drag from inside the engine,
  which sees one retarget and no history, and the first target a
  storm stops on ages normally. Do not answer it with a second,
  non-resetting accumulator: it cannot tell a storm from a long
  drag either, so it only relocates the threshold and buys a
  false snap during the interaction the reset exists to protect.
  If it ever needs a real fix, that belongs at the retile path,
  which can see retiles per unit time. And the
  watchdog is only as live as the clock it rides: nothing ages
  while a display's `DisplayLink` is stopped, so **never stop a
  driver while animations are still resident on its display** —
  that is the precondition the whole net rests on. Stated as an
  obligation on purpose: "every teardown path drains first" is
  true today and nothing keeps it true, so it is the caller's
  job to hold, not a fact to rely on.

  `DeadEndBump` is deliberately outside this net. It feeds no
  global signal (`BorderBumpAnimator` keeps its own map), its
  input space is closed — clamped impulse, constant target, a
  hardcoded spring `SpringStabilityTests` already pins — and
  `flushAll()` is a real, wired escape hatch. Do not widen the
  engine's watchdog to cover it.

  Report both nets through `AnimationEngine.onLog` (wired in
  `KiwiCore+Bootstrap`, asserted end-to-end by
  `AnimationNetLoggingTests`, in `engineLogReachesTheCore` — a
  seam declared and never wired bypasses the sink in production
  while every unit test that sets it by hand stays green). A
  starved FRAME CLOCK is the third reporter under the same
  argument (#1084) and differs in one way that matters: it
  defaults LIVE on `DisplayLinkDriver` rather than waiting to be
  wired, because there are two driver construction sites and a
  bump-only period would otherwise be silent about a stall both
  can see. `AnimationEngine` redirects it to its own sink; it
  does not enable it. A rescue
  that fires silently removes the symptom that made #599
  findable and leaves only a visible jump.
- **A shrinking axis snaps to target on frame 1 unless the
  caller promised `BatchSizing.allSpringSized` (#593), and that
  promise is opt-in, never inferred.** The full argument — why
  the discriminator is "does this pass place any window at its
  final size in one frame" rather than "is this a resize", and
  why the default has to be the pessimistic one — is the doc
  comment on `BatchSizing` itself, which is where a caller
  reaches it. Do not restate **the discriminator argument or the
  default's asymmetry** here or at a call site — that is the part
  which was three prose copies once. Site-specific eligibility
  reasoning (why *this* pass may or may not promise) belongs at
  the site, because it is not in the type.
  Two things worth knowing before you edit this directory:
  a promise is **enforced**, not trusted, at
  `TilingEngine.retile` (a pass carrying `newlyCreatedWindow`
  is forced back to `.mayInstantSize` whatever it asked for),
  and entering `.allSpringSized` from `.mayInstantSize`
  mid-flight must go through `FrameAnimation.reseatSize` —
  a structural shrink renders its target from frame 1 while the
  size springs keep travelling, so the spring is not a claim
  about the window until it is re-seated.
- **The engine names a frame's `FrameWrite`; the applier picks its
  AX calls (#4060).** A frame that starts, ends or replaces an
  animation — the settle, the snaps, a new window's seed — is
  `.whole`, never `.flight`, so a clamp or a drifted origin
  converges. The applier writes a `.flight` frame's size alone
  only at the origin its own last queued write left
  (`writtenOrigins`), so a write that may not end at its origin —
  a size-led one — records none, and a door that writes an
  animating window's frame outside `apply` clears the record, as
  `applyInstant` and `writeAway` do; a new door is review's, since
  nothing scans for one (`SizeOnlyWriteTests` ▸
  `awayClearsTheOrigin`). Every frame reaches the applier and the
  overlays through the one `animation.apply`, so a second engine
  output is the bug.
- **A hand moves windows through `AnimationEngine.hold`, and every
  hold is let go by its owner** (#4515, `AnimationHoldTests`). A held
  frame is an ordinary engine entry that neither steps nor ages, so
  the watchdog never frees it, and while one lives no
  `onAllAnimationsEnded` fires on any screen: deferred raises and
  z-order restores wait for the lift. An owner that can lose its
  lift therefore ends the hold on every other way out
  (`RowPanEndingTests` ▸ `interruptions`,
  `RowPanDoorSeamTests`). A held frame moves and never
  resizes. Its release bounds each window's speed by its remaining
  distance times the spring's rate, and by zero where it has none, or
  one an edge holds overshoots onto the next screen
  (`ScrollPanEdgeTests` ▸ `pinnedKeepsNoSpeed`).
- `AnimationEngine.cancelAll(snapToTargets:)` is a **test drain
  primitive**; production has no global cancel by design (`stop()`
  tears down differently on purpose, `displaysChanged()` covers
  the per-display case, `cancel(window:)` the per-window one).
  Read its doc comment before filing it as dead code, and if a
  lifecycle event ever does want it, wire it deliberately and give
  it a test — an untested escape hatch is discovered not to work
  at exactly the moment it is needed.
