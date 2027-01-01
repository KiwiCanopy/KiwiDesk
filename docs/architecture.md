---
title: Architecture
description: How work flows through KiwiDesk's subsystems — the end-to-end pipelines, at directory altitude.
---

# Architecture — how work flows through KiwiDesk

Companion to **AGENTS.md §1**, the subsystem map: that table is
the *where*, the pipelines below are the *how*. They name
subsystems (`State`, `Tiling`, …), never files, so a file split
under the 350-line ceiling leaves them true; a step's rule is
cited (the owning `.claude/rules/` file, `design-decisions.md`), not restated.

Every pipeline runs over one state model: **windows live in a
flat `[WindowID]` array per space**, never a tree, and layout
algorithms are **pure functions over that array** (`state-and-layout.md`).

```mermaid
graph LR
    accTitle: How work flows through KiwiDesk
    accDescr: Events from macOS are reconciled into the flat window state, which tiling and the layouts turn into frames that the OS layer places. Commands reach the state from keys, gestures, Lua and IPC, the GUI writes it too, and resolved config feeds tiling.
    OSq[macOS / AX / SkyLight] -->|events| EV[Events / AX]
    EV --> RC[reconcile]
    RC --> ST[State: flat WindowID per space]
    ST --> TI[Tiling]
    TI --> LO[Layouts: pure fns]
    LO --> PL[OS: place windows]
    PL --> OSq
    KEY[Keys / Gestures] --> LUA[Lua]
    LUA --> CMD[Commands: set_* verbs]
    IPC[IPC / some GUI actions] --> CMD
    GUI[GUI: clicks, drags, Save] --> ST
    CMD --> ST
    CFG[Config / Profiles] --> RES[resolve] --> TI
    AN[Animation: per-screen DisplayLink] --> PL
```

---

## 1. Event → placement (the reconcile loop)

```mermaid
flowchart TD
    accTitle: From a macOS event to placed windows
    accDescr: An event is reconciled against the known state, a native tab pair becomes one re-keyed window, and the flat state then feeds tiling, the layouts and the placement of windows.
    OS["macOS: AXObserver / event listener<br/>created · destroyed · moved · focused"] --> RC{"reconcile delta<br/>vs known state"}
    RC -->|normal delta| ST
    RC -->|tab pair at same frame| TR["TabReconciler coalesce<br/>→ .windowRekeyed"]
    TR --> ST["State: flat WindowID per space<br/>id swapped in place, no tree"]
    ST --> TI["Tiling: one space per screen area,<br/>park the spaces no area shows"]
    TI --> LA["Layouts: pure fn<br/>frames from array + resolved settings"]
    LA --> PL["OS: place windows<br/>SkyLight dlsym → AX fallback"]
    PL -.->|un-forced: ±2 pt tolerance absorbs AX echo| OS
```

1. **`Events` / `AX`** — an `AXObserver` callback (window created,
   destroyed, moved, focused) or an event listener fires. AX
   callbacks arrive on the run loop of the thread that registered
   them, and observer registration stays on the main thread (`accessibility-observers.md`).
   A notification names its window from the tracked element map
   before asking the app (#1084), and every read of that element
   — the frame behind a move/resize, the liveness frame behind a
   focus report, the title behind a title change — runs on a
   per-app, per-lane background queue, newest-wins coalesced (the
   focus read across the app's windows), and is delivered to the
   main actor afterwards (`AXReadCoalescer`, #618/#1088). The app's
   window list behind an activation, a focus report, a close or a
   hide is read off the main actor too, save a close whose removal
   must land first (`accessibility-off-main.md`). For a window the
   events miss, WindowServer create and destroy wake-ups ask the
   app again (#1877), and a census-gated adoption heal runs on a
   timer (#675, `accessibility-heal.md`).
2. **reconcile** — the raw OS delta is reconciled against known
   state. macOS **native tabs** surface as one window vanishing
   while another appears at the same frame; `TabReconciler`
   coalesces that pair into a single `.windowRekeyed` — id swapped
   in place, one slot per group — never a destroy + create (`state-and-layout-tabs.md`). A
   window's `CGWindowID` is **not** stable. A reconcile does not
   remove a window the on-screen census still shows (#1157,
   `accessibility-removals.md`).
3. **`State`** — `KiwiCore.handle` first reads what the fold will
   erase and stages an arrival, then folds the event into the flat
   `[WindowID]`-per-space array, then runs that event's side effects,
   then the retile the event earns, then the close-return tail and
   the layout-undo rebase. An ambient pass waits until the user's
   hand rests (the motion gate, #804, `state-and-layout-passes.md`).
4. **`Tiling`** — lays out **one space per screen area** (each
   area's `activeSpace(on:)`) onto that area's bounds; a screen
   that is not split is one area (`state-and-layout-areas.md`). It
   parks every space that no area shows in a screen corner
   (`stashInactive`, keyed off `visibleSpaces`). The focused space
   is the global `activeSpace`; the other areas' shown spaces are
   tracked alongside it, so focusing one area never hides another's.
   A **lineup** names Spaces for several areas, and showing it
   switches them in one pass (`state-and-layout-space-switch.md`).
5. **`Layouts`** — a **pure function** computes frames from the
   array and the resolved settings: no AX, no I/O (`state-and-layout.md`). Each
   layout's model (geometric neighbor-search vs array-order) is a
   row of the "Layout navigation & overflow models" table in
   `design-decisions.md`; a new layout adds its row there.
6. **`OS`** — the frames are applied to real windows. The fast
   path resolves private SkyLight/CGS symbols at runtime via
   `dlsym`, and every private call **falls back** to the public
   Accessibility API when the lookup returns nil — never link
   private symbols, never disable SIP (`os-private-apis.md`). SkyLight's ObjC
   window-management operation classes resolve by name at runtime
   under the same discipline, through one wrapper, `WMBridge`: a
   class that does not resolve, or an operation macOS refuses,
   reads as the capability absent.

Event-driven retiles run **un-forced**: the engine's ±2 pt
"already there" tolerance absorbs AX-echo lag (contrast pipeline
2). A size an app refuses twice — or once, when its own compliance
echo shows it performed the ask and then revoked it (#1049) — is
learned as that window's **effective bound** (#677): the refused
target is no longer re-issued, and Scrolling/Monocle place the
residue (re-pack / center) from the learned answer. A second ask,
sent the moment the first entry confirms, corroborates the bound
(#1439). A side whose every window is at its learned maximum
gives its slack to a neighbour on the frames the retile issues
(#3217); the slots readers classify against stay the layout's own.

In BSP, Stack, Track and Grid a learned minimum moves no stored
ratio, count or track, save BSP's borrow, fitted in
`KiwiCore.handle` ahead of the event retile and around the
membership acts (`BspPlateFit`, `KiwiCore+PlateFit`, #3822): a cell smaller than its window's minimum
is plated on the issued frames — the window parks, or opens over
its cell while focused — and the plate overlay draws in the
retile's tail (`CellPlates`, `KiwiCore+CellPlates`, #3808).

**Tab reconciliation** (step 2):

```mermaid
flowchart LR
    accTitle: How a native tab switch is recognized
    accDescr: A window that disappears while another appears at the same frame, both seen in one pass over the app's windows and with a tab group on either side, keeps its slot and changes its id. Otherwise, and in a Desktop switch's batch, the two are a destroy and a create. A tracked id listed under a fresh element raises no event.
    A["AX: a window disappears"] --> C{"same frame within the<br/>coalesce window, and an<br/>AXTabGroup on either side?"}
    B["AX: a window appears<br/>at the same frame"] --> C
    C -->|yes| R[".windowRekeyed<br/>slot kept, id swapped in place"]
    C -->|no, or the Desktop-switch batch| D["destroy + create<br/>two separate windows"]
    E["AX: a tracked id is listed<br/>under a fresh element"] --> F["same id re-elemented<br/>no event (a carried sticky<br/>window crossing Desktops)"]
```

At a Desktop switch, `App` carries every reach-enabled sticky
window onto the arriving Desktop through `WMBridge` (#1145); the
reconcile that follows sees those ids vanish and return under
fresh AX elements, and re-registers them in place. That
reconcile reads each app's window list off the main actor and
applies them in one fold; the 600 ms settle, the bars and
`desktop_change` wait for it (#2347).

Every other window of the left Desktop *is* destroyed and
re-created by that reconcile, and the destroy fold walks
`Space.focused` off it as a close would. A fast app's destroys can
land before the switch notification, so the focus handler in `App`
remembers each space's last honored focus at the report, under the
native Space the WindowServer hosts the window on. The switch
handler's return owes that focus as a bounded debt: the
`.windowCreated` fold pays it at the window's own arrival, holds
the vacancy against earlier re-tracks, and stands the 600 ms
settle's refocus down until it is paid. Each departed window
carries its slot, so the row re-forms in the order it left
(#1207). A Desktop move that named a Space is paid the same way:
the pending name replaces the departing window's remembered Space,
and the arrival files it where the user said (#1150).

The destroy handler asks the WindowServer which Desktop hosts the
departed window — the per-Desktop census in `OS`, two private list
reads per user Desktop, up and parked, nil where the symbol is
absent — and reports `vanished` or `closed` on that answer; a follow
that switches Desktop reports `vanished` on the verb's word
wherever the WindowServer answers (#3052). A
`vanished` window is filed in the away ledger beside the state
(`StateCoordinator.awayWindows`, #1146). The ledger is reach and
bookkeeping, never a bar row — the Space Bar draws the Desktop in
front of the user (#1228). Open-or-Focus reaches a ledger window
by a Desktop switch (the bridge, else macOS's own shortcut, #3931), and a census at the Desktop settle — and every
five seconds while the ledger is non-empty — prunes a window
closed while away with a corrective `closed`.

## 2. Command dispatch (`set_*` verbs)

```mermaid
flowchart TD
    accTitle: How a command is dispatched
    accDescr: Keys, gestures, init.lua and event callbacks run Lua, which calls execute. The CLI and MCP reach it through the socket, and some menus call it directly. After the preflight the command's arm changes state or settings and runs a pass where it needs one.
    K["Keys: hotkey, tap, sequence"] --> L["Lua: the bound code"]
    G["Gestures"] --> L
    C["init.lua, event callbacks"] --> L
    L --> X["KiwiCore.execute"]
    I["CLI, MCP"] --> A["IPC: socket, KiwiCore.answer"]
    A --> X
    U["some menu, bar, KiwiHub actions"] --> X
    X --> P["preflight: focused-window verbs"]
    P --> CMD["Commands: the verb's arm"]
    CMD --> ST["State or settings mutate"]
    ST -.->|arm's write needs one| TP["its own pass: Tiling, Layouts, OS"]
```

1. **doors** — **`Keys`** (Carbon `RegisterEventHotKey` — no Input
   Monitoring permission — or, for a shortcut that keeps a
   modifier's side or sits on a chord macOS answers first
   (`MacOSChords`), a modifier tap or a key sequence, one keyboard
   tap; `input-and-animation-keyboard.md`) and gestures run the
   bound **`Lua`**, whose command verbs call `KiwiCore.execute`; a
   focus or walk pan and a Space swipe instead step without `execute`,
   and a swipe on a Scrolling row holds its windows in `Animation`
   until the lift (`input-and-animation-gestures.md`). **`IPC`** (CLI and MCP,
   over one socket) reaches `KiwiCore.socketAnswer` and
   through it `KiwiCore.answer`, which calls
   `execute` and adds a change report where the request asks
   (#1685). Some menu bar, bar menu and KiwiHub actions call
   `execute` directly. Every other one, a bar click, a window drag
   and a Settings save call Core without it, so one that rearranges
   opens its own undo step (`state-and-layout-undo.md`).
2. **`execute`** — the one entry to command dispatch. It records a
   command as a layout undo step, save a query, undo and redo
   (`state-and-layout-undo.md`). It tallies what a held key's press
   ran, which decides whether holding repeats it (#1056,
   `input-and-animation-resize-glide.md`). It logs a failed command,
   save a query.
3. **preflight** — a command acting on the focused window is
   refused while the OS foreground is not that window (#292,
   `core-boundaries.md`).
4. **`Commands`** — dispatches the verb to its arm. The `set_*`
   vocabulary is one-to-one with the profile JSON keys
   (`set_gap_override` → `gap.override`): pick the Lua name first
   and derive the JSON key (`config-vocabulary.md`).
5. **the pass** — each arm runs its own pass or none: a setter
   whose value is only read later runs none (#4321). A pass runs
   **Tiling → Layouts → OS** as in pipeline 1.
6. **the reply** — a refusal returns to Lua as `nil, message`. The
   CLI prints it on stderr and exits 1. MCP returns a tool result
   marked `isError`. A direct caller gets the `CommandResponse`.
   Slow work puts the socket's reply off until it ends, and the
   connection's later lines wait behind it (#4364).

Every retile an explicit `set_*` triggers is an **apply**
(`retile(pass: .apply)`): it bypasses the ±2 pt tolerance, so a
1 pt gap edit moves windows (`state-and-layout.md`), and probes past the learned app
size bounds once. A Space or Desktop switch is a **reissue** —
past the tolerance, no probe; a Space switch spares the windows of a
Space that stayed shown in its place (`SpaceArrivals`) — and everything event-driven is the
default `.event` pass (`RetilePass`). A reissue forces the park
of only the Spaces that just left view; a window parked longer
keeps its place (`StashDepartures`).

:::unreleased
A write that changes a look or a bar (`KiwiCore.repaints`) and leaves
every layout's `shelfReservation(in:on:pocketAtRest:)` — the input
`layoutBounds` reads — unchanged on every screen and every area of
a split one runs no pass at all: it repaints the bars, the rings and
the marks and re-clamps the floats (#1524, #4327).
:::

A shelf whose bars are all `auto` reserves nothing and draws only
when `ShelfManager.reveal` shows it (#761, #3349): `updateBars()`
files each hiding bar as a target — its handle along the bar's
run and the approach about it
(`KiwiCore.HidingShelves.target`) — and draws the handle
(`ShelfHandles`), one panel per bar; `ShelfRevealer` reads
`MacEdges` as the pointer enters an approach, and a reveal or a
retract from the pointer monitor or the show/hide action calls
`updateBars()` alone — never a retile. The pocket's resting handle
is filed beside them (`filePocketApproaches`, #3368): its approach's
fill is its rise's countdown, and its panel hands the revealer the
moves it hears over itself.

The pocket's resting strip is part of that input:
`TilingSettings.pocketReservation` adds its edge, and
`ShelfReservation` reserves each edge's deepest strip (#2784).

Only the whole mark under Always reserves; the pocket's resting
handle floats like a bar's (#3361).

The pocket rests unless its Show is Hidden
(`kiwishelf.pocket_visibility`, #2978) or `KiwiCore.shelfSettings(on:)`
reads it Hidden: a maximizing Monocle (#2976), a maximized window
(#3346) or the tiling-off tick (#3151) (`KiwiCore.pocketRests(on:)`),
and a
`kiwishelf.set_pocket_visibility` write retiles only where it moves a
strip, through the bar writes' reservation comparison in the command
dispatch.

A Space switch is always that one instant reissue, and how it
shows itself is read once, through `drawnSpaceTransition`
(`Commands/KiwiCore+SpaceSlide`). On Slide, an explicit switch
wraps the reissue in the plate slide: before the pass, the
overlay in `Animation/` covers the windows shown and the incoming
windows' writes are held in the `FrameApplier`'s hold; after it,
the strip runs, and each held write leaves from its app's queue
when the strip lands (#1956). On Show the Space, Core hands the
GUI the Space and its layout for the screen that switched
(`paySpaceCue`, in `Commands/SpaceSwitchCue`); the plate itself
is drawn in `Sources/KiwiDesk/CuePlate` (#2143, #2524). Both
stand down where the shelf stands down (`shelfStandsDown(on:)`),
leaving the instant switch alone.

The Lua watchdog is an instruction-count hook and **cannot**
interrupt a blocking C call, so anything that blocks in C
(external commands) goes through `ExecLauncher`, never inline on
the main thread (`lua.md`).

## 3. Config resolve (global → layout → space, + profiles)

```mermaid
flowchart TD
    accTitle: How the settings are resolved
    accDescr: Either init.lua or gui.json owns the config. A profile's sparse overrides go on top, then the shared look where the profile follows it. The settings merge field by field from global to layout to Space, clamps apply last, and the layouts read the result.
    OWN{"KiwiCore.isGuiManaged?"} -->|Lua| INI["init.lua"]
    OWN -->|GUI| GUI["gui.json"]
    INI --> CFG["Config: decode owner → settings"]
    GUI --> CFG
    CFG --> PRO["Profiles: sparse override layer<br/>tiling + behavior, never profile-selecting keys"]
    PRO --> LOOK["shared look: painted on<br/>where the profile follows it"]
    GUI -.->|carries the look| LOOK
    LOOK --> RES["resolve: merge field-by-field<br/>global → layout → space"]
    RES --> CLP["cross-field clamps applied LAST<br/>on the merged values"]
    CLP --> LA["Layouts read resolved values<br/>pure, before layout math"]
```

1. **`Config`** decodes the active owner — `init.lua` (Lua) or
   `gui.json` (GUI) — into settings. The single
   `KiwiCore.isGuiManaged` predicate decides ownership (`profiles.md`); never
   add a second.
2. **`Profiles`** layer on top: a profile serializes tiling state
   and may carry **sparse overrides** of *behavior* settings
   (keybindings, app/float/ignore rules), never a setting that
   *routes or selects the profile itself* (`profiles.md`).
3. **resolve** — settings that layer (global → layout → space)
   merge **field-by-field**, and cross-field clamps apply **last**,
   on the merged values. Resolution runs **before** layout math
   (`profiles.md`); the worked example is `.claude/rules/profiles.md` ▸
   Resolve before layout.

Between steps 2 and 3, a GUI-managed profile that follows the
shared look (#1752) wears it: `KiwiCore.resolvedSettings(of:)`
paints the look `gui.json` carries over the profile's own
settings, a built-in Standard wears it the same way, and a
profile with its own look keeps its settings as stored.

Hand-mirrored field lists here are guarded by parity tests — see
`.claude/rules/parity-tests.md`.

## 4. Animation (per-screen)

Animated placement is driven by **one `DisplayLink` per screen**,
never a single global timer (`input-and-animation.md`). `Animation` interpolates and
hands each frame to the `OS` placement path of pipeline 1's final
step; position-only frames are applied per app. The ring and the
window marks follow each applied frame (`onFrameApplied`). One
signal, the last animation ending, pays the owed z-order restore
and raises and schedules a ring resync; an owed pass that animates
nothing pays the restore itself. The slide and the pocket
**hold** a window's writes, which leave from its app's queue when
the drawn motion lands (`input-and-animation-space-motion.md`).
A pass or direct write the motion gate holds is re-derived when the
hand rests, never replayed as frames (`state-and-layout-passes.md`).

```mermaid
flowchart LR
    accTitle: How windows are animated on each screen
    accDescr: Each screen has its own display link. Interpolated frames go to the placement path, with the ring and the marks following each one. The last animation to end settles the z-order, the raises and the ring. Writes held by the slide or the pocket leave when their motion lands.
    P["placement (animated, not snapped)"] --> DL1["DisplayLink · screen 1"]
    P --> DL2["DisplayLink · screen 2"]
    DL1 --> AN["Animation: interpolate frames"]
    DL2 --> AN
    AN --> OSP["OS placement path<br/>position-only frames, per app"]
    AN -->|each frame| OV["ring and marks follow"]
    AN -->|last one ends| SE["settle: z-order, focus raise,<br/>ring resync"]
    HW["slide, pocket: held writes"] -->|motion lands| OSP
```

## 5. Boot (launch → the first arrangement)

Boot is the one **chunked** pipeline: an unchunked scan holds the
main actor — the run loop the menu-bar item and the ⌃⌥K panel are
served from — for as long as the AX calls take (~10 s on a session
with 109 running apps). The argument, and the rejected shapes, are
`design-decisions.md` ▸ Boot.

```mermaid
flowchart TD
    accTitle: How KiwiDesk boots
    accDescr: After the config loads, eligible apps are attached in chunks that yield the run loop between them. An app over its own budget is dropped and drained after the tail, which restores the session, runs one retile and starts the services.
    S["start(): arm machine seams · loadConfig"] --> Q["Events: queue one step per eligible app<br/>that has a window"]
    Q --> C{"chunk: attach apps until<br/>the chunk budget is spent"}
    C -->|"queue not empty"| Y["yield the run loop<br/>publish scanning(scanned, total)"]
    Y --> C
    C -->|"an app exceeds its own budget"| D["drop its remaining work,<br/>record the pid"]
    D --> C
    C -->|"queue empty"| T["tail: session restore · one retile ·<br/>services · sweeps · publish ready"]
    T --> DR["drain deferred apps,<br/>one per turn, unbudgeted"]
```

1. **`App`** — `start()` arms the machine seams (frontmost app,
   click provenance, pointer warp) and loads the config. Nothing
   attaches before this, or the prefilter in step 2 tests nothing.
2. **`Events`** — the queue admits only apps a pass can act on
   (`EventLoop.bootPassAdmits`): faceless helpers and ignore-listed
   apps never enter it. Among the admitted, one
   `CGWindowListCopyWindowInfo` snapshot decides which apps own a
   window: those are attached, queried and warmed now, and the rest
   wait for the startup sweep, so the first arrangement waits for no
   app it cannot place (`accessibility-boot-scan.md`, the #662
   promise).
3. **chunks** — each chunk attaches apps until its budget is
   spent, then hands the run loop back, so the menu answers at any
   point after launch. Every chunk publishes
   `scanning(scanned, total)`, which the menu-bar mark, the quick
   menu's count row and the tour's grant screen read.
4. **the per-app budget** — one app's AX work is indivisible, so a
   chunk overruns by whatever that app costs. Past its own budget
   an app's remaining boot work is dropped and completed after the
   tail (see [Accepted limitations](accepted-limitations.md)).
5. **the tail** — the previous session's arrangement (a clean
   stop's, or a crash's newer autosave) is replayed onto what the
   scan found before any pass draws, one `retile` lands it, and
   the long-running services and the repair sweeps start. The readiness phase
   becomes `ready`, the signal the dimmed menu-bar mark withholds.

The startup sweep one second later takes the same chunked,
budgeted path and re-tracks what cold AX trees under-reported. It
retiles after a chunk that skipped a retile and once at its end, and
each deferred app retiles when it completes.

After a restart of the Mac the tail has no session to replay by
id. A snapshot the logout freeze wrote — or a plain Quit's,
when the boot or login began within ten minutes of it (#1864) —
is matched instead (`CrossSessionMatch`, #1385): the windows the scan paired by app
are re-keyed into the same replay, a window that arrives later is
filed before its create fold as a slow app's window is, and a
pass about 30 s after launch pairs the rest by title.

---

## Where to go next

- **AGENTS.md §1** — the subsystem/target map.
- **`.claude/rules/`** — the guardrails each step above links to, indexed by AGENTS.md §5.
- **`design-decisions.md`** — the layout navigation/overflow table;
  the [Accepted limitations](accepted-limitations.md) page collects
  the bugs-by-design.
