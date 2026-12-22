---
paths:
  - "Sources/KiwiDeskCore/OS/**"
  - "**/SkyLight*.swift"
  # Not an AX rule: this one file holds the sanctioned
  # `@_silgen_name`, so the carve-out below has to arrive with the
  # rule it excepts. `accessibility.md` is silent on it, so a
  # reviewer loading only that file would see neither. Pinned to
  # the file, not `AX/**`, which would tell every AX editor that
  # private window-server rules bind their file. `InstructionPinTests`
  # fails if the pin stops resolving.
  - "Sources/KiwiDeskCore/AX/AXHelper.swift"
  # The one private AppKit method KiwiDesk answers (#2569): its
  # home sits in Bar/, so the bullet below must arrive there.
  - "Sources/KiwiDeskCore/Bar/GlassActiveAppearance.swift"
  # The desktop's hand-over drives SkyLight from here (#3848).
  - "Sources/KiwiDeskCore/Commands/DesktopKeyHandOver.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopKeyReturn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopYield.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+DesktopKey.swift"
  # The switch picks the bridge or the key press here (#3931).
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
---

# OS layer — private SkyLight/CGS APIs

Canonical for this subsystem (AGENTS.md §5 indexes it). When
editing here:

- Resolve private SkyLight/CGS symbols at runtime via `dlsym`
  (`SkyLight.swift`). **Never** link them with `@_silgen_name` — a
  linked symbol that disappears in a macOS update crashes the app
  at launch; a failed `dlsym` lookup returns nil and falls back.
- One symbol is exempt, and the exemption does not generalise:
  `_AXUIElementGetWindow`, linked with `@_silgen_name` in
  `AX/AXHelper.swift`. It is a stable Accessibility symbol, not
  SkyLight/CGS — the crash argument above is about the private
  window-server surface, which churns across releases. Do not read
  it as licence for a second linked symbol, and do not "fix" this
  one to `dlsym`.
- An AX message in `OS/` (`WindowControl`'s writes) runs inside
  `WorkMeter.shared.ax { … }` like every other in Core — the
  argument is [accessibility.md](accessibility.md)'s, and
  `WorkMeterAXSeamTests` reds a bare call (#1508).
- **Every** private fast path must have a public-API fallback
  (`AXUIElement`). No fallback = not acceptable — with one
  carve-out, which is not a loophole: where macOS exposes a
  capability ONLY through the private surface, there is no
  fallback to write, and the code **refuses** rather than
  synthesizing a substitute (a Desktop move refuses when
  `canMoveToDesktops` is false). Absent is allowed; faked is not.
  The ruled exceptions are below: the Desktop switch's press of
  macOS's own shortcut (#3931) and the move of an app's one window
  (#3943); a further one is a ruling of its own.
  `docs/design-decisions.md` ▸ *The
  window-management bridge is not a SIP escape hatch* argues
  which private surfaces may be adopted at all.
- Never disable SIP, and never ask the user to.
- **Another app's window cannot be transformed, faded or
  captured from here** (measured 2026-09-16 for #1391):
  `SLSSetWindowTransform` and
  `SLSSetWindowAlpha` on a foreign window perform and apply
  nothing — #884's performed-not-applied shape — and its live
  pixels need Screen Recording, which KiwiDesk does not ask
  for. A feature that animates a real window's pixels starts
  from that, not a re-probe.

## The WMBridge operation classes (#884/#889)

SkyLight's `SLSBridged*Operation` classes are an ObjC surface,
not C symbols, so the `dlsym` discipline extends to them as
class lookup. Present on macOS 26.6.1 (25G76, observed
2026-08-18); no earlier build has been probed, so no doc names a
first version. Gate on `WMBridge.isAvailable`, which needs a
bridged read to ANSWER, never on a class resolving: 27.3 resolves
every class and refuses every operation (#3931, below).
Every one of the following binds whoever touches them:

- Resolve a class by name at runtime, `NSClassFromString`
  after the framework's `dlopen`, and treat a nil lookup as
  **the capability being absent** — every entry point answers
  nil or false, none traps, and a result object that no longer
  declares the key being read answers nil too (`WMBridgeTests`
  ▸ `absentCapabilityDegrades`, `missingKeyDegrades`; #889
  item 8 proved the nil on device against three fake names
  with the real class as the control). Never declare the class
  in Swift or ObjC to link against it.
- Reach the bridge ONLY through `WMBridge`
  (`OS/WMBridge*.swift`). The bridge's strings —
  `WMBridgeSeamTests`' needles, the class prefix and the
  dispatch selector among them — are each spelled once, in the
  wrapper's core file, which that suite pins by exact count
  across both source trees; a full class name anywhere else is
  a hit, because the wrapper joins the prefix to short
  operation names at lookup.
- **macOS 27.3 closed the bridge; never route around it through
  `invokeFallback` (#3931).** WindowManager rejects every bridged
  operation (`Rejecting bridged window management operation` in its
  log), so `performWithWMBridgeDelegate` answers nil.
  `invokeFallback` sends the request to the WindowServer directly.
  Probed 2026-12-15 on 26C62, and read back: the reads answer and
  the caller's own window moves, but another app's window stays
  (also from a signed, Accessibility-trusted caller), a Desktop's
  values are not written, and a switch moves the pointer while the
  hide does nothing, which is #1023's half-switch. So an answering
  fallback read must not make `isAvailable` true
  (`WMBridgeTests` ▸ `availabilityNeedsAnAnsweringDelegate`). Re-probe the
  foreign move and the hide on a later macOS before adopting it.
- **Where the bridge refuses a switch, press macOS's own "Switch
  to Desktop N" through the one `DesktopKeyPress`, never a key of
  your own (#3931, owner 2026-12-15).** Ask `canSwitchDesktops`
  before a switch, `canMoveToDesktops` before a window move, and
  `canDriveDesktops` before a carry, a hop or a stamp: the last is
  the bridge alone. Pick the route by
  `canDriveDesktops`, never by what `setCurrentSpace` returns: an
  async operation macOS refused still reports that it performed
  (`DesktopKeySwitchTests` ▸ `deafBridgeIsNotAsked`). On the key
  route hide no origin, owe no Desktop cue (`DesktopKeySwitchTests`
  ▸ `owesNoCue`), and give anything timed on the switch
  `DesktopKeyPress.settle`, since macOS slides first. Send one press
  at a time: macOS drops a switch pressed before the last one arrived
  (`DesktopKeyPressTests` ▸ `laterPressIsHeld`). Turn off only
  a shortcut KiwiDesk turned on, land every press at a stop
  (`DesktopKeyPressTests` ▸ `coreStopRestores`), and record the
  shortcut as owed BEFORE turning it on, clearing it only on a
  turn-off macOS took: macOS keeps a shortcut on past the death of
  the process that turned it on (measured 2026-12-15, macOS 27.3;
  `DesktopKeyPressTests` ▸ `paysAKilledRun`,
  `DesktopKeyPressSeamTests` ▸ `startPays`). Mark a
  posted event with `DesktopKeyPress.eventTag`, which the keyboard
  tap passes untouched (`DesktopKeyPressTests` ▸
  `tapLetsThePressThrough`). Construct the press in `DesktopMemory`
  alone and set a symbolic hotkey nowhere else
  (`DesktopKeyPressSeamTests` ▸ `onePressOneSetter`). Keep the press
  pinned unavailable in both `makeTestCore` twins: a live one
  switches the developer's Desktop.
- **Where the bridge refuses a move, assign the app through the one
  `AppDesktopMove`, and only for an app's one window (#3943, owner
  2026-12-16).** `SLSProcessAssignToSpace` takes every window of the
  process (measured 2026-12-16, macOS 27.3), so ask
  `moveTakesOtherWindows` before `sendToDesktop` and refuse a busy
  app (`DesktopAppMoveTests` ▸ `secondWindowRefuses`; its callers
  are `DesktopAppMoveSeamTests`'s). Follow each
  assignment with one to Space 0, or the app's later windows open on
  the Desktop it was sent to (`DesktopAppMoveTests` ▸
  `movesAndReleases`). Never read its status as proof that a window
  moved (measured 2026-12-16). Never send KiwiDesk's own process,
  whose bars would go along (`DesktopAppMoveTests` ▸
  `strangersDoNotCount`). Keep it pinned unavailable in both `makeTestCore` twins.
- **Performed is not applied.** An asynchronous operation
  returns void; a synchronous one returns a result object even
  when the WindowServer silently declined — edge reservation
  performed under every mask and moved nothing (#889 item 6),
  and `CopyManagedDisplaysOperation` performs and answers nil
  (26.6.1, observed 2026-08-25). A caller verifies a write by a
  re-query or by state it owns, and never by the wrapper's
  return value. The census the re-query reads stays
  `NativeSpaces`' — one reader of the display/spaces model.
- **Multi-membership is not available: `AddWindowsToSpaces`
  performs and applies NOTHING (#1145).** Device-probed
  2026-09-01 on macOS 26.6.2 — our own window and a foreign
  app's, every argument shape (`NSArray` of `NSNumber`, `NSSet`),
  against every non-current Desktop — and verified against the
  compositor's own on-screen census (`CGWindowListCopyWindowInfo`
  plus `SLSGetActiveSpace`): the operation reports performed
  every time and the window is present only on the Desktop it
  physically lives on. #889 item 5's "visual truth test" that
  read as working was the #1023 gesture-compositing artifact —
  both Desktops render at once for ~1 s of a swipe — and a
  pointer-write switch does not reproduce it; the same item's
  finding that `CopySpacesForWindows` never reports a second
  Desktop still stands, and is now explained rather than a lie.
  So a caller asserts no second membership and keeps no ledger
  of one; the wrapper's `addWindows`, `removeWindows` and
  `spaces(for:)` stay as the re-probe surface with no
  production caller but the `self_test` read of `spaces(for:)`
  (#1889), and a new call site reds in
  `WMBridgeSeamTests`' per-file spelling map. **The MOVE
  (`MoveWindowsToManagedSpace`) is the one membership write
  applied cross-app** — `move_to_desktop` ships on it, and
  sticky reach CARRIES on it at each Desktop switch
  ([state-and-layout-sticky-fullscreen.md](state-and-layout-sticky-fullscreen.md)). A future macOS
  that applies the ADD earns a re-probe with the census as the
  witness, never a re-read of item 5.
- **No SkyLight ORDER applies to an AppKit-owned window
  (#1962).** Probed 2026-10-05 on macOS 27.0.1 with the stack read
  back from `CGWindowListCopyWindowInfo`, in the same run-loop pass
  and after it: `SLSTransactionOrderWindow` committed with
  `SLSTransactionCommit`, `SLSOrderWindow` (which returns 0) and
  `SLSTransactionOrderWindowGroup` with a plain commit all left an
  `NSPanel` where it was. AppKit's own `order(_:relativeTo:)` makes
  that group call with the same arguments, commits through
  `sls_transaction_commit_ca`, and applies it through
  `SLSWindowBridgedOrder`. A SkyLight MOVE of the same panel
  (`SLSTransactionMoveWindowWithGroup`) does apply (#1956). So an
  own window is re-stacked through AppKit, and Core resolves none
  of those order symbols (`BorderOrderCensusTests`).
- **A SkyLight C-symbol write is verified the WMBridge way too:
  by a live re-query a no-op would fail** — `BorderPanelMoveLiveTests`
  for the move, `BorderStackingTests` ▸ `reorderMovesTheRing` for
  the order — never by its status, which means nothing, and never
  by a device check a no-op passes as well. #1925's re-stack was
  "device-checked" and moved nothing, because a ring that never
  moves still starts out behind its window.
- **The per-Desktop window list is one `dlsym` symbol, read
  through one builder, reached through one seam (#1146).**
  `SLSCopyWindowsWithOptionsAndTags` (`SkyLight+WindowCensus.swift`,
  whose docstring carries the option semantics and the device
  measurement — read them there, never restate them) answers
  which windows a native Space hosts from a foreign connection.
  `NativeSpaces.desktopCensus(spaces:)` is the one builder,
  intersecting the per-Desktop lists with the layer-0 owner map
  `AXHelper.allNormalWindowOwners()` reads; a production
  consumer reads it ONLY through `DesktopMemory.readCensus`, the
  one door a test pins too (`DesktopCensusTests` the builder,
  `DesktopCensusSeamTests`, whose
  `testCorePinsEveryDoor` holds that `makeTestCore` pins it and
  the per-window `readWindowSpace` to "no compositor"), because
  the builder reads the host's WindowServer under a suite. Boot
  names the owner of each restored filing it keeps from the owner
  map, without the census, once per boot, through
  `DesktopMemory.readWindowOwners`: read that door for who
  owns a window, never for whether one exists, since a closed window
  lingers there. `JumpState.knownWindows` is the one ruled existence
  read; a new reader of the map is a ruling here (#4042,
  `DesktopCensusSeamTests` ▸ `ownerListHasOneReader`,
  `ownerMapReadersAreRuled`). **Nil is absent, never
  faked**: a consumer answers a nil census with its pre-#1146
  behavior (`AwayLedgerTests` ▸ `noCensusIsNoVerdict`,
  `AwayBootSeedTests` ▸ `noCensusSeedsNothing`,
  `LifecycleReasonTests`' `.unknown` clauses), and a new
  consumer owes that clause. The per-window symbol
  (`SLSCopySpacesForWindows`) has THREE ruled doors and no fourth
  (#1410, #2968): the census's `SkyLight.windowSpace` behind
  `DesktopMemory.readWindowSpace` — the classifier's hosted/gone
  reading — and two over the `SkyLight.windowSpaces` list, which
  ask a different question (is any host shown): the raise gate
  per window behind `KiwiCore.windowIsOnShownDesktop`, the heal
  stand-down in a batch behind `DesktopMemory.readOffShown`.
  `DesktopCensusSeamTests` ▸ `rawWindowSpaceReadHasRuledCallers`
  pins every door's sites and the symbol's one spelling, and each
  door's default binding has its own guard (`rawHostReadHasOneHome`,
  `batchReadIsPinned`). Two readings that must not be
  confused: **"gone" is the SPACE LIST being empty**
  (`SLSCopySpacesForWindows` answering `[]`, or the id on no
  Desktop's list) — never absence from
  `CGWindowListCopyWindowInfo(.optionAll)`, for the reason on
  `allNormalWindowOwners`' docstring. And the census is
  downstream of the removal: the sweep never reads it
  ([accessibility-removals.md](accessibility-removals.md)).
- **A public window-list read can stall the main actor from any
  thread (#2531).** `CGWindowListCopyWindowInfo` first waits for
  WindowServer to take this process's pending window updates, and
  holds the connection lock while it waits; a main-actor
  CATransaction commit then waits on that lock — ~500 ms per read
  while a slow app held WindowServer (sampled 2026-10-26). So
  moving such a read off the main actor does not take it off the
  main actor's path: a per-window layer reads `SLSGetWindowLevel`
  (`FloatDetection.windowLayer(of:)`, `layerReader`, the public
  read their fallback), as does the raise gate's on-screen flag
  (`FloatDetection.isOnScreen`; why it takes two SLS reads is
  `SkyLight+WindowVisibility.swift`'s docstring). **A per-window
  read standing in for a public one whose consumer abstains on
  nil answers nil wherever the public read has no entry, never
  only its value**: the raise gate abstains on nil, and a SkyLight
  `false` there turns that into a refusal
  (`WindowVisibilityReadTests`, `RaiseGateOnScreenSeamTests`).
  A new whole-list read states its
  cadence and why no per-window read answers it. Every public
  list read goes through `WindowListRead.copy` with a site name,
  which logs a read past 50 ms with its site and thread, so a
  stalled turn is attributed to the read that held it
  (`WindowListReadSeamTests`, `WindowListReadTests`; #2634). The
  line writes through its own `Logger`, since reads run off the
  main actor and `KiwiCore.onLog` is `@MainActor`; a sibling read
  of the same class (`CGWindowListCreate*`) takes the door too.
- **WindowServer's window create/destroy notifications are a
  WAKE-UP, never a source of truth (#1877).** Codes 1325/1326
  through `SLSRegisterNotifyProc`, window id at payload offset 8
  (probed 2026-10-06, macOS 27, recorded on #1877); what a hit
  may do is [accessibility-heal.md](accessibility-heal.md)'s. **The main
  connection's event port has ONE owner, `SkyLightEventPort`**,
  and every notify-proc consumer registers its codes through it
  and drains through it, never through a second `CFMachPort` on
  the same port: a proc hears nothing until the port is drained,
  and a second port splits the drain
  (`SkyLightEventPortSeamTests`).
- **The space-pointer write performs no transition (#1023).**
  `ManagedDisplaySetCurrentSpaceOperation` moves the pointer and
  composites the target's windows, but never hides the origin's
  — both Desktops render at once until a genuine gesture
  completes the swap, while EVERY pointer read
  (`SLSGetActiveSpace`, `SLSManagedDisplayGetCurrentSpace`, the
  managed-display plist) reports the switch landed within
  ~120 ms, so no re-query on this surface can see the difference
  (device-measured 2026-08-26, macOS 26.6.2, both displays, both
  a Dock-hidden and a bridge-hidden target). A switching caller
  therefore pairs an ACCEPTED set with
  `WMBridge.hideSpaces([origin])`, origin read from the same
  snapshot that resolved the target — set-then-hide measured as
  a complete switch — and the deferred pointer re-query verifies
  only that the set was not dropped (`DesktopCommandTests`,
  `DesktopSwitchGuardTests`).
  The bare C `SLSShowSpaces`/`SLSHideSpaces` are silent no-ops
  from a foreign process; the bridged operations are not.
- A bridge-driven Desktop switch reaches KiwiDesk through the
  SAME `NSWorkspace` notification a swipe does — observed on
  device 2026-08-25, `focus_desktop` producing the target
  Desktop's window census — but that notification fires on the
  POINTER moving, which can precede the moved window's
  composite, so its reconcile may run before the window is
  listable (device-traced 2026-08-26, the "ignored until
  minimized" report: the adoption heal then quiets the id as a
  permanent mismatch). A verb that moved a window somewhere
  hidden therefore owns its own bookkeeping either way: the
  no-follow `move_to_desktop` reaps the window it sent away,
  stamps the switch window so the removal reads as `vanished`,
  and stamps the move latch (`DesktopCommandTests`); the FOLLOW
  folds the departure eagerly — state AND the event loop's
  element registration, or every later reconcile treats the
  window as already known — and arms a reveal reap the heal's
  quieting cannot gate (`DesktopSwitchGuardTests`). The #1023
  bullet's deferred re-query stays a drop diagnostic that only
  logs.
- The bridge dispatches only while **AppKit is genuinely
  loaded** (#884's bisection): free in the app, binding on
  every harness — under `swift test` every bare read answers
  the deaf false and `isAvailable` caches it for the process.
  So a test reaches `WMBridge` only through
  `classResolverOverride` (`WMBridgeSeamTests` ▸
  `testsReachTheBridgeThroughTheSeam` refuses a test file that
  spells `WMBridge.` without it), and a CONSUMER in `Sources/`
  reads the bridge at a wiring site listed in that suite's
  `allowed` map — a stored value the GUI consumes, never a read
  inside a view `body` — so a GUI suite rendering the view
  cannot reach the live bridge through it unseen. Proving the
  bridge on a device means a standalone binary with AppKit
  genuinely linked (#889's recipe); the repo carries no script
  for it.
- `WMBridge.isAvailable` is the capability predicate a GUI
  gate reads — true only when a synchronous read ANSWERS, not
  merely when the class resolves (`WMBridgeTests` ▸
  `availabilityNeedsAnAnsweringDelegate`); what a gated surface
  does with a false is `gui.md`'s.
- A custom key written into a Desktop's store leaves under
  `WMBridge.valueKeyPrefix`, which the wrapper applies itself
  to the BARE key a caller passes and strips again in
  `stamps(of:)` (`WMBridgeTests` ▸ `storeKeysAreNamespaced`,
  `stampsRoundTrip`) — the store is Apple's own dictionary
  (#889 item 3). The prefix is a STORED value the WindowServer
  persists (item 3 again), so §5's crossing rule binds it: a
  change to the string owes a one-shot re-stamp of every
  Desktop carrying the old one, never a reader lenient to both.
- **A Desktop's value dictionary IS a record macOS persists**,
  and that — not the bridge — is what makes an identity stamp
  work (#1147, measured on the owner's Mac 2026-09-03, two
  unplug/replug rounds). A key written through
  `SpaceSetValuesOperation` lands in
  `~/Library/Preferences/com.apple.spaces.plist` beside Apple's
  own `id64`, `type`, `uuid` and `wsid`, and macOS round-trips
  keys it does not recognise. Three consequences, each measured
  rather than reasoned:
  - the stamp survives logout, reboot and an OS update (the
    2026-08-18 canary, still on Desktop 1 sixteen days later);
  - it survives an unplug, which APPENDS a screen's surviving
    Desktops to the remaining one at new numbers, containers
    intact;
  - it survives the replug REBUILD. The first Desktop of an
    unplugged screen fuses into the current one and its
    container dies; on reconnect macOS mints a **new `id64`**
    and restores the archived record — our key included — onto
    it (1452 → 1454 → 1456 across two rounds). **So `id64` is a
    runtime handle, never an identity**, and a durable map must
    not key by it.

  What this leans on is undocumented: that macOS keeps unknown
  keys in that record rather than filtering them. Write no code
  that would break if it stopped. As of #1147 nothing does: a
  Desktop that comes back unstamped is marked unstampable for the
  session and every consumer falls back to its Mission Control
  number, which is the pre-#1147 behaviour.
  Degrading to the status quo is the design's answer here;
  keep it that way.

  Apple's own `uuid` is persisted identically and IS stable, and
  is still not usable: it is `SpaceCopyName` — the Desktop's
  name — so naming a Desktop would move it, and it is EMPTY on
  the primordial Desktop. Never write it.
- **A private AppKit method KiwiDesk answers is spelled once, as a
  `privateSelector`, added at runtime to the panels its home lists,
  never to `NSPanel` itself** — the glass's key-window look, on
  the panel classes `GlassActiveAppearance.classes` lists, where
  an `ActiveGlassPanel` answers its own `wearsActiveLook` on every
  ask (measured on macOS 27, 2026-10-23/24;
  `GlassActiveAppearanceTests`). Its fallback is that a macOS
  no longer asking leaves the added method uncalled, so the glass
  draws as it would anyway; it owes a `self_test` row like a
  symbol (`PrivatePathCensusTests` reads the spelling).
- **Every private path is a `self_test` row (#1889).** A new
  `dlsym` symbol is a `PrivateSymbol`, its name spelled once at
  the lookup, and owes a row in the `selfTestProbes` of the home
  that resolves it, named and judged by that `PrivateSymbol` —
  never looked up again, and the function pointer stays as
  private as it was (`PrivatePathCensusTests` ▸
  `catalogMatchesTheSource`, `nameIsSpelledOnce`). A new bridge
  operation is a `WMBridge.Operation` case, which `make` takes
  and the probes enumerate.
  - A READ is called and judged against a second reader where
    one exists (`works`), since performed is not applied; where
    none does it reports `answered`, liveness only, and its row
    says so in a comment.
  - A WRITE — or a read whose call would take something
    KiwiDesk needs — is looked up and never called, so the
    default run touches no window, Desktop or setting. Which
    paths the run calls is a pinned roster, so a reclassified
    write reds: the C ones in `PrivatePathCensusTests` ▸
    `cReadRosterIsPinned`, the bridge's in
    `PrivatePathSelfTestTests` ▸ `readRosterIsPinned`, and a
    bridge write dispatched from inside a read's verification in
    `PrivatePathSelfTestTests` ▸ `writesAreNeverDispatched`.
  - A row reads a topology fact (the active Space, the Spaces)
    straight from `NativeSpaces` only when it checks that symbol;
    any other row takes it through `PrivatePathContext`, which
    `KiwiCore+SelfTest` fills from the core's topology, so a test
    pins it on the context (#4171, `SpaceReadSeamGuardTests` ▸
    `osReadsHaveRuledHomes`).
- **macOS's Displays arrangement is written only on the user's
  yes, and only through `TilingEngine.writeArrangement` (#2756).**
  The write is public CoreGraphics and lands `.permanently`, so it
  outlives the process: nothing writes it at launch, on a screen
  change or after sleep, and a new writer goes through that seam,
  which `makeTestCore` pins to a refusal beside `readArrangement`
  (`ScreenShiftEdgeTests` ▸ `doorsTakeTheSeams`). A write is
  verified by re-reading the bounds, as above.
- **The desktop takes the key through `DesktopKeyHandOver` alone
  (#3848).** Its event records have an undocumented layout and their
  status proves nothing, so re-read which window holds the key. A key
  that did not land falls back to activating Finder
  (`DesktopKeyHandOverTests` ▸ `fallsBack`); a missing symbol goes
  there at once, its log line naming the piece. Only the desktop's own
  name is a landing: an app that names nothing has let go without
  taking it (`nothingIsNoLanding`), and one that did not answer proves
  nothing, so with Finder in front it activates nothing either, which
  could key a hidden window (`DesktopKeyHandOverTests` ▸
  `silenceIsNoLanding`). Keep the answers apart in
  `AXHelper.desktopKey`.
  Post the release of Finder's own key window only where Finder has
  one, and follow it with a take, or Finder is left with no key
  window; a window that took the key in the gap keeps it, and a newer
  hand-over answers for what the one it replaced already did
  (`DesktopKeyHandOverTests` ▸ `releaseComesFirst`, `movedOnInTheGap`,
  `clickedInTheGap`, `replacedInTheGap`, `replacedThenLeft`,
  `replacedBehindTheSwitch`). End the debt (`owed`) only where a window
  took the key or the give-back ran, since the hand-over's own restore
  reads it (`DesktopYieldEchoTests` ▸ `goneWindowKeepsTheDebt`).
  **Give the key back to the window it came from once another app is
  in front**, through `returnDesktopKey(leftFor:)`, or ⌘Tab to Finder
  ends on the desktop. Use the public AXMain write: no event record
  undoes the take (macOS 27.2, 2026-12-12). Both writers of Finder's
  key window stay on `DesktopKeyHandOver`, each waiting for the one it
  finds running, since a give-back beside a hand-over keys the hidden
  window; never write while Finder is in front, nor once its key moved
  to another window or Finder did not answer (`DesktopKeyReturnTests`
  ▸ `waitsForTheHandOver`, `newerHandOverStops`,
  `appInFrontKeepsTheDesktop`, `pickedWindowKeepsTheKey`,
  `silenceKeepsTheDebt`; `DesktopYieldSeamTests` ▸ `giveBackIsWired`).
- **Core reads the Space topology through its own
  `desktopMemory.topology`, never a static `NativeSpaces` reader
  (#4171)**, and the GUI through `KiwiCore.desktopReading()`. A
  test pins a topology on its own core, since a process-wide pin
  leaks into every suite that runs while it is held
  (`SpaceReadSeamGuardTests` ▸ `topologyHasOneDoor`,
  `TestCoreSpaceReadPinTests` ▸ `topologyPinStaysOnItsCore`). Give
  a new topology read the empty answer `pinnedOnly` gives the rest
  (#4216, `TestTopologyHostGuardTests` ▸ `liveReadsAreGated`). A
  `NativeSpaces` helper deriving from the topology takes a `reading:
  SpaceTopology` and never reads the statics itself
  (`SpaceReadSeamGuardTests` ▸ `osReadsHaveRuledHomes`).
- No Accessibility trust is needed for any bridge operation
  (#889 item 2); do not add a permission prompt for one.
