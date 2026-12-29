---
paths:
  - "Sources/KiwiDesk/**"
---

# Settings app & SwiftUI GUI

Canonical for this subsystem (AGENTS.md §2.7 and §5 index it).

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [conventions](gui-conventions.md) | a Settings control and its grouping, wells, greying and chips, a feature's switch card, an edge chooser, a bound or length Core owns, a screen split's editor, a slider edge Core clamps, a caption or a `?`; where a Settings file goes; the palette and look libraries; a Space's settings under its row |
| [pictures](gui-pictures.md) | a preview, its size, its place and where it reads its values, a picture of what the engine does, a schematic and its caption, a thumbnail, a layout story, a gesture picture |
| [presentations](gui-presentations.md) | a sheet, a popover or an alert built from one row, a picture of something other than the draft, a sheet that commits, a profile act's failure |
| [windows](gui-windows.md) | the activation policy, ⌘W on a key panel and its chords, unsaved edits at a quit, the Settings raise, a window that comes forward on its own, starting management, a tour page's button, a window's level over the bars |
| [updates](gui-updates.md) | the update window, the icon's update popup and their phases, a check for updates, the quick menu's update row, the status item's dot, a stopped sync's mark, the What's new window and its trail, a door into a Settings row, a launch's origin |
| [census](gui-census.md) | the census's areas, order lists and bespoke containers, a family of rows, a gate resolver, a master's acknowledgement, a surfacing branch, a Settings or status-item action and its verb |
| [census-rows](gui-census-rows.md) | config presence, a live setting's note, Simple and its coverage, a gated string and a command argument, a window-count preview, a hidden label, an override capability, a search hit in a drawer |
| [shell](gui-shell.md) | the sidebar, its order and landing, a page's summary line, a desk picture's plate, a conflict count or tier, an offer drawer, the save pill's rows, hover on a card or tile, a surfacing branch in the shell, a diff row's ↺ and folds |
| [layout](gui-layout.md) | the window's widths, the header's squeeze order and the save pill's one form, a row's shape, a context menu or a focus destination, VoiceOver names, values and headers, a dim's reason, a container's click refusal, a page's scroll to focus |
| [strips](gui-strips.md) | a strip of choices, a line that says what a row's value follows, a sideways strip, a scroller hidden or kept, a page that swaps the content below a fixed control |
| [colour](gui-colour.md) | a colour, ink or button style in this tree, a fixed ground, a warning, glass, a panel's Fill and inks, Reduce transparency |
| [shortcuts](gui-shortcuts.md) | a Shortcuts row's glyph, symbol, layout and recorder, the panel's columns, an Apple Shortcut or pocket row, the page's filter, a scroll into the Shortcuts page, a Lua binding's well and binding ids, a sided chord |
| [kiwihub](gui-kiwihub.md) | a KiwiHub row's fill and a tile's ring, a list's step, its size and place, a key panel's entrance, the strip's back key, a pick, a release, a footer hint, the overview's lineup strip, input off the panel body, a reader of KiwiHub's sides, an off side's row in Settings |
| [swiftui](gui-swiftui.md) | a `ViewThatFits`, a field that keeps its typing, hosted AppKit text, an equatable row, ⌘F, the cursor, `body`'s depth, an `NSAlert`, an `NSMenu`, a `Menu` title, a `ForEach`'s modifiers |
| [cli](gui-cli.md) | a verb the CLI answers without the app, SIGPIPE, `preview`, `look-schema` |
| [strings](gui-strings.md) | a shortcut row's title, the boot count, a modifier's carve-out, a sentence frame and stitched sentences, catalogs, a connected screen's name |

## North star — simplicity, intuitiveness, Apple-native, in that order

**"Apple-native" binds behavior, not the Settings GUI's visual
idiom** (owner ruling 2026-08-02, argued in
`docs/design-decisions.md`). Controls behave the standard way —
focus, keyboard, VoiceOver, dark mode, drag and drop are system
conventions, non-negotiable. The window's information
architecture and look are KiwiDesk's own: the #678 redesign
deliberately breaks with System Settings, which is explicitly
not the bar. Two obligations follow — don't reject a redesign
surface for breaking System Settings' idiom, and don't read
"GUI ours" as licence for non-standard controls. Simplicity and
intuitiveness stay first and still break ties. When unsure, ask
a `ui-designer` consult framed by these priorities before
inventing a layout.

**Approachable by default, powerful on demand.** A new user gets a
good tiling setup with almost no configuration; that simplicity
must never *cap* what's achievable — beneath every easy surface is
a deeper layer (Lua config, profiles, advanced layouts, per-space
overrides) there when wanted and never required to begin. Depth is
a capability the user grows into, not a cost paid upfront. The
#326 panel is the shape: a glance surface with one "Edit in
Settings…" bridge down to the full editor.

**The GUI curates, Lua is open.** The GUI is the opinionated gate
that decides what most people *should* touch (safe defaults for
the rest); Lua is the unrestricted power layer. A Lua setter
clamps or rejects only genuinely-broken / unrenderable values (an
invisible alpha, a >1 factor, a malformed color) — never to
enforce taste or a ratio the GUI keeps tidy. Risky-but-valid knob
→ hide it from the GUI, expose it Lua-only, and don't add a guard
that second-guesses the power user (KiwiShelf's `dim_factor` and
the Space Bar's `active_dim_factor`: Lua-only, clamped to a
legible range yet free to invert the dim ladder).

## Source-scanning guards have scan ROOTS, and a new tree joins them

Several guards scan directories rather than the whole target, so
a GUI tree outside their roots is not partly covered — it is
silently exempt from a fail-open guard. **A new directory under
`Sources/KiwiDesk` that draws chrome joins `ChromeScanRoots` in
the same change that creates it**, and one that renders a
**schematic** joins `LayoutSchematicPlacementScanTests`' roots
as well. A moved or renamed directory reds rather than going
quiet: `ChromeScanRootsTests` checks the shared list once for
every guard reading it, and a guard declaring its own roots
carries its own root-coverage check. A new root also joins the
`paths:` of every sibling whose guards scan each chrome tree, or
their rules never load there: `ChromeScanRootsTests` ▸
`siblingsLoadInEveryRoot` names them and holds each.

`ChromeScanRoots` is the ONE list of which trees draw the app's
own chrome, and a guard that scans chrome reads it rather than
hand-listing the trees again — the membership test, and why the
list is shared at all, are its own doc comment's. A guard
scanning a different question (the placement scan watches the
trees that draw schematics, which is not the same set) declares
its own roots and says in the suite what makes them narrower.

The Onboarding tree is the worked case: it shipped a raw
`.green`/`.orange` status hero in the first window every user
sees, for as long as it existed, because the lens
stopped at `Settings/`.

`Shortcuts/` is the second, and it says the lesson does not
transfer by being written down once. It shipped the retired
`Color.accentColor` and a styleless `Button`, so on a Mac whose
system accent is not green the ⌃⌥K panel drew a pink chip and a
pink button inside a kiwi app (#1293) — every suite reading
`ChromeScanRoots` blind to one directory at once, which is what
sharing the list buys and costs. **Widen the roots BEFORE the
change that needs them, not after**, and expect the lens to red
on what is already there: doing it after lands new work on a
surface nothing watches, and the reds are the backlog arriving
rather than a regression.

## The Reduce Motion gate

**Every animation started under `Sources/KiwiDesk` names its
Reduce Motion gate IN ITS ARGUMENT** — `reduceMotion ? nil : x`,
or a binding that makes that choice — on both ways in: the
imperative `withAnimation`, and the `.animation(_:value:)`
modifier, whose animation is the FIRST argument (the value it
keys on is the second and gates nothing). One canonical form,
because the alternative spelling cannot be guarded: recognising
`if reduceMotion { … } else { withAnimation … }` needs a
proximity window, and a window wide enough to span the `else` is
also satisfied by an unrelated mention of the word — a function's
own `reduceMotion:` parameter was enough to make every ungated
call inside it unprovable (guard-prover, #989). The three sites
that used it were normalized. A model has no environment to
read, so it takes `reduceMotion` as a parameter from its caller
(`setAutoStart`) and names it at the call.
A literal `.animation(nil, value:)` passes: it refuses the
ambient animation, so there is no motion to gate.

**Outside the Settings window the gate reads KiwiDesk's Reduce
Motion, never macOS's alone** (#3252): a view takes
`\.kiwiDeskReduceMotion` or its model's value, which its host reads
from `ReduceMotion.isOn` once at show and hands to the order-out as
well, so a fade and its order-out never disagree. Only a view the
Settings window alone mounts reads `\.accessibilityReduceMotion`;
a Settings-tree view mounted elsewhere too (a picker in KiwiHub, a
strip in the tour) reads `\.kiwiDeskReduceMotion`, which
`SettingsView` writes from macOS's setting
(`ReduceMotionHomeTests` ▸ `guiReadsTheHome`, `hostsAreWired`;
`ReduceMotionReachTests` ▸ `readersStayInSettings`). A new hosting
root states how it hands the value in `ReduceMotionReachTests` ▸
`hostsAreRegistered`, and one that writes it joins `hostsAreWired`. `docs/design-decisions.md` ▸ *Off reaches
every surface KiwiDesk draws on the desk* carries why.

**And `withAnimation { … }` — no parens — is the shape that
hides.** Swift defaults the animation, so that spelling is an
ungated call a paren-only needle cannot see AT ALL; one shipped
in `ShortcutsSection` and left that whole file unscanned until
the prover found it. The guard matches both spellings and
rejects the argument-less one outright.

The gate drops the MOTION, never the affordance: a caption still
appears and leaves, rows still land in their new order, a scroll
still reaches its target — arriving rather than travelling. The
user-facing statement of that split is `docs/ui-patterns.md` ▸
Interaction states.

**Half the invariant is no invariant**, which is what watching
one spelling cost: #989 gated and guarded every `withAnimation`,
and pointing the same needle at `.animation(` immediately
surfaced 44 ungated sites beside them — the layout schematics'
shared `LayoutSchematic.damping`, and six sites elsewhere
(#1069). A guard green on one spelling reads as
"every animation is gated", which is why the suite's
`entryPoints` is the census of the spellings that START motion,
and **a new spelling joins it in the change that introduces it**.
That obligation is held rather than asked for, as far as a
list can hold it: the spellings nothing scans —
`ReduceMotionCensusTests`' `uncensusedCalls` and
`uncensusedTypes` are the register — are pinned at zero
occurrences, so the first one to arrive reds and its author
gates it and moves the needle across, narrows the needle, or
rules the site in that suite's `ruled` map. What the author
must not do is drop the entry, which un-watches the
motion-starting use along with whatever fired. Both clauses
match through the one whitespace-tolerant walk rather than a
substring test: narrowing a needle to `symbolEffect(` to stop a
disabling spelling firing re-opens the fail-open the walk
exists for, since `.symbolEffect (…)` compiles (guard-prover).
Left to a sentence it would have gone the way of the first
census: one `.transaction { $0.animation = … }` in the
schematics' shared host re-animates every one of them for a
Reduce Motion user, and their own gated chains cover named
values only, so nothing downstream stops it.

**The obligation is `Sources/KiwiDesk`'s**, and a green guard
says that tree honours the setting rather than that the app
does. `Sources/KiwiDeskCore` draws the bars and the border cues
through AppKit and Core Animation, outside this guard's reach,
so **a Core animation is gated at its own site or it is
ungated** — nothing there is covered by being in a tree that
has a guard. An AppKit frame write carries no animation
argument to name a gate in, so Core cannot take the per-call
shape below; the bars take the other one tests-guards.md sanctions —
one home, gated there, routed through by
`BarMotionSeamTests` ([bars-motion.md](bars-motion.md), #1078). The border
cues are the half no guard reaches, so an obligation is all
there is — and it is stated in the file that loads where it
binds, [borders.md](borders.md) ▸ a cue's animation names its
Reduce Motion read at its site, rather than here, where nobody
editing an overlay would meet it.

**A shared animation constant stays a plain VALUE; the gate is
spelled at each reader.** Sharing the TUNING is fine — as a
constant (`LayoutSchematic.damping`) or as a plain value
carried through an environment key (`\.schematicRestage`,
whose default is that constant) — but folding the ternary into
the shared accessor puts the gate one indirection past what a
source scan can follow: deleting it there ungates the lot in
one line while every call-site
binding still mentions `reduceMotion`, and the guard stays green
(guard-prover, #1069). So each reader must spell the ternary in its
own binding — `reduceMotion ? nil : restage` in a schematic's
`damping`. That is duplication the guard can SEE, which
beats an abstraction it cannot — the same trade #989 made in
rejecting the `if reduceMotion { … } else { … }` spelling. A
tuning carried through the environment takes a registered
writer as well, since an ancestor writing it re-paces every
reader beneath: `LayoutStoryWiringTests` ▸
`restageComesFromThePlayer` is the one copy of who may. A
model, having no environment, is the one caller that reaches the
flag through a parameter instead.

**A Core Animation step in this tree takes `reduceMotion` as a
parameter and lands at its end at once under it**, the gate
spelled at each call, since a layer animation has no argument a
`withAnimation`-style gate could name. Its spellings are ruled in
`ReduceMotionCensusTests` ▸ `ruled`, citing the test that pins the
gate (`LookPickerDropTests` ▸ `gatedStepsLand`, #3700).
Reach for one where a SwiftUI motion over a full-screen surface
measures as dropping frames: the look picker's SwiftUI drop lost
about every other frame at 120 Hz, a second `NSHostingView` for it
did not help, and the same drop in layers lost almost none
(device, 2026-11-27; the numbers are on #3700).

`ReduceMotionGateTests` holds it **per call, never per file**:
one gated call and one ungated call in the same file is exactly
what a whole-file needle passes, and five sites shipped ungated
at once because nothing watched them (#989). Its `allowed` map
is the one copy of who may skip the gate, and it is empty by
design — an entry there is a ruling that some motion must run
even for a user who asked for less. An activity indicator is
the case that looks like one and is NOT — `WaitingDot`'s own
doc comment rules what that mark keeps and what it drops, and
`OnboardingProgressRow` never had a claim, the pips it fills
being a static state it draws either way.

## A blocking call from the GUI

A tool or AX call that can wait on another process goes through
`BlockingCall.run`; [core-boundaries.md](core-boundaries.md) owns
the rule (#4015).
