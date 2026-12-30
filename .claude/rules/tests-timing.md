---
paths:
  - "Tests/**/TestCore*.swift"
  - "Tests/**/*Clock*.swift"
  - "Tests/**/*Echo*.swift"
  - "Tests/**/*Drain*.swift"
  - "Tests/**/*Grace*.swift"
  - "Tests/**/*Settle*.swift"
  - "Tests/**/*Debt*.swift"
  - "Tests/**/*Watchdog*.swift"
  - "Tests/**/*SleepWake*.swift"
  - "Tests/**/*DeferredTasks*.swift"
  - "Tests/**/*FrameApplier*.swift"
  - "Tests/**/PlacementLedger*.swift"
  - "Tests/**/*Glide*.swift"
  - "Tests/**/*HeldTap*.swift"
  - "Tests/**/PollUntil*.swift"
  - "Tests/**/*TravelerRehome*.swift"
  - "Tests/**/*MouseWarp*.swift"
  - "Tests/**/*FollowFocusIntent*.swift"
  - "Tests/**/*InstantTarget*.swift"
  - "Tests/**/*InPlaceRestart*.swift"
---

# Clocks, stamps and awaited handles

Part of [tests.md](tests.md), which holds the
family's shared rules and its index.

- **A test that reads an age-bounded ledger pins the clock it is
  measured on, never the wall clock.** Three CI rounds have gone
  to this class, each a green-locally test whose stamp aged out
  on a starved runner: the mouse-warp click stamps (#1371, fixed
  by stamping AHEAD), the Desktop settle's departure (#1364,
  backdated against the EVENT), and the frame applier's 1 s echo
  grace, which `TravelerRehomeConsumerTests` read after a retile
  that a 210 s suite had put more than a second behind it
  (#1456). The tell in a test body is a read whose answer
  depends on how long the runner took to reach it —
  `recentInstantTarget`, `didRecentlySetFrame`, any `isRecent(…,
  within:)` — with nothing pinning `now`. The seam rule in
  [tests-machine.md](tests-machine.md) covers it, in one of Core's two
  clock shapes: a `now:` PARAMETER threaded from the handler where the
  write and the read share the call chain the test drives
  (`selfRaiseStamp` — #1371's stamp-ahead, #1364's backdate), or a
  CLOSURE on the type where a stamp lands off another chain — the
  applier's post-set stamps on the AX queue (#1254), the placement
  stamps at the tiler's leaves (#1161), an arrival debt recorded at a
  command and paid at a fold (#2341) — as `FrameApplier.clock`,
  `PlacementLedger.clock`, `ZOrderDrain.now`, `TeardownRestack.now`,
  `FollowFocusIntent.clock` and `KiwiCore.wallClock` do — one clock
  shape per stored type, uptime for a `TimeInterval` stamp and
  `wallClock` for a `Date` one. A handler's `now` and every stamp it
  judges come from the same clock, or a frozen stamp ages against a live
  read (#1852). `EchoClockSeamTests` counts no `ContinuousClock.now` or
  raw `clock_gettime_nsec_np` read, so a ledger stamped on one
  (`DeferredTasks`' burst cap) owes its test a seam, or every real wait
  one-directional: a parked wait seam, and real sleeps only as floors a
  slow runner widens (`DeferredTasksTests`, #3567). Keep the keyboard
  tap's clock and lapse construction parameters with no default, and
  step both by hand in a suite whose verdict waits on a lapse, never
  sleeping past the gap (#3593, `KiwiHubHeldTapTests` ▸ `heldLapse`).
  `makeTestCore` freezes the applier's, the ledger's and the core's wall
  clock (a stamp read in the same test cannot age), and
  `EchoClockSeamTests` holds the host uptime to those seams' defaults,
  every wall-clock read left in Core to its classified register, and the
  freeze to both twins. Leave the held-write clock,
  `FrameApplier.heldNow`, live in both twins: its landings run on the
  live scheduler there, so a frozen clock holds every plate slide and
  pocket landing for good. A suite stepping it pins it together with
  `scheduleHeldLanding` on the applier it builds (#3594,
  `FrameApplierHeldTests`). A frozen clock ties stamps written in
  sequence, so a test asserting which of two raises is NEWER writes
  explicit offsets. A test that wants the EXPIRY moves the clock ahead
  rather than sleeping past the bound — `TilingEngine.echoGraceOverride`
  is the door for a fixture that replaces `animation.apply` and so
  writes NO stamp, never a substitute for moving the clock on one that
  exists. No suite relied on the grace expiring when the freeze landed —
  every `nil` read was "never recorded" or "cleared by the echo" — which
  is what made it safe to pin for everyone rather than per test; a new
  ledger with its own bound owes the same seam, the same pin and a row
  in that census.

## Handles a test awaits

**Three more ways an await on a handle goes vacuous**, beside the stale
one in [tests.md](tests.md) ▸ Async tests, all paid for in
#994 when the drag and Space Bar dwells traded their deadlines
for handles. Each is a property of the handle, so each belongs in
the seam's own doc comment beside what awaiting it does NOT mean.

- A handle its own callback **clears** is nil by the time the
  effect has landed, so read it BEFORE the await — and the
  `!= nil` assertion beside it is load-bearing rather than
  decorative. `await nil?.value` returns at once, so a scheduler
  that stopped scheduling sails through green, and any *further*
  assertion reading that handle (an identity check, say) goes
  vacuously true beside it. Keep the pair a pair.
- A handle that **reschedules** itself says less than it looks:
  awaited from a leg that is not the last one, it completes
  having fired nothing at all.
- A **cancelled** handle completes immediately, so an await on
  one bounds nothing. It proves that timeline unwound, never that
  no other one is still pending — prove that negative by the gap
  (tests.md ▸ Async tests), and read `isCancelled` synchronously for the
  cancel itself.

**A handle exposed only for a test is wrapped in `#if DEBUG`**,
the idiom `NativeSpaces`' overrides already use, so a production
read reds the release build, which the `verify-gate` skill owes such
a change before the merge, rather than waiting for a reviewer to
notice — a doc comment saying "production must not read this" is
not greppable and does not fail anything. Handles exposed before
this rule were not wrapped; a new one takes it.

**A hang is now a hang, and that is the accepted trade.** A poll
recorded an `Issue` and returned, so a genuinely stuck condition
failed one test at its deadline; an await on a timeline that
never completes stalls the run until the job's own timeout,
because `Tests/` sets no `.timeLimit`. Accept it knowingly: the
deadline it replaces was not failing runs that were stuck, it was
failing runs that were merely slow, and no mutation can red the
hang class — so a green suite here does not cover it.
