---
paths:
  - "Sources/KiwiDeskCore/**"
---

# Core boundaries

Deliberately short — it loads on every `KiwiDeskCore` edit. Eight
rules that bind anywhere in Core: five seams, each violated
*outside* the directory that owns them, the one lifetime rule
every panel owner owes, the one wording rule every refusal owes
and the one threading rule every blocking call owes
— the count is the eight bullets immediately below, so it corrects
itself when a ninth is added.

- **Core names, the GUI narrates (#96).** A user-facing
  condition detected in Core returns **structure** (a case, an
  enum, a value type) and the GUI renders the sentence at its own
  boundary — `Conflict.Target.systemShortcut(…)` (authored in
  `Keys/`) → `ConflictText`, `ConfigIssue.Kind` →
  `ConfigIssueText`. **Never a pre-rendered user-facing string
  across that seam** — that is the invariant, and it binds
  whether or not the string went through `L()`: a hardcoded
  English sentence built in Core is worse, because
  `scripts/extract-keys` cannot see it and no locale can ever
  translate it (four `ConfigIssue` messages shipped that way
  until #601).

  It is **not** a ban on `L()` by file location. Core draws some
  of its own UI — the Space Bar and the sticky mark — and that
  copy never crosses a seam, so `L()` is right there. **Which
  files, and why, lives in `CoreLocalizationBoundaryTests`'s
  `allowed` map**, not here: that guard covers the `L()`-shaped
  half of the invariant. The other half — a sentence built
  without `L()` — no string scan can see; it is prevented by
  making Core carry *structure*, and by a per-family renderer
  test (`ConfigIssueTextTests`). Full argument:
  [localization-core-names.md](localization-core-names.md). Copy Core
  draws follows [localization-call-sites.md](localization-call-sites.md)
  and [localization-labels.md](localization-labels.md).
- **CLI/IPC error strings stay English** — they are a machine
  contract, not UI copy. The deliberate exception to the above.
  Text written into a diagnostic artifact a maintainer reads (the
  exported log's header, a prefilled issue-form field) stays
  English too, and never reaches a GUI surface (#3214,
  `ProblemReportTests`; `SupportStripTests` ▸
  `footerCarriesTheReportDoor` holds its one reader).
- **A refusal states the rule that forbids the act, and names a
  value only to say which (#3033).** Write `This window can only
  cross screens on the visible Desktop.`, never `Space 5 is on
  another screen, and Desktop 2 is hidden`, which repeats the
  arguments and explains nothing. A limit reached is such a rule:
  `Minimum window size reached`. A value earns its place only where
  the rule alone would not tell the reader what to change: the
  argument that is the fault (`unknown space: 9`), one of several
  same-kind arguments (which of `swap`'s windows), or the subject
  of a pill that may draw on another window. A refusal may also
  name the setting, chord or command that lifts it, with the value
  that command needs. This binds a `.fail(`
  string and a pill's sentence alike, and a no-arm spelling keeps
  the grammar `CommandDispatchReachTests` reads. No scan can tell
  a rule from a restatement, so the wording is review's.
- **A `var onLog` seam is wired in `KiwiCore+Bootstrap`**, in
  the group where all of them are, and in the same change that
  declares it — and it **defaults to `CoreLog.write`**, which is
  never called directly. Leaving one unassigned costs no red and
  no warning: its lines simply never reach `KiwiCore.onLog`, so
  nothing that reads the sink carries them. **A capture
  diagnostic writes through an `os.Logger` with a
  `privacy: .public` interpolation, never `NSLog`** — macOS
  redacts every NSLog line's content to `<private>` in
  `log show` (observed 2026-08-23, macOS 26.6.2), so the lines
  fire and the documented capture reads nothing; `NSLogSeamTests`
  reds an `NSLog` in either source tree (#2835). A `Logger`
  outside `CoreLog` owes the `.public` interpolation unguarded,
  so its doc comment carries the danger (`JumpPanelController`'s
  `jumpLog` is the worked example). For the `onLog` seams, four
  guards, reading
  different things — `LogSeamWiringTests` scans source for the
  wiring and its `allowed` map is the exemption list;
  `LogSeamDefaultTests` guards the default; `LogSeamSinkTests`
  guards the sink itself; and `LogSeamProbeTests` sends a line
  through every seam it finds on a live `KiwiCore` and requires
  it back out of the sink (#625). Each docstring carries its own
  argument, and `CoreLog` carries the default's.
  Bootstrap-time only, enforced twice: `onLog` needs no
  permission to be useful, so a seam wired later
  (`KiwiCore+Lifecycle`, after the AX grant) reds in the scan —
  a late wire is that rule's violation by its own terms — and
  again in the probe, which reads the sink before any lifecycle
  runs.
- **The API surface describes itself, and an enum's values are
  READ rather than typed (#1033).** Nine obligations, on
  `Commands/` and every reader of a command's arguments:
  - **A new command owes a record** in the matching
    `Commands/Reference/APIRecords+*` table — group, arguments,
    one-line summary. `APIRecordCensusTests` holds the record
    keys against `commands` / `namespaces` / `luaOnly` /
    `cliOnly` in both directions, so a command with no record
    reds, as does a record for a command that does not exist. A
    verb a config must never call — `prepare_restart`, which
    announces a stop as an in-place restart (#930) — goes in
    `cliOnly`, the one register of commands Lua never registers,
    `subscribe` beside it (`APIRecordCensusTests` ▸
    `cliOnlyIsNeverLua`).
  - **A new command answers whether it is destructive** —
    whether it loses something a user cannot get back by running
    another command: a file, a window's content, unsaved live
    changes — in `APIReference.destructive`, the register beside
    `cliOnly` that routes it to `kiwidesk mcp`'s `run_destructive`
    tool (#1685). `APIDestructiveCensusTests` holds a command whose
    name reads destructive to the register or its `ruledSafe` map;
    one named otherwise is outside that net and is review's.
  - **A new command answers its kind** — action, setting or
    query (#2610): its name answers (`set_*` sets; `get_*`,
    `list_*` and `current_*` ask; anything else acts), and a name
    that misreads it takes a row in `APIReference.kindExceptions`.
    `APIKindCensusTests` holds a command whose first word reads
    either way to that register or its `ruledDerived` map, and
    refuses a row its name already reads right; a misread named
    otherwise is listed under the wrong kind, on the actions page
    included, and is review's.
  - **A command whose work is slow answers through `replyLater`
    (#4364)**, never by blocking the arm. It takes a `SlowCommand`
    case, which names how long a caller waits; a direct caller of
    `execute` hears `started`. The late work changes no setting and
    no layout, since the change report and the undo step close
    before it runs; nothing checks that, so it is review's. One
    exception: `look.set_wallpaper` (#4368), whose read may wait on
    macOS's folder prompt, stores what it changes as it lands,
    tells Settings through that door's own hook, and answers `kept`
    as false where no profile file took a worn look's picture
    (`LookWallpaperCommandTests` ▸ `unkeptIsSaid`). An act
    that ends the process goes through `afterReply`, so the caller
    hears first (`SocketAnswerTests`, `AppVerbTests`).
  - **A new command, or one that gains such an act, reads
    [profiles.md](profiles.md)'s *Which file owns this door*
    table first when it** writes a setting, a stored family, a
    profile, a look, a shortcut or a lineup; makes, ends, names or
    places a Space; or reads a screen number or a Desktop's number
    or key. That family loads only for the `Commands/` files its
    `paths:` match, so a new file may not load it. Add the file to
    the `paths:` of each sibling whose clause binds it, in the same
    change, only where it
    defines or is the named site of what a clause regulates, or is
    a caller a clause obliges and no whole-tree guard scans
    (#3983). Nothing scans for a file left out, so that is
    review's.
  - **An enum-valued argument names the TYPE, never the values**
    — `.choice("anchor", ScrollingParams.Anchor.self)`.
    `APIChoice` has exactly one initializer and it reads
    `allCases`; `APIChoiceDerivationTests` scans that
    declaration, because adding a second, list-taking one is a
    two-line change that compiles and reads harmlessly.
  - **A decoder rejecting an enum value answers with
    `CommandResponse.expected(_:)`**, which builds the message
    from the same `allCases`. A hand-typed list is right the day
    it is written and silent after: both bar setters told users
    to send `ring|edge_mark|gap` for as long as they shipped,
    the case having been renamed `outline`.
    `CommandRejectionDerivationTests` scans for a rejection
    naming two or more cases of a decoder enum — its vocabularies
    are derived from the records, so its reach is the records
    that are filled, which that suite states.
  - **A command argument taking a table or a list reads it through
    `JSONValue.objectValue` / `arrayValue`**, so the CLI, the
    socket and MCP reach it as JSON text (#3998). A reader of a
    stored file or a Lua global matches the case, since those
    decoders stay strict (`JSONTableDecoderScanTests`, whose
    `allowed` map names the rest).
  - **A catalogued command is one `execute` RECOGNISES** (#1009,
    `CommandDispatchReachTests`). Every other guard here checks
    the catalogue against itself — `dispatchable` is derived
    from it — so a `case` arm deleted with its record left
    standing was a verb registered into Lua, offered by `help`,
    suggested by the did-you-mean and answering `unknown
    command: focus_desktop — did you mean 'focus_desktop'?`.
    The probe passes each verb its RECORD's arguments, never
    none: `mouse.set_*` reads its Bool and every `_override` its
    Space before switching on the field, so a bare call answers
    the parse whether or not the arm exists. Two obligations fall
    out. **A dispatcher names first and parses inside the arm**
    — the `animations.*` toggles shared one Bool guard ahead of
    their switch, and a deleted knob arm hid behind it as
    `expected boolean`, an argument refusal the probe reads as
    the arm answering; `setBool` is the shape. And **a new "no
    arm" refusal spelling is classified in that suite's census**
    — `noArm` is held against every `"unknown <words>: ` literal
    in Core, with the argument refusals (`unknown space:`) filed
    beside it with their reason, so a fifth spelling of THAT
    grammar reds until it is filed. The grammar is the bound: a
    refusal spelled otherwise (`no such setting:`, a
    concatenated string) is outside the census and blinds the
    probe to its namespace, so a no-arm refusal is spelled
    `unknown <words>: ` by convention and one spelled otherwise
    is review's.
    Recognition is the whole claim — a refused placeholder is the
    arm answering, a gutted arm returning `.ok()` passes — and
    the socket-only `subscribe` is the one exemption, its route
    pinned beside it.

  **A record's argument list and its summary are REVIEW's.** No
  guard can read them: the census pins command names, `APIChoice`
  pins an enum's values, and `APIRecordShapeTests` pins the shape
  a summary has — none of them can see a list that disagrees with
  the decoder it mirrors, because a decoder reads `args[0]`
  positionally with no signature to reflect over. A wrong list
  now also costs reach: the dispatch probe above shapes its call
  from it, so a record that misstates the arguments leaves that
  verb's arm behind an argument parse unprobed. So a record is
  written against the parser rather than the docs, and a value
  shape none of the argument kinds covers takes the closest kind
  and **explains itself in the summary** — the escape `subscribe`
  (variadic), `set_mode` (a leading optional) and the gap setters
  (a number or a per-edge table) each take. `APIRecord.arguments`
  carries the argument, and the residue it cannot close.

  **One argument kind is read by dispatch, and it is `.window`
  (#1518).** A record taking a `.window` argument exempts its verb
  from the #292 foreground preflight whenever a call names one —
  the target is named rather than implied — so that verb's handler
  reads the argument ONLY through `commandTarget`, which also
  refuses an id no tracked window carries, with the Desktop moves'
  `awayTarget` ahead of it for the one id family they reach (#3034).
  Adding `.window` to a record whose handler ignores it would let a
  named call skip the preflight and still act on the focus, which is
  the hazard #292 closes; `WindowArgumentReachTests` probes every such record with
  an unknown id and reds on a handler that does not refuse it. A
  question "does this call act on the focus" asks
  `impliesFocus(_:_:)`, never `FocusedCommandPolicy` alone.

  **A call that acts on no window passes the preflight only where
  its own target predicate says it lands elsewhere (#2493).** A
  focus key on an empty Space owns no foreground; it passes where
  `emptySpaceHop` — the answer `navigate` hops by — lands it on
  another screen and no ignored panel is latched in front, and
  every other such press keeps #1336's sentence
  (`FocusWrapScreensTests` ▸ `preflightPassesTheHop`,
  `EmptyActiveSpaceRefusalTests` ▸
  `oneScreenFocusKeepsTheSentence`). `pocket` is the second
  (#2446): a filled slot is its target, and every arm a filled slot
  reaches acts on the slot, never the focus, so it passes while
  `state.pocket` holds one (`PocketEdgeTests` ▸ `preflight`,
  `exitedAppEmpties`). A further verb of that shape asks its own
  predicate the same way, never a copy of its condition in the
  preflight, and is a ruling here.

  **The preflight's remaining bypass is a verb list, and a verb
  joins it only if it changes no window's content, size or
  membership (#1812).** A verb in
  `FocusedCommandPolicy.raiseFlightExempt` passes while
  KiwiDesk's own raise toward the anchor is in flight and the app
  that raise LEFT is still in front — an order question asked of
  the one `RaiseFlight` record, never of the echo ledger's
  presence. That record is written by the `focus` verb's wrapper,
  hover focus (#1869) and `focus_window`'s wrapper (#2492) alone —
  each a fresh user act whose
  front app, read before its focus ran, IS the app left — through
  the one recorder in the preflight file; a raise path only
  restamps or rekeys it, since a re-assert that records names the
  app the user switched to as the one left
  (`RaiseFlightWriterCensusTests`, `HoverFocusStandDownTests` ▸
  `hoverRecordsAFlight`, `FocusWindowCommandTests` ▸
  `recordsAFlight`). Widening the list
  is a ruling, not a tidy-up; `FocusRaiseFlightGuardTests` ▸
  `otherVerbsRefuse` holds every verb outside it to the refusal.

  A record's `summary` is English prose authored in Core, and it
  rides the **CLI/IPC exception above rather than widening the
  #96 seam**: `list_commands` is a machine-readable description
  of a machine contract, delivered on the channel that bullet
  already rules English, and no GUI surface renders it. A summary
  that ever needs to reach the Settings window is a different
  feature and takes structure across the seam like everything
  else.
- **Never `Bundle.module`** in code that runs from the `.app` —
  go through `ResourceBundle.locate` (`Bundle.kiwiDeskCore` /
  `Bundle.kiwiDeskGui`). It resolves on the machine that built it
  and `fatalError`s everywhere else, so bundling a resource in
  `Appearance/`, `Bar/` or `Localization/` is where this bites.
  `ResourceBundleRoutingTests` is the guard and its map is the
  exemption list; the argument is in
  [packaging-and-release.md](packaging-and-release.md).
- **A class that stores a panel orders it out in its own
  `isolated deinit`** (#1868). AppKit keeps an ordered-in window
  alive after its owner is gone, so an overlay dropped while
  shown leaves its panel on screen for good — every test core
  that drew a shelf or a mark did, until hundreds stood and every
  WindowServer call slowed. "A panel" is `NSPanel`, `NSWindow` or
  a Core subclass of either, stored directly, in a collection or
  inside a struct nested in the class — a struct at top level
  holding one has no owner the census can name, so it is
  refused. `OverlayPanelDeinitCensusTests`
  holds the class (deinit in the owning class, calling
  `orderOut`); `OverlayPanelReleaseTests` the behaviour for the
  shelf and the sticky mark. The deinit is the backstop, not the
  graceful path: a retire or a fade still hides first.
- **Read the Accessibility grant through `AccessibilityAccess`**,
  never `AXIsProcessTrusted` (#3930): macOS 27.3 can allow some
  apps only, and the plain call answers true for that (measured
  2026-12-15). Management needs `allowsManaging`, full access
  alone (`AccessibilityAccessWiringTests` ▸ `oneReader`,
  `liveReads`).
- **Await a call that blocks on another process — AX, WindowServer,
  a command line tool — through `BlockingCall.run`, never in a
  `Task.detached` body** (#4015), in Core and in the GUI alike: the
  task pool has one thread per core, so a hung app holding a few
  would stall every other task. Nothing scans for one, so this is
  review's. One exception: an actor whose executor is a dispatch
  queue of its own (`ClipboardStore`, #4167) may block in its own
  methods, none of which suspends; a read that another app answers
  still goes through `BlockingCall.run`, or one hung app would hold
  that actor's every caller.
