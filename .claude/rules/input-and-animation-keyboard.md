---
paths:
  - "Sources/KiwiDeskCore/Keys/**"
  - "Sources/KiwiDeskCore/OS/HyperKeyRemap*.swift"
  # Doors these clauses bind past the family's old paths (#3983).
  - "Sources/KiwiDeskCore/App/KiwiCore+HyperKey*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+HyperTakeOver*.swift"
---

# Input: the keyboard, hotkeys and Hyper

Part of [input-and-animation.md](input-and-animation.md), which holds the
family's shared rules and its index.

- **A menu row drawing a Carbon-bound chord drops only that
  chord's own keyDown, asked of the one `KeyCombo.isCarbonTwin`**
  — Carbon's hotkey already acted, and every other keyboard
  firing, Return on an arrow-picked row, is the row's (#2869). The
  bar menus and the status item read it through an injected
  keyDown defaulting to `KeyCombo.menuKeyDown`, never a check of
  their own (`CarbonTwinSeamTests` ▸ `callersAreNamed`, whose
  map a new caller joins; `BarMenuChordTests`,
  `QuickMenuHubRowTests` ▸ `hubRowOpens` for the behaviour).
- **The running hotkey table is written only from saved files.**
  A new writer — a caller of `applyStructuredKeybindings`, of
  `KeybindingManager.replaceLayers`, or of `keys.bind` /
  `defineLayer` / `reset` — reads what is on disk, and joins
  `ShortcutsApplyOnSaveTests`' census with that source named.
  No Settings control registers a hotkey ahead of Save: a chord
  in effect but not saved outlives the window that shows it and
  dies at the restart (design-decisions ▸ "The recorder stages
  like every control"). The recorder's suspend (#213) is the one
  live touch, and it resumes the saved table.
- **The keyboard takes ONE tap, `KeyboardTap`, owned by
  `KeybindingManager` (#2601, #1872), and every system-wide reader
  of key events joins it as a CONSUMER** — a case of
  `KeyboardTapConsumer`, never an event tap of its own (in-process
  `NSEvent` monitors stay outside it). Each case owns one mask
  constant; the tap is created with the union of the live
  consumers' masks, active only while a live consumer swallows and
  listen-only otherwise, and rebuilt when the set of live
  consumers changes. `.pressStamp` is always live
  (`KeyboardTapConsumer.alwaysLive`), so the tap runs with no row
  (#3914, owner 2026-12-14): it stamps only the time of a fresh
  ⌘/⌃/⌥ key-down or a Return or Enter, into the manager's one
  `KeyPressStamp`, on the tap's thread with no allocation, storing
  no key code or flags; boot reads that same stamp
  (`KeyPressStampWiringTests`, `KeyPressStampTapTests`). Its second
  writer is a fired binding (#3919): `firePress` notes the press
  on the manager's `pressClock` BEFORE the binding runs, every new
  binding fire path goes through `firePress`, and `execute` (Lua
  timers, IPC) never stamps (`BindingPressStampTests`). A
  stamp-only tap must be on only while the placement ledger holds
  a live entry, the raise hand-back's focus moment is live
  (`anchorFocusLiveFor`, #3859), or a close emptied the Space or a
  report for a hidden window may run ahead of one
  (`emptiedSpaceGateFor`, #3932, `EmptiedSpaceTests` ▸
  `gateStaysOpen`, `EmptiedSpaceTests` ▸ `earlyReportOpensTheGate`),
  opened at the stamp before the frame write, at the moment, at the
  close or at that report, and
  every re-enable and rebuild honours that gate
  (`KeyStampGateTests`); the measured cost of an always-on tap is
  the #2601 amendment's in `docs/design-decisions.md`. A rowless
  refusal holds only until a row wants the tap. A new always-live
  consumer owes the same ruling. The cases are
  declared in precedence order and the callback asks each live
  one in turn: a swallowing consumer decides the event, and a
  listen-only one hears every event in its mask, swallowed or not
  (`ScrollTapSeamTests` ▸ `oneTapPerFile`, `consumerMasks`;
  `KeyboardTapRoutingTests`). Obligations:
  - **No row, no consumer, save `.pressStamp`.** Every consumer's
    rows reach the tap through the one `KeyboardTapRows` value
    and its `setRows` door; the row consumers are read off its
    non-empty fields, the manager's arming adding `.pressStamp`
    beside them, so a new consumer adds a field there. Which row goes
    to which consumer is `KeyboardTapArming`'s, read by the
    manager's arming and by the conflict readers through the one
    `KeybindingConflicts.tapArming` (`sideReach`, `pressPath`); the
    reach asks each consumer's `rows(for:)` in
    `KeyboardTapConsumer`'s order, as the tap does, and the
    manager builds `.modifierTaps` from the same accessor; a
    new path that routes rows to a consumer goes through it, never
    a row list of its own, save the overview's ⌃↩ (`followRows`,
    #3761), KiwiHub's back key (`backRows`) and an open recorder
    (`recordRows`, #3136), which the conflict readers therefore do
    not see; no
    scan holds that, so it is
    review's (#3278; `KeyboardTapArmingTests` ▸ `sortsRows`,
    `ModifierSideRoutingTests` ▸ `onWithoutSidesStampsOnly`,
    `KeyboardTapRoutingTests` ▸ `noTapRowNoConsumer`,
    `rowsNameConsumers`).
  - **`.sequences` decides an open key sequence on the tap's
    thread (#1871)**, from a leader the tap itself sees — a
    key-down leader through `KeySequenceRouter.press`, a tap
    leader through `.modifierTaps` under `KeyboardTap.leaderID` —
    never from a main-actor hop, or the first keys after a leader
    reach the front app. It is declared first, so an open sequence
    outranks a sided chord, swallows every key-down while one is
    open save a macOS shortcut it passes (#3173, below), which
    `.modifierTaps` still hears, and hands each mouse-down, the
    one click door, to `KeySequenceRouter.mouseDown`, the one judge
    of whether a click closes. A click inside a passed screenshot's
    capture passes and keeps the sequence open; a new
    `SystemShortcut` answers whether it captures through its
    `sequenceTier`. While a capture is open its keys
    (`KeySequenceRouter.captureKeys`) pass to the screenshot ahead of
    every other key and keep it; it ends at a close, at any other
    key-down and at `KeySequenceRouter.captureLimit` (#3412,
    `KeySequenceCaptureTests`, `KeySequenceTapThreadTests` ▸
    `screenshotClickKeeps`). A leader never reaches Carbon:
    activation skips a press row on its chord, and a refused tap
    lists the leader in `activationFailures`
    (`KeySequenceInstallTests` ▸ `leaderWinsItsChord`,
    `KeySequenceTapTests` ▸ `refusedTapFails`). Each decision
    carries the epoch it was made in, and the manager drops an
    older one: new rows start an epoch, since a reload reuses its
    refs, and drop what waited; a main close starts one too,
    through `requestSequenceClose(generation:)`, asked whenever the
    layer holds a sequence, since a leader may be on its way, and
    taken at the tap's next event (`KeySequenceTapTests`,
    `KeySequenceTapThreadTests`). An end key is never disabled on a
    failure: the hint panel reads the stored tree, which would
    still list it.
  - **While a sequence is open, a recorded step key outranks a
    scroll key, and a scroll key outranks macOS's pass-through
    (#3175, #3173).** The router's order is a capture's keys
    (#3412), esc / ⌫, the leader, a
    step key, a scroll key (the plain arrows and page keys, then
    `kiwihub.set_key`'s second chords, matched whole), the macOS
    tiers, the beep. A new kind of key while open takes its place
    in that order in `KeySequenceRouter.press`, and the scroll
    keys reach the router in their own `KeyboardTapRows` field and,
    on a change, through `KeyboardTapHandle.setSequenceScrollKeys`
    alone, never a re-arm, which would close an open sequence
    (`KeySequenceScrollTests` ▸ `stepKeyBeatsArrow`,
    `KeySequenceTapTests` ▸ `scrollKeysKeepItOpen`).
  - **`.sides` answers only the chords a sided row or a sided
    chord leader names**, the either-side row on such a chord
    included, and only while
    `modifierSides` is on, save the `MacOSChords` below and the
    Desktop overview's ⌃↩, armed
    by `followRows` while `ModifierTapHold` reads the overview key
    and no layer row or leader binds ⌃↩ either-side, or sided while
    `modifierSides` is off, and fired to the panel, since macOS
    answers ⌃↩ first (#3761, `KiwiHubFollowChordTests`,
    `KiwiHubFollowWiringTests`); its id and the back key's
    sit in the leaders' range, declared beside `sequenceFireID`, so
    a side row fires through `fire`, never `fireOrOpen`; every other chord stays a Carbon
    hotkey (`ModifierSideRoutingTests` ▸ `onRoutes`,
    `KeyboardTapArmingTests` ▸ `sidedLeaderTaps`,
    `managerArmsTheSort`).
  - **A `MacOSChords` chord (⌘⇥, ⇧⌘⇥, ⌘Space) rides `.sides` for
    any row, and is taken only while a row, KiwiHub's back key or an
    armed recorder asks (#3136).** A chord joins that set only from
    a measurement with real presses, with the version dated in
    design-decisions, and ⌘Space rides it only while Spotlight
    answers the chord, re-read by `recheckSpotlight`.
    Hold them only while management runs, rows and leaders alike:
    the manager starts yielded, `KiwiCore.stop()` hands them back
    and `retryKeyboardTap` alone takes them, on a new tap. End the
    recorder's hold at `resume`, whether or not it let go, and
    record a chord only once ⌘ is released, or a held key's repeat
    reaches macOS. Keep each row's id over a re-arm, or a press
    already on its way to the main actor is dropped (`MacOSChordTests`, `MacOSChordHoldTests`,
    `RecorderMacOSChordTests`).
  - **A modifier tap is decided by the one pure
    `ModifierTapDetector`**, which the recorder calls too, so what
    records is what fires; its timings are its constants and no
    caller re-states them (`ModifierTapDetectorTests`). The
    detector's clock is the tap thread's uptime read in the
    callback, never `CGEvent.timestamp`, whose unit differs by
    architecture. A tap is never a Carbon hotkey: activation
    routes every tap row to the tap, `registerPhysical` refuses
    one, and a refused tap lists them in `activationFailures`,
    the only place a taps-only refusal is told
    (`KeyboardTapRoutingTests` ▸ `tapsNeverReachCarbon`,
    `registerRefusesTaps`). A `KeyCombo.parse` caller that does
    not bind through `KeybindingManager` refuses `isTap`, since a
    tap parses everywhere a chord does (`KeyComboTapTests` ▸
    `kiwiHubRefusesTaps`).
  - **A refused tap hands its side chords back to Carbon**
    either-side, save the overview's ⌃↩, which has no Carbon form
    and is left to macOS (#3761), and is asked again only when the
    switch moves or
    at `KiwiCore.start()`, the grant's door
    (`ModifierSideRoutingTests` ▸ `refusedTapFallsBack`).
  - **A suspended manager answers nothing, save the `MacOSChords`
    it hands an open recorder (#3136)** — `deactivate` hands
    the tap `KeyboardTapRows.empty`, or the tap swallows the sided
    press the recorder reads and fires a tap the recorder is
    recording
    (`ModifierSideRoutingTests` ▸ `offStopsTheTap`).
  - **While an own floating panel is key, no modifier tap fires
    and no tap leader opens, save under KiwiHub a tap bound to one
    of its sides (#1229)**: derive the `ModifierTapHold` from the
    `ownKeyWindow` reading in `KiwiCore.ownKeyWindowDidChange`
    alone, reading KiwiHub off the key window's stamped identifier
    (`KiwiHubSide.panelIdentifier`) and, for KiwiHub alone, its
    side off the window's `KiwiHubSideReporting`; a side switch
    only triggers a re-read through `kiwiHubSideDidChange` and
    carries no value, never a flag a panel pushes;
    mark a side's row by its structured row's Lua
    (`KiwiHubSide(boundLua:)`), never its modifier, and release a
    binding's ref through `releaseBinding`, since Lua reuses it; and
    decide it on the tap thread ahead of `fireOrOpen` and again at
    a single tap's lapse (`KiwiHubHeldTapTests`,
    `KiwiHubSideTapTests`). The why
    is `docs/design-decisions.md` ▸ the #1872/#1229/#1873 amendment.
  - **A reader of the chords KiwiDesk answers takes
    `answeredBindings(for:)`, never `bindings(for:)`** (#4166):
    an off KiwiHub side's chord is macOS's again, and `bindings(for:)`
    still declares it (`KiwiHubSideChordTests`). Mark every opener
    with a `KiwiHubDoor`, one map for the side tap and the chord
    handed back.
  - **On its own thread, deciding from the rows handed it** and
    passing every event no swallowing consumer answers; the
    callback does
    no AX and no main-actor hop, and a consumer hears its verdict
    on the main queue. The live factory is pinned inert in both
    `makeTestCore` twins (`ScrollTapSeamTests` ▸ `installsOffMain`,
    `liveFactoryPinned`).
  - **Carbon reads a sided chord either-side**: `carbonMask` and
    `KeyCombo.registered` strip the side bits
    (`ModifierSideComboTests` ▸ `carbonReadsEitherSide`,
    `registeredIsEitherSide`), so the
    switch off fires every sided shortcut through Carbon and a
    collapsing pair is refused as a duplicate
    (`ModifierSideRoutingTests` ▸ `offCollapses`) and named a
    `sideCollapse` conflict (`ModifierSideConflictTests`).
- **A keypad digit is the same key as its number-row twin
  (#1074), and `KeypadKeys` is the one place that says so.** Both
  readers come to it — hotkey registration and `KeyCombo.keyName`
  — so never re-derive the relation beside a call site. Keep the
  aliased set **closed to the ten digits**; register a twin only
  once the authored key has LANDED, or the keypad keeps firing a
  binding the Settings caption calls ungranted; and never report
  a twin's own refusal, which is not the binding's. The argument
  for each of those is `docs/design-decisions.md` ▸ "The keypad's
  ten digits ARE their number-row twins" — do not restate it here
  (`KeypadKeysTests`).
- **The Hyper remap's ownership record is minted only by
  `HyperKeyRemap`'s set or the user's explicit take-over (#2471),
  never inferred from a mapping's shape** — Caps Lock → F18 is a
  common Hammerspoon setup, so a writer judging by shape would
  claim and later clear another tool's entry. A take-over re-reads
  the mapping at the click and answers through the ordinary
  `apply` when it changed, and whether a mapping is offered is
  Core's `claimable` verdict, never a key comparison in the GUI
  (`HyperRemapRecordWriterCensusTests`, `HyperKeyTakeOverTests`,
  `HyperTakeOverOfferTests`).
- **A Hyper remap re-check is owed through `recheckHyperKey` into
  the coalesced `.hyperRemap` slot, never run inline (#3550)**, at
  the doors `HyperRemapSeamTests` ▸ `recheckDoors` registers; a new
  door joins that register. `start()` and `set_hyper_key` apply
  inline, for the crash clear and the verb's reply. Never owe one
  from a layer activation, `loadConfig` or `appWideLiveChanged`,
  whose skip of an unchanged key keeps a reload from spawning
  `hidutil`; a re-check reaches `hyperStatus` only through
  `applyHyperKey`'s `setHyperState`, and the GUI asks Core rather
  than reading `hidutil` (`HyperRemapRecheckTests`,
  `HyperRowRecheckTests`).
- **A chord's admissibility is `SystemShortcuts.map`'s to state,
  never prose's (#1075).** That map is the one derivation the
  recorder, the row badge and the conflict banner share, so a modifier base newly
  opened to bindings adds that base's reserved chords THERE in
  the same change — `⌥⌘` did, when size took it. **Enumerate a
  base by reading `com.apple.symbolichotkeys`, not from
  reputation, and date what you read:** `⌥⌘`'s Zoom trio (`8`,
  `-`, `=`) ships gated on an Accessibility setting and OFF,
  which is precisely how a reputation-based list misses it, and
  `RegisterEventHotKey` ACCEPTS a chord macOS holds — a refusal
  (`eventHotKeyExistsErr`) is intra-process only — and an
  enabled symbolic hotkey is then answered by macOS before the
  binding hears the press, with nothing said (#1126, measured
  2026-09-03) — save what `SystemShortcut.answer(on:)`
  answers for the row's press path, a leader, a step key, a
  sided row and a `MacOSChords` row being the keyboard tap's
  ([gui-shell.md](gui-shell.md) ▸ the tier bullet, #3239, #3311).
  **Judge a row and a step key by that one rule, through the path
  `KeybindingConflicts` stamps from `KeyboardTapArming`, never a
  second verdict**, and move a case only from a measurement on its
  path: a posted press reaches the tap
  but never Carbon, so it proves nothing about a Carbon row, and a
  chord a posted press cannot fire is unmeasured on both
  (`PressPathConflictTests`). **A hand measurement logs what macOS
  did, never only what the row did**: run a poller of the macOS
  effect (the input source through `TISCopyCurrentKeyboardInputSource`)
  on one timeline with the row's fires, beside an unbound control
  press — a "the row fired" reading without it shipped ⌃Space as
  won when both fire (#3504). The product ruling is
  `docs/design-decisions.md` ▸ "Size is not a positional verb"
  (`SizeLayerSeedTests`).
