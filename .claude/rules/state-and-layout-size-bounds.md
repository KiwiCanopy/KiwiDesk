---
paths:
  - "Sources/KiwiDeskCore/Tiling/SizeBoundLearner*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+SizeBounds.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+CorroborationProbe.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Retile.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Issue.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Echo.swift"
  - "Sources/KiwiDeskCore/Models/EffectiveSizeBound*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SizeBoundProbe.swift"
  - "Sources/KiwiDeskCore/App/SizeBoundProbeFlight.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ResizeEvent.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutContext*.swift"
  - "Sources/KiwiDeskCore/Tiling/FrameApplier+Ledgers.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Layout.swift"
  - "Sources/KiwiDeskCore/Tiling/KiwiCore+MouseResizeEnd.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ResizeLimits.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutSystem.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingEngine+Stash.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+FloorHeal.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CloseReturnRestack.swift"
---

# App-enforced size bounds

Part of [state-and-layout.md](state-and-layout.md), which holds the
family's shared rules and its index.

- **An app-enforced size bound is learned, never assumed
  (#677).** AX exposes no min/max-size attribute, so the engine
  learns a bound from its own asks: `retile` records each issued
  size and reads the settled, echo-fed state frame as the app's
  answer — the same ask refused with the same answer twice
  confirms a per-axis, PER-ASK `EffectiveSizeBound` entry, and
  **only a SETTLED read may cast either of those two votes,
  with one named carve-out** (#1083). A raw echo seeds and
  refreshes a candidate; it promotes one only through #1049's
  comply-then-revoke pair, where an earlier echo reported the
  window AT the asked size and so proved it took it. Every
  other raw promotion is barred, because an echo reporting the
  pre-ask frame is the same bytes whether the app refused or
  has merely not redrawn yet, and under load the second is
  ordinary for any app. An ask ending in an edge band
  (`Ask.endsInBand`) takes no raw answer at all, the pair
  included, and its off-ask echo owes the settled read instead
  (#4224, `EdgeBandEchoTests`): one such write is several steps,
  so never tell ours apart by their geometry. A new
  `SizeAnswerChannel` therefore
  owes an honest `isSettledRead`, and widening what counts as
  settled re-opens #1083 through that door —
  `SizeBoundBaselineTests` holds all three verdicts (the same
  fixture answered by a settled read, by one echo, and by a
  repeated echo) and is what reds if either term is dropped —
  ENTRIES never generalize across asks (a grid-snapping app
  answers each ask differently; the deliberate exceptions are
  the compliance contradiction sweep, argued on `complied`, and
  the run's planning floor below) —
  while a CORROBORATED bound does, revocably (#1055, owner
  rulings 2026-08-27/28): `consumedWidth/Height` and `explains`
  answer an ask BEYOND `maxWidth`/`minWidth` with that bound —
  re-resolved once through the entry at the bound's own span,
  since the consume rewrites the ask the ladder sees — a
  per-ask entry outranks the generalization for any ask it
  matches, a FORCED (explicit-apply) pass probes past
  corroborated bounds via `LayoutContext.probesBeyondBounds`
  (never widen its producers past `retile(pass: .apply)`),
  corroboration requires asks `corroborationDistinctness`
  apart (a coarse snap's row height beats the entry-keying
  tolerance), and a corroborated ceiling corroborates the
  single floor entry at the same span — the fixed-span lend,
  paired values only. **The corroborating second ask is SENT,
  never awaited (#1439)** — the argument is
  `docs/design-decisions.md`'s entry of that name; what binds
  here: a confirmation arms its probe from `promote`, and a
  second arm site owes the same guards (`promote` is its one
  caller today, unscanned); the retile loop issues it
  only in place of an ask the anchor already answers, never a
  new one and never on a forced pass; it is re-issued once and
  only once its first answer seeded a candidate; a probe's own
  confirmation arms none, and an ask that has had its probe
  stays probed for the ledger's lifetime, since the compliance
  sweep re-confirms an anchor a grid app answers inside the
  tolerance; a PERFORMED probe is decided by the SETTLED read
  alone — `wantsProbe` keeps the settle probe wanted for a
  compliance at a pending probe's ask, `complied` is the one
  site that retires a probe on one, and `observe`'s verdict
  raises the placement the sweep would not send, while the raw
  echo retires nothing, so the emulator's snap-back still
  pair-promotes (`SizeBoundCorroborationProbeLifecycleTests` ▸
  `performedProbeIsDecidedSettled`); and a further baseline
  producer beside the retile
  gate's verdict owes the probe's four terms — a settled
  confirming read, consumed by one issue, killed by any ordinary
  `recordAsk`, checked against the anchor's answer at take
  (`SizeBoundCorroborationProbeTests` ▸ `rawPairArmsUntrusted`,
  `ordinaryAskDistrusts`; the rest of the ladder in that suite,
  its lifetime in `SizeBoundCorroborationProbeLifecycleTests`).
  A new per-window store on the learner joins its lifecycle
  hooks — `forget` and `rekey` discovered by reflection
  (`SizeBoundLearnerLifecycleParityTests`), the tombstone's park
  and revive still by hand. The loop's
  substitution through the explained skip (the `close` half is
  `SizeBoundResiduePlacementTests`'), the forced pass, the
  performed probe's retile on both channels, the pin and the
  placement pass —
  bounded to two, since an echo-quiet pass can confirm the
  answer it issued, and its flag clear afterwards — are
  `SizeBoundCorroborationProbeEngineTests`'; the drain after
  that loop is belt, unguarded. An issue stays out until a
  SETTLED read answers it (#2758): on an ordinary pass the take
  door — the loop's one probe door, never a second beside it —
  carries the issue's ask into every target that still asks a
  span the anchor answers, the loop sends no frame for a
  question already out, an issue an ordinary ask overwrote is
  re-sent at most `maxProbeResends` times, and the answer to a
  frame bent to an issue owes the placement; a new ender of an
  issue answers it through `noteProbeAnswered`
  (`SizeBoundProbeHoldTests`, `SizeBoundProbeInFlightTests`).
  The cap
  consequence softens: an evicted
  ask beyond a still-corroborated bound consumes without
  re-dancing, while evicting the corroborating pair itself
  silently revokes the generalization until it re-learns. The
  argument and the probe evidence are `EffectiveSizeBound`'s
  header and the issue (`SizeBoundGeneralizationTests`,
  `ScrollingFixedSpanCueTests`, `ScrollingBoundRepackTests`)
  — and
  hold a ladder PER ASK up to `SizeBoundLearner
  .maxEntriesPerAxis` (alternating layouts starved a single
  slot, device QA 2026-08-18; keep that cap sized past every
  real producer, because an evicted candidate re-opens the
  starvation) — after which the
  un-forced skip treats the refused target as "already there"
  (ends the endless re-issue) and the layouts place the residue
  (scrolling re-packs, monocle and a lone scrolling window
  center, and the split layouts plate a cell too small for its
  window, [state-and-layout-plates.md](state-and-layout-plates.md);
  `SplitOverflow.placed` places what residue is
  left on the issued frames, #934).
  Outside the layouts that plate — Floating and Scrolling — a SIZING
  reader (`plannedMinSize`) reads a window no smaller than its
  least refusal: the least answer among its entries that
  answered more than `refusalMargin` above their ask
  (`EffectiveSizeBound.refusedFloor`). The
  corroborated reading never emits: keep
  it out of `consumedWidth/Height`, `explains` and `centered`.
  The trade: a window is never asked below its refusal again,
  so only what drops the entry lowers it — a forced pass, an
  eviction, the gesture sweep, a forget — and a refusal learned
  under another layout counts here too. And only
  a SETTLED read — the retile-time gate, the
  settle probe — may clear learning on a compliance (#1049): a
  raw echo's compliance can be the transient half of an app's
  comply-then-snap-back (the Android emulator animates to the
  full ask, holds it ~0.4 s, snaps back), and clearing on it
  wiped the ladder every probe cycle, so "twice in a row" never
  accumulated and the dance re-issued forever
  (`SizeBoundInvalidationTests`,
  `SizeBoundTransientComplianceTests`). Three obligations
  follow. A frame-producing context
  build **threads `sizeBounds`** the way it threads
  `screenNeighbors`, and `travelers` beside them (#3794) —
  `layoutInput` is the site, probes and
  previews rightly omit it (`SizeBoundPlumbingTests`). A path
  that changes a window's size outside the engine's asks **owes
  the ledger an invalidation** — a genuine resize that is no
  user gesture forgets outright, rekey migrates — or a stale bound pins the window
  at a size the app no longer insists on
  (`RetileBoundSkipTests`). A user's resize gesture
  (`isResizeGesture`) owes the sweep instead: the open ask, the
  candidates and the pending probe's issue and baseline retired,
  and only the entries its size contradicts dropped — a forget
  there dropped Grid's cap mid-drag and the press solved against
  a shape the render never drew (#2706,
  `SizeBoundGestureResizeTests`). An unlearning sweep asks
  `EffectiveSizeBound.Axis.isContradicted`, never a floor/ceiling
  comparison of its own. A new per-window learner store answers
  the gesture sweep too (`SizeBoundLearnerLifecycleParityTests`).
  The gate tells our echo from
  that resize by the applier's recently-set stamp (and, past its
  grace, by `ledgerExplainsResize`), so the stamp is written at
  ENQUEUE ahead of the set and AGAIN after it, never only after
  it returns (#1254): an app posts its notification while
  performing the set, and the notification's read reached the
  main actor 57–74 ms after a press, before the per-app queue
  had stamped, so the gate wiped the ask on our own spring's
  first frame — every press learned nothing, the floor was
  corroborated late and only through the baseline arm, and a
  bound already refusing vanished on the next performed ask
  (`FrameApplierStampTests` pins the enqueue stamp,
  `SizeBoundGateNeedleTests` the pair; the measurement is on
  the issue). What that fix leaves is the learner's own latency
  — `docs/accepted-limitations.md`'s split-layout row states
  it. A GONE path (destroy, hide) is the
  #1049 carve-out to #152/#158's destroy-forgets: it takes
  `stashSizeBoundOnGone`, never a bare forget — the believed
  ledger parks in a pid-checked tombstone the same window's
  re-add revives before its arrival retile, because a slow-AX
  app flaps (dropped and re-added under the SAME id seconds
  apart) and a plain forget re-ran the whole learn dance on
  every flap and unhide. `SizeBoundReviveTests` pins both gone
  arms and the stand-downs; a NEW gone path joins the stash
  deliberately, since nothing scans for a bare forget beside
  it. And only the layout loop
  **records asks** — a stash park or float restore is not a
  layout ask, and learning from one keys a bound to a frame no
  layout re-issues. The converse holds too: every frame the
  engine issues retires the open ask (`supersedeAsk`, from
  `applyFrame` and `setFrame`, and from `stash`'s already-parked
  return), and only the loop's `recordAsk` right after its own
  `applyFrame` re-opens one — otherwise a reading of a park, a
  float seed or a restore answers a question the window was
  never sent, the boot race that confirmed half-screen maxima on
  a parked monocle Space (#1694, `StashSupersedesAskTests`).
  Rendering may
  additionally trust an UNCONFIRMED candidate (the overlay pin's
  fallback — cosmetic, self-correcting); geometry never may.
  The ladder is `SizeBoundLearnerTests`; the
  overlay half is [borders-ring.md](borders-ring.md)'s pin row.
- **The settle probe is single-flight per window** (#4139):
  every read answers the newest ask, so two reads of one stale
  frame — a lagging app behind a hold-glide's asks — count twice
  and confirm a bound it never had. A path that wants a settled
  read goes through `scheduleSizeBoundProbe`, which supersedes
  the pending one, never a direct deferral of
  `runSizeBoundProbe` (`SizeBoundProbeFlightTests`,
  `SizeBoundGateNeedleTests` ▸ `probeRunsOnlyFromItsSchedule`).
  A settled read waits on `tiler.framesInFlight` and the grace
  past the last return, never reading past an in-flight block;
  a waiting probe re-arms without superseding and gives up
  unread, logged, at `KiwiCore.sizeBoundProbeMaxRearms`
  (`SizeBoundProbeFlightTests` ▸ `probeWaitsForWrites`,
  `probeWaitsOutTheGrace`, `hungAppGivesUp`).
