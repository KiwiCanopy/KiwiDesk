---
paths:
  - "Sources/KiwiDeskCore/Keys/HoldGlide*.swift"
  - "Sources/KiwiDeskCore/Keys/KeybindingManager+HoldGlide*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Resize*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloatMove*.swift"
  - "Sources/KiwiDeskCore/Animation/GlideCommandedBase*.swift"
  - "Sources/KiwiDeskCore/Animation/AnimationEngine+CommandedBase*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+HoldGlide*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SizeLimitPill*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ResizeRefusals*.swift"
  - "Sources/KiwiDeskCore/Commands/ResizeRefusal*.swift"
---

# Input: the held resize glide

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **A held resize chord glides through one tally, one refusal
  funnel and one release channel (#1056, retimed #1082).** Three
  obligations, each with the same failure mode — the feature
  silently stops meaning what it claims while every fake-driven
  suite stays green — and one guard suite,
  `HoldGlideEligibilitySeamTests`:
  - Every command a hotkey fire runs reaches the hold engine
    through the ONE `KiwiCore.execute` wrapper. Eligibility is
    "what the press DID", so a second `dispatchCommand` caller
    runs commands the tally never sees; the suite pins the
    single call site. Since #1082 that wrapper also carries the
    ARGUMENTS, because the glide re-issues the press's own
    `resize` rather than re-running the binding.
  - A new refusal cue on a glidable verb routes through
    `cueResizeRefusal` (`KiwiCore+SizeLimitPill.swift`) — the
    funnel is what ends a held run, so a cue beside it pills
    once per FRAME. A refusal reaching the funnel during a glide
    ends the run uncued, unless a fire or a pressed write's report
    made it (#3017, `HoldGlideRefusalWiringTests`). The suite holds
    every `refuse*` function to the funnel and the funnel as
    the one `borders.onResizeRefusal` caller.
    **A hold can also end with no refusal, through
    `KeybindingManager.endGlide` (#2709):** only for a glide step
    that would push a window into a run, or that meets a weight's
    limit above the floor, each of which is no limit the window
    has. Anything else that stops a window routes through the
    funnel.
    **Since #1258 the funnel also DRAWS, bumps and sounds**, so
    a new refusal adds a CASE and a sentence, never a body: the
    case carries what the drawing decides from (its axis, its
    discriminators), `ResizeRefusal+Rendering` maps case →
    glyph, sentence and the paired second pill, and a `refuse*`
    function names a case and nothing else. The shape earns its
    keep by making a wrong choice READABLE — a sentence chosen
    inside a `refuse*` body was a wrong CALL rather than a wrong
    value, which no test could see, and five review rounds each
    found one. So a discriminator added to a case owes an
    assertion on BOTH its values; `NothingToDivideCueTests` and
    `RefusalCueSeamTests` (▸ the funnel never sounds ahead of
    its drawing) are where those live. The gate on that
    funnel, in `noteResizeRefusal`, is `isFiring`, `isGliding` or an
    armed hold, not
    `isFiring` alone: a glide runs outside any binding fire, so
    dropping the second term leaves the run with no refusal to end
    it, exactly where the hold needs one (`HoldGlideRefusalWiringTests`), and a
    fixed window's report lands in the key-repeat wait (#2994,
    `FixedSizeWindowWiringTests`).
  - The engine arms only when its registrar conforms to
    `HotkeyReleaseReporting` — a hold with no stop channel
    must never start — so a wrapper or replacement registrar
    that drops the conformance turns the feature off with no
    red anywhere else; the suite pins the production default's
    conformance. **The arm additionally refuses when the press's
    own registration did not survive its fire** (#1082): a body
    that calls `bind` mints fresh ids, so no release for the
    pressed id will ever arrive. The repeat ladder caught that
    one layer down, because a tick looked its registration up in
    order to re-fire the binding; the glide looks nothing up, so
    the question is asked at the arm or nowhere
    (`HoldGlideWiringTests`). A run is also bounded by
    `HoldGlide.maxRunSeconds` against a lost release event —
    the #611 force-settle shape, reported through the
    manager's log seam, never silent (the overrun-to-log
    wiring is pinned by `HoldGlideWiringTests`, since the
    seam defaults silent and every machine harness assigns it
    by hand). That bound is spent in SIMULATED frame time,
    accumulated from frames actually delivered, so a starved
    main queue cannot age a hold it never ticked — the same
    idiom the #611 bullet in
    [input-and-animation-animation.md](input-and-animation-animation.md)
    states for the animation
    watchdog. It differs from that bullet in owing a SECOND
    net: the watchdog's clock is the animation's own
    integration, while the glide's is a `DisplayLink` bound to
    one `NSScreen`, which display sleep or a disconnect
    mid-hold simply STOPS. So a wall-clock backstop of the same
    length sits under the frame bound — a net must not depend
    on the thing that died — and it can never truncate a
    healthy glide, since frame time is at most wall time
    (`HoldGlideRunTests` ▸ `wallClockBackstopEndsAFrozenGlide`).
    Keep both, or the primary is unreachable in exactly the
    failure it exists for.

  **The glide's two seams are INVERTED, and take the two-sided
  guard** (`HoldGlideSeamTests`): `applyGlideStep` and
  `startFrames` default inert on `HoldGlide` and are opted into
  live by `KiwiCore+HoldGlide`, because a live default would
  build a `CADisplayLink` on a real screen in every suite that
  arms a hold. The inert default is a working no-op rather than
  a crash, so a deleted wiring is the silent direction — which
  is tests.md's inverted-seam rule, and the reason both needles
  are pinned by exact count rather than by "no strays". The two
  are not equally exposed, and that suite's docstring is the one
  copy of which is which: state the asymmetry there when you
  change either seam, rather than averaging the two into one
  claim here.

  **A glide's writes are INSTANT, on every resize path** (#1082,
  extended to the floating one by #1090). The bit a write
  consults is `HoldGlide.isApplyingGlideStep` (read as
  `keys.isApplyingGlideStep`), set around ONE re-issued command
  and cleared on every exit — never `keys.isGliding`, which is
  the hold's lifetime and answers the per-write question wrongly
  in both directions: an unrelated Lua/CLI/IPC resize arriving
  during a hold would lose its animation, and a hold whose frame
  clock dies would leave the bit stuck on for the session. Who
  may read that scope is pinned by count
  (`HoldGlideSeamTests`), because a reader in the resize command
  file inherits two behaviours at once — write instantly, AND
  stand per-frame work down. Springing a glide frame smooths an
  already-smooth signal and generates the #611 retarget storm
  ([input-and-animation-animation.md](input-and-animation-animation.md))
  deliberately — a changed target every frame is what the
  watchdog cannot tell from a long drag — so writing instantly is
  a safety property, not only feel. **Every glide write is also
  latest-wins** (#3997): pass `latestWins` through `retile` or
  `applyFrame` from the glide-step read (`resizeIsGlideWrite`, or
  `isGlideWrite` where the float paths sample it), never from the
  instant decision, which an aspect-locked press also reaches.
  Without it an app slower than the display queues one set per
  frame and keeps moving after the release (`GlideLatestWinsTests`).

  **What each path measures from is what made this conditional,
  and the floating one needed a record built for it.** A tiled
  path writes a stored ratio, weight or length and re-derives
  geometry from it, so an instant write leaves the next frame's
  base exact. `resizeFloating` measures from a FRAME, and its
  only commanded base was the in-flight animation's target
  (#129/#1056) — which an instant write does not create, and
  which `AnimationEngine.animate` never creates at all under
  Reduce Motion, with animations off, or with the engine
  disabled, since it opens `guard isEnabled, !reduceMotion()`.
  That is why Reduce Motion was the configuration where the
  FLOATING path was worst: at glide rate most frames re-based on
  the same stale echo and 71% of a held resize was lost
  (measured, #1090).

  So a floating write now records what it commanded, in
  `GlideCommandedBase` on the animation engine — beside the
  target it stands in for, so a caller asks ONE accessor
  (`commandedFrame(window:includingHeldGlide:)`) rather than
  branching on which store holds the answer. **A commanded base
  stored here must be BOUNDED at both ends of its life, and the
  two bounds do different jobs — keep both.** Only a glide STEP
  may read it, which is what stops a press measuring from another
  press's record (the #1057 objection that refused the #881
  instant stamp as this base). And it is CLEARED at the start of
  every physical press, which is what stops a record an unrelated
  earlier press left behind being read by a later hold that
  reaches the same window.

  **Hang that clear off the PRESS, never off the glide's end.**
  `onGlideEnd` fires only for a run that actually glided, so a
  tap's record would stand forever; and on the refusal path it
  fires synchronously from inside the command that then records
  (`refuseShrinkAtMinimum` → `noteRefusal` → `cancelRun`), so a
  held shrink parked on a floor clears before the write it meant
  to undo. `HoldGlide.onFireBegan` is the seam, pinned by count
  from both sides in `FloatGlideSeamTests` ▸
  `fireBeginSeamClearsTheFloatingBase`, with the sequence driven
  end to end in `FloatGlideAccumulationTests` ▸ `A stale record
  from an earlier press is not read`. That same suite carries
  the headless net for the INSTANT WRITE — a floating write that
  re-decides its animation beside the call site instead of
  taking `resizeWritesAnimated` reds exactly one assertion in
  the whole tree, and that one is display-gated, so the routing
  is pinned by a source scan as well (guard-prover, 2026-08-29).
  One ruled narrowing: an aspect-locked float's press writes
  instantly too, since a spring's steps land short on mpv and cost
  its ratio (#2973, `FloatAspectJudgementTests` ▸
  `lockedPressIsInstant`). A new resize write path
  inherits the instant write and owes the same two questions:
  what is my next frame's base, and what retires it?
  `move_floating` answers them as `resizeFloating` does, and since
  every press of it writes instantly, it always takes the press
  residue below (#2972, `FloatNudgeGlideTests`).

  Two residues stay, deliberately. A PRESS still re-bases on the
  echo-fed frame where no animation is in flight — the accepted
  limitation `docs/accepted-limitations.md` records, and the
  thing the read gate is protecting
  (`FloatResizeAccumulationTests` ▸
  `instantPathKeepsTheEchoBase`). And the record is NOT
  invalidated mid-hold by the #677 ledger's genuine-resize
  classifier: that verdict is a heuristic, and one false
  "genuine" during a glide would re-base a frame on the echo and
  re-open the defect. The hold is the ceiling instead.

  The product rulings (which verbs glide, the tally, the glide, the
  steps-per-second unit) are argued in `docs/design-decisions.md`
  ▸ "A held resize chord glides"; widen
  `HoldGlide.glidableCommands` only with a ruling of that
  shape, and the set's members must name real commands (the suite
  derives them from the API census, so a §5 verb rename reds
  there).
