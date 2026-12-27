---
paths:
  - "Sources/KiwiDesk/Settings/**"
  - "Sources/KiwiDesk/StatusItem*.swift"
---

# GUI: the settings census, its gates and masters

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## The settings census (#678, redesign coexistence)

`Settings/Census/` records every setting's redesign placement,
tier, gate and text keys, and the redesigned GUI renders from
it. **Bars, Looks & Animations, Shortcuts,
Layout Defaults, App Rules, General, Gaps & Borders, Spaces &
Layouts, Profiles, Screens, Behaviour, the Mac Checklist, AI,
KiwiVision and KiwiHub render from it now** (#678 Phases 2-3;
#1365; #1685; #4166; #2103 — every KiwiVision card walks its list, save the lens
strip, one bespoke key drawing a page per live lens as Profiles
does, a landing into KiwiVision naming no lens and a lens page's
cards anchoring nothing (`KiwiVisionLensWiringTests`),
`KiwiVisionCensusRenderTests` ▸ `levelsCardWiring`,
`clearCardWiring`): each
carries its own order list and a census-render suite pinning that
order to the census (`MacChecklistRowOrder` /
`MacChecklistCensusRenderTests` is the worked pair; its
`bespokeContainers` is empty, and `MacChecklistCensusRenderTests`
▸ `containersWalkTheirLists` holds that every container walks its
list), so a row in a
`ForEach`-rendered container moves by editing the census — with
the bespoke edge below. This bold list is itself a hand-kept
claim with no guard,
so an added area joins it here in the same change that ships its
`*RowOrder` (General was silently dropped from it once).

That promise has a stated edge in Shortcuts, and reading it as
unqualified will waste your afternoon: some containers there
are BESPOKE views, not `ForEach`es over an order list. Their
order lists exist so the census still records those rows for
the placement table and for search, and the guard holds their
MEMBERSHIP, but editing one moves nothing on screen. Which ones
is data — `ShortcutsRowOrder.bespokeContainers`, the one copy,
asserted by `ShortcutsBespokeContainerTests`, whose table of
order lists is a census held against the declarations in every
`ShortcutsRowOrder` body (#1121), so an order list added without
a row reds — and another going bespoke has to edit that set;
check it before assuming an edit will show up. AI's setup card
is bespoke the same way (`AIRowOrder.bespokeContainers`, its
mount needled by `AICensusRenderTests`); its ready-made prompts
walk their list. KiwiHub's Sides card is too
(`KiwiHubRowOrder.bespokeContainers`): one key draws a row per
side, in the order the user keeps (`KiwiHubCensusRenderTests`). Layout Defaults' Maximize card walks two lists: its
table walks `LayoutDefaultsRowOrder.maximizeColumns`, and a row
outside the table joins `LayoutDefaultsRowOrder.maximize` after
those columns, which the card walks below the table
(`LayoutDefaultsCensusRenderTests` ▸ `maximizeRows`,
`MaximizeFollowFocusRowTests` ▸ `cardWalksTheList`, #3280).

General, Gaps & Borders, Spaces & Layouts, Profiles, Screens
and Behaviour push that edge wider: EVERY container in them is
bespoke
(`GeneralRowOrder.bespokeContainers` /
`GapsBordersRowOrder.bespokeContainers` /
`SpacesRowOrder.bespokeContainers` /
`ProfilesRowOrder.bespokeContainers` /
`ScreensRowOrder.bespokeContainers` /
`BehaviorRowOrder.bespokeContainers`, each the whole set,
asserted by `bespokeMeansNoForEach` in each area's render suite),
so their order lists are membership-and-search only and editing
one moves nothing on screen. In Profiles the reason is
structural rather than incidental: every container there expands
one key into a row per live instance, which is what an order-list
`ForEach` cannot express at all — the paragraph below owns that
seam. Screens is the far end of the same argument and worth
knowing before you look for a list to reorder: its placement
container is a PICTURE, positioned by the real screen
arrangement (`ScreenArrangement`), so its rows have no reading
order to state — a card's place in the picture is where that
screen is on the desk.

**The census's unit is a SETTING, and one setting may draw many
rows.** A keybinding family is the worked case: `focusDir` is
one census case that puts four rows on screen and `goToSpace`
one that puts a row per live space, so the Shortcuts area needs
a second seam the plain areas do not — an order list saying
*where a family sits* and `ShortcutsFamilyRows` saying *what it
draws*. Profiles has the same pair (`ProfilesFamilyRows`), and
there the expansion is per live INSTANCE in every container it
draws — a row per saved profile, per Desktop, held by
`instanceCounts` in `ProfilesCensusRenderTests` because set
equality over `SettingKey` cannot see a collapse to one row.
A view-local selector that narrows such a family to one part at
a time — the Desktop bindings' Screen count menu (#3644) — leaves
the census listing every instance, and its choices cover every
part the expansion draws (`DesktopBindingCountPickerTests` ▸
`choicesReachEveryGroup`).
Screens has the pair too (`ScreensFamilyRows`), and adds the
case where several families must be read TOGETHER: its three
placement families partition the declared spaces — carded (a
chip), following main (a chip in the Follows main screen strip,
or on the one card where there is no strip), or waiting on an
absent screen (a row of its own) — so each one's own count can
be right while a space falls through all three. Only a guard
over the UNION sees that, so a family joining or leaving that
partition joins `ScreensCensusRenderTests`'
`everySpaceLandsExactlyOnce` in the same change. An
area whose keys expand this way owes both halves and
a guard over each; **which keys may legitimately expand to
nothing is data, never a skipped branch**, because a renderer
reading `rows(for:) ?? []` cannot tell a hand-drawn container
from a family that lost its rows, and a guard that skips `nil`
goes green on exactly the disappearance it exists to catch
(proven against `ShortcutsCensusRenderTests` before it shipped).

**A census `gate:` is resolved through its area's gate
resolver — whatever the gate decides.** Not "presence gates are
census-owned and greying gates are wiring-owned": `BarsGates`
already resolves census gates and everything it decides is
greying, and `SettingRuntimeGate`'s cases split across greying,
surfacing and hiding, so that line would cut the enum in half.
The rule that needs no guessing:

- a declared gate is answered by the resolver
  (`BarsGates`, `ShortcutsGates`, `AnimationsGates`), never
  re-implemented inline beside it — a renderer whose predicate
  drifts from the declaration greys the wrong row, or hides one
  entirely, and the tier case is invisible by construction
  (`ShortcutsGateTests`, written after three such
  violations passed the whole suite);
- a predicate the resolver **cannot** answer from the declared
  owner — resolved shown-bar values, auto sentinels, live editor
  state — is a wiring predicate and was never a census gate;
- **which declared gates the resolver cannot answer is data**
  (`ShortcutsGates.resolved` / `.resolvedElsewhere`), so
  the gap stays deliberate and a new gate landing in neither
  set reds;
- **a CONTAINER `.runtime` gate whose condition is an OS
  accessibility flag is read from `@Environment` at the card**
  — the Motion card under Reduce Motion, the Liquid Glass card
  under Reduce transparency (#1418) — never through a resolver
  or a shared accessor, for the reason [gui.md](gui.md) ▸ The Reduce
  Motion gate gives: an indirection the seam scan cannot follow hides
  readers. What pins it instead of a `resolved` register is the
  pair of needles such a card owes in the same change —
  `GreyOutParityTests` for the dim and `GreyOutAnchorTests` for
  the reason on the header `?` — and `ColorsCensusRenderTests`
  ▸ `accessibilityGreysAreContainerGates` derives which
  containers carry one, so a third joins both needles and that
  derivation.

The census gate resolvers share ONE shape (convergence
2026-08-03): a struct keyed on a row's own `SettingKey` — and,
where the area block-greys, `containerReason(for:
SettingsContainer)` — returning a REASON case rather than a Bool,
with a `GateHelp.sentence(for:)` companion where the reason is a
grey the user reads, and the answered / answered-elsewhere split
held as `resolved` / `resolvedElsewhere: Set<SettingKey>`. The
shape carries every flavour a census gate can be: a container
block gate (`BarsGates`, `GapsBordersGates`), a saved-config
`.runtime` GREYING gate (`SpacesGates`' `.spaceHasNoOverrides`),
and a `.runtime` SURFACING gate (`ShortcutsGates.onlyDefaultLayer`,
whose non-nil reason WITHHOLDS a row behind its offer rather than
greying it — so that one resolver carries no `GateHelp`, there
being no inline sentence to render). **A census-rendered area
resolves its declared census gates through a resolver of this
shape; a Bool-returning or otherwise divergent census-gate
resolver is the regression this convergence removed.** Each
area's gate-wiring suite pins that its VIEWS consult the resolver
rather than re-deriving the predicate inline — the dead-resolver
trap General shipped, where the resolver was built only in tests
(`BarsGateWiringTests`, `GapsAndBordersGateWiringTests`,
`ShortcutsOfferDisclosureTests` ▸ `cardsOpenOnArrival`), gate-granular
so a file resolving two gates reds if EITHER goes hand-rolled.
A gate joins `ShortcutsGates.resolvedElsewhere` only when it is
a live-editor-state predicate no resolver input can answer, never
because of a shape split, which no longer exists — a fact the
resolver can be HANDED, as the layout plate's switch is handed
`guiManaged` (#2144), is resolved there.

**A master whose followers disagree acknowledges; it never takes
a census gate** (#1383). Dimmed means "takes no input" on every
channel, and `SettingsSlider` refuses the drag, the nudge and
focus on the bit that dims it, so a greyed-but-writable master
would be a live control drawn dead. The master stays live over
a "mixed" readout, answers the resolver's `followersDiffer` —
`GapsBordersGates.acknowledged` is the one register of who does
— and hands that answer to its label's `?`, the first edit
converging every follower (`MasterDivergenceRegisterTests` ▸
`acknowledgedRegisterIsExact`, `GapsAndBordersGateWiringTests`
▸ `gapMastersAcknowledgeAtTheLabel`).

The Liquid Glass master is a ruled exception to that
register: it answers its `?` from `LiquidGlassAgreement`
(`Sources/KiwiDesk/Settings/SettingsModel+Glass.swift`), the ONE
comparison both its binding and its row read, and never joins
`GapsBordersGates.acknowledged` (`LiquidGlassMasterTests` ▸
`divergenceSeen`, `LiquidGlassMasterTests` ▸
`rowConsultsTheAgreement`). A new master answers through one of
the homes this section rules, or a home of its own is ruled here
before it ships — otherwise the homes ruled here stop being the
whole census of who acknowledges.

The "Shortcuts use" switch (#2460) is a ruled home of its own: its
followers are the rows on the other base, which no stored setting
names, so it acknowledges them with the list under it — each row
and its reason, read through the one
`SettingsModel.rowsLeftOnStandard` — rather than the label's `?`,
and joins neither register (`ShortcutBaseSwitchModelTests` ▸
`leftRowsAreReasoned`, `ShortcutBaseReachTests`).

The KiwiShelf Show and Position masters (#4152 ▸ lane 6) are a
ruled home of their own: a master there also says where the
difference is set, so its `?`, the caption under it and that
caption's link all read the one `BarMasterSplit`, never a second
comparison, and neither joins the register (`BarMasterSplitTests` ▸
`helpFollowsTheSplit`).

A Space's own gap masters (#1775) are not a home of their own: they
are the gap masters again, drawn by the one `GapsMasterRow` and
reading `GapsBordersGates.outerDiffers` / `innerDiffers` over the
Space's own value instead of the global one. A further editor of
a `Gaps` value takes the same row and the same two comparisons,
never a copy of either (`OverrideGapsRowTests` ▸
`gapsRowSharesTheMasters`).

The minimum window size master (#2237) is a ruled home beside
`GapsBordersGates.acknowledged` and `LiquidGlassAgreement`, and
joins neither: its followers are the per-layout values in
`MinWindowSizes`, so it answers its `?` and each axis's "Mixed"
readout from their own per-axis agreement, read through
`SettingsModel.minSizeShared(_:)` and `minSizesDiffer` alone —
the drawer's hold-open reads the same verdict, and the rows'
view compares no stored value itself (`MinWindowSizeMasterTests` ▸
`masterReadsOneVerdict`). The narration fold
(`SettingKey.summarizes`, #2450) is a ruled second reader of the
gap and minimum-size masters' agreement, held to each master's
own readout by `SettingsSummaryGroupTests` ▸
`foldAgreesWithTheReadout`.

A role group's colour in Colors & glass (#1857) is another
home, ruled: its followers are the group's ticks — scratch state
no stored-setting register can read — so it answers its title's
`?` and its "mixed" readout from `RolePaint.mixed` alone, both
needled by `RolePaintTests` ▸ `mixedIsWired`, and joins neither
register. A further master whose followers are scratch takes the
same shape, its own pure value with both channels needled.

**Consulting a resolver is not drawing what it answered, and a
SURFACING gate leaves nothing behind to prove the difference.**
A greying gate ends in a dimmed control a test can find; a
surfacing one ends in an `if` inside a `body`, and every guard
above it — the resolver's own suite, the census parity, the
family expansion — passes whether or not that `if` was ever
written. Monitors shipped a cut where five such branches could
each be deleted with the whole suite green (guard-prover,
2026-08-04): the orphaned-pins card, both of the picture's
notes, the chip overflow and the tray. So a view drawing off a
resolved answer owes a needle naming the BRANCH, not only the
consult — `ScreensGateWiringTests`' `surfacingBranchesAreDrawn`
is the worked example, and a new surfacing branch joins it in
the same change. Two authoring rules the same run paid for:
key a needle on the site that USES the value (a bare
`overflowChip(` matched the helper's own declaration; a bare
`rows.chips(on:)` matched a tooltip while the chips went
hand-rolled), and strip comments before matching, or a comment
quoting a deleted key stands in for the call site.

Where the value is already arithmetic, the paragraph on live
previews in [gui-census-rows.md](gui-census-rows.md) owns which
half a scan is for; a branch that was never written at all is
what it cannot see.

`ColorsAndGlassGates` is deliberately NOT one of these resolvers
and is not the regression the rule names: it answers no census
`gate:` of its own. It DELEGATES the two bar block gates to
`BarsGates` (`var bars`), and otherwise picks the SENTENCE for
greys whose owning switch lives on ANOTHER page — a `Bool` +
`String?`, `@MainActor` wiring-and-copy job, not census-gate
resolution. The line is whether the thing answers a declared
census `gate:`; if it does, it takes the shape.
`LayoutDefaultsGateTests`' `everyGatedRowIsResolved` holds both
halves: it reds when a ROW gate this resolver does not answer
appears, and it pins that no container in the area declares a
gate at all — because the resolver has no `containerReason` arm,
so a container gate here would grey nothing, silently, and the
row-gate net cannot see one. A resolver returns the *reason*
rather than a Bool where the area greys with an explanation
(`LayoutDefaultsGates.InertReason`, rendered by
`LayoutDefaultsGateHelp`) — why-you-cannot is always inline, so
the grey and its sentence must not be two decisions that can
disagree, and a reason CASE keeps the whole resolver assertable
off the main actor.

## Every action has a verb or a ruled exemption (#4187)

**A Settings action or a status-item menu action ships with a
dispatched verb, or falls in one of the exemption classes of
`docs/design-decisions.md` ▸ *What the GUI can do, the CLI can
do*.** A Lua-only record is no verb here, since the CLI and the
socket cannot send it. An action that fits no class waits for a
ruling in its issue before it ships GUI-only. Being destructive
exempts nothing: the verb ships, and
[core-boundaries.md](core-boundaries.md) routes it.
`ActionVerbParityTests` holds it: a new action joins the
`ActionRoutes` maps with its verb, its exemption and reason, or the
issue that owes the verb, and a verb that ships turns its gap into
a `.verb` in the same change. Never raise a gap count to land an
action (`ActionVerbParityTests` ▸ `gapsOnlyShrink`, #4188); no test
can refuse that, so review does. The suite's own doc says what it
cannot see.
