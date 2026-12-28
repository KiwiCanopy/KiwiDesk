---
paths:
  - "Sources/KiwiDesk/Settings/**"
---

# GUI: the census's rows, Simple and search drawers

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## Rows the census renders: presence, notes, Simple, drawers

**Config presence expands the surface.** Anything the user has
MADE — a layer, an imported binding, an override — is drawn on
arrival; a disclosure withholds only the OFFER to create, and
opens on arrival once the first one exists. A drawer of
*settings* opens only when asked, and its shut summary states
their current values, a value not in effect saying so; a broken
state the drawer holds the fix for opens it on arrival (#3261:
Modifier keys opens only while Hyper's remap is refused with a
Take Over, `ShortcutsOfferDisclosureTests` ▸
`modifierKeysOpenInTrouble`;
`docs/design-decisions.md` ▸ *A drawer of settings opens when
asked*). A drawer its own values hold open, as differing gaps do,
passes the condition as `SettingsDisclosure`'s `locked:` and never
ORs it into the `isExpanded` binding: that leaves a chevron that
takes a press and does nothing, and closes the drawer under the
pointer whose drag ends the condition (#4386,
`SettingsDisclosureLockTests`, `MixedDrawerLatchTests`). No scan
finds a new ORed binding, so that is review's. On Shortcuts ▸ Personal, draw each offer open with
its empty state and add control, and collapse only Lua
bindings, shut until a binding exists
(`ShortcutsOfferDisclosureTests` ▸ `personalOffersDrawOpen`;
`docs/design-decisions.md` ▸ *One page, three parts*).

**A row that writes through `SettingsModel.setAppWide` draws
`LiveSettingNote` (#3218):** under its card's title where the
whole card is live, under its own label where it sits among a
profile's rows, hidden where `init.lua` owns the row, and a card
that
would mix the two kinds is split, the live card last
(`LiveSettingNoteTests` ▸ `writersDrawTheNote`;
`docs/design-decisions.md` ▸ A setting that skips Save says so
where it sits; the split, the order and a live row through any
other door are review's). Never a second wording, save Never
dimmed's "and lens", and never colour.

**Add no window-wide switch beside `Simple | Advanced`, and no
depth switch inside either root** — new depth goes behind its
container's disclosure or its row's menu (#2654,
`docs/design-decisions.md` ▸ Settings is one surface; #2737, ▸
Simple is a second root). Draw a control Simple needs with the
component Advanced draws it with, never a Simple look-alike; a
control Advanced draws another way — the Screen menu over a
chip's menu — shares its choices and its one write
(`SpaceScreenChoice`, `SimpleSectionsTests` ▸
`placementHasOneDoor`), and a control Simple draws with another
face takes that face as a parameter of Advanced's own component,
as the Space card hands `SpaceModeMenu` its picture
(`LayoutMenuItemsTests` ▸ `cardHandsTheFace`). `SimpleSectionsTests` ▸ `noLookAlikes`
holds Simple's directory to no look tile, recorder, layout menu or
Screen vocabulary of its own; the rest is review's. Keep every
page Advanced's and store the root
only on the switch's pick (`SimpleRootTests` ▸ `pageFlipsRoot`,
`landingIsNotAPick`). Simple edits the loaded profile alone: a
new caller of `show(.simple, …)` beside `pickRoot` and a
fresh open settles the edit target as they do
(`SimpleRootTests` ▸ `simpleLeavesAStoredTarget`). A control
Simple starts or stops drawing changes `SimpleCoverage` in the
same change, since the save pill reads it to keep a row on Simple
(`SimpleSectionsTests` ▸ `coverage`, `appRowStays`). On Simple
the pill's rows a look pick reaches fold into its one look row
(`SettingsDiffRowSource.lookFolded`): its members are the keys
Core's one `ShelfLook.unpicked` would put back, and its ↺ is that
call; Advanced never folds (`SimpleLookRowTests`). Simple offers
no preview panel: each Space card's picture is its preview, drawn
from the one `simplePreviewSettings` so a hovered look reaches
every card, and lights its own Space (#2777, `SimplePreviewTests`
▸ `pictureReadsTheHover`). **Key no shell animation
on the page shown**: the shell's motion keys on the root alone
(`ShellMotionWiringTests` ▸ `shellMountsTheMotion`,
`ShellMotionTests` ▸ `pagesSwapAtOnce`)
— a page case in that key brings back a morph on every sidebar
click. **Change the root through `SettingsModel.show(_:arrival:)`
alone**, which writes how it arrives beside it: a second writer
of either cuts a switch short or plays one on a fresh open
(`SettingsDestinationWriterTests` ▸ `arrivalCallers`,
`ShellMotionTests` ▸ `openIsStill`, `SimpleRootTests` ▸
`storedTargetKeepsTheArrival`). **A row's
menu is never the only door to an editor a row opens**: it is
invisible at rest, so the row also draws a button, as every Space
row's Customize does (#2674, `SpaceCustomizeButtonTests`); a
choice inside a menu the user already sees may stay there. So a row
whose gate says the thing is already there is
`SettingTier.immediate`, never `.showMore`, and its gate is what
gives the tier meaning — `immediateRowsAreGated` pins that every
`.immediate` row carries one. Reading such a row as `.showMore`
hides a user's own configuration from them, which the Shortcuts
area shipped once. The argument is in `docs/design-decisions.md`.

**A GATED string's audience is decided by its gate, not by the
surface it renders on.** Weigh a string against *who can see
it*, not against where it sits: a sentence behind a
power-user-only condition has a power-user reader by
construction. #1071 shipped the first shell command in Settings
copy on that reasoning — the login switch's inert caption, which
cannot render for anyone who did not run the CLI to reach that
state. **A second one owes the same test**: name the gate that
makes its reader a CLI user, or the command does not go in.
This is not licence for ungated copy — an ungated caption is
read by everyone, and the GUI curates for them. The argument is
in `docs/design-decisions.md` ▸ Open at login.

**And the command is an ARGUMENT, never words in the frame** —
`CommandLiteralCatalogTests`. Spelled into the sentence it
reaches a translator, and both answers are wrong: translating it
yields a command that does not exist, keeping it verbatim trips
`english_residue` and `merge-keys` discards the correct work.
Interpolated, it is stripped before that check and never enters
a catalog.

**A live preview that takes a window count owes the arithmetic
a guard, not a source scan.** Layout Defaults' schematics
simulate the count the preview's slider supplies, and a
schematic that takes the count and draws a constant satisfies
every substring a scan can look for while answering nothing —
guard-prover shipped that mutation past the first cut of
`LayoutSchematicCountTests` — the general form of that failure
is [rule-authoring.md](rule-authoring.md)'s "Prove a new guard
reds". So each schematic's count-derived
quantity is internal rather than private and asserted directly,
and the source scan stays only for what arithmetic over
existing types cannot see: a NEW schematic that never took the
count. A suite reading those quantities is `@MainActor`, since
they are `View` properties and reading one off the main actor
traps the runner instead of failing an expectation. One residue
is knowingly unguarded and stated so it is not mistaken for
coverage: nothing pins that a schematic's `body` still *draws*
the quantity it derives, so a correct derivation feeding a
constant frame passes.

**A census-named row that draws no visible label authors its
label key as an `.accessibilityLabel` — and gives back whatever
that label displaced.** The App Rules value menus are the worked
case: neither draws a label of its own — each list's title says
what its one column is (#1608) — while the census names both
rows, by `app_rules.space` / `app_rules.float`. A card title is
no substitute for the modifier, and must not be offered as one:
it names the list, not the control, so the menu has nothing else
to be called. That one call site is
load-bearing three ways — VoiceOver has nothing else to
call the control, `SettingKeyLocaleTests` requires the key in
every locale, and search indexes it — and dropping it is silent
in all three until a locale prunes the key.
`AppRulesCensusRenderTests`' `facetsKeepTheirLabels` matches the
modifier's SHAPE over stripped source, because an earlier cut
accepted any mention of the key and went green when the
modifier became a `.help()`, leaving the menu with no
accessibility name at all.

The second half is not a nicety, and this instruction is what
produced the defect that forced it: **`.accessibilityLabel`
REPLACES the name SwiftUI derives, which for a `Menu` is its
current choice.** Both facet menus announced "Space, pop up
button" and never *which* space, for as long as they shipped —
a sighted reader reads the value off the menu's own label, so
nothing looks wrong, and every guard was green because the label
was exactly where it was required to be. So a control named this
way owes an `.accessibilityValue` carrying what it announced
before, keyed per control on that control's OWN value expression
(`AppRulesCensusRenderTests` ▸ `facetsAnnounceTheirValue`, which
a count of two satisfied with both values on one menu and the
other silent). Draw and speak it from one expression wherever the
cell is a word; where it cannot be — a cell drawn as a GLYPH a
screen reader reads as nothing, which is an override
tombstone's em dash on either App Rules list — author the
spoken variant beside the drawn one and keep the pair in step.
`AppRuleListsWiringTests` ▸ `tombstonesSpeak` holds that each App
Rules menu speaks its word; nothing scans that a pair stays in
step. Read the rule as: whenever you
name a control for VoiceOver, ask what naming it took away.

**A capability unlocked in one list stays scoped to that list**
(#678). Once a profile carries a single shortcut override, the
override affordance is live on every row of that list — never
re-earned per row — and it turns nothing on elsewhere in the
app. `ShortcutsCapabilityUnlockTests` holds those two.
The third clause has no guard because it needs no code —
**never give an override resolver a display parameter**;
`KeyLayerOverride.resolved(onto:)` takes a base list and
nothing else, and a flag deciding which shortcuts fire is a
second config the user cannot see.
Container-level greying is census-driven there (the container
gate plus `exemptFromContainerGate`), but a ROW's grey
predicate stays wiring-owned even in a census-rendered area —
the census `gate:` names the owning setting, the exact
predicate (resolved shown-bar values, auto sentinels) lives in
the row builder. A Phase 3+ area copying the Bars shape copies
that split too; don't expect editing a row's census gate alone
to change on-screen greying — and the reverse obligation holds
in census-rendered areas: **retargeting a row's grey predicate
updates that row's census `gate:` in the same change set**, or
the declared owner and the wiring drift apart with every test
green. Until
the *other* areas render from the census, their hand-written
views stay the behavioral authority — so **a change to a
Settings row's placement, its `GreyOut`/`disabled` gating,
or its `L()` keys updates the matching `SettingKey` entry in the
same change set.** The census's gates were transcribed from the
live wiring once; nothing mechanical can re-derive them from
views, which is why the obligation sits here, where every
`Sources/KiwiDesk` edit loads it. The 4f guards
(`SettingKeyCensusTests`, `SettingKeyLocaleTests`,
`SettingKeyModelParityTests`) catch the model and locale halves;
placement and gating drift only a reviewer — or this rule — can
catch. Text stays key-only: `scripts/extract-keys` reads the
views' `L(key, english)` call sites, so a change that deletes a
view must re-author its keys through a scanner-visible shape in
the same change or the keys are pruned from every locale.

**A census row placed in a container a `SettingsDisclosure`
draws collapsed owes a catalog CHILD of that drawer, keyed on
its label key, and a `.searchAnchored` at its render site — or
its search hit lands with the drawer shut and the row
unrendered (#1250).** A census hit resolves to the catalog
control carrying its label key (`SettingsSearchIndex.row(for:)`),
and the drawer expands only for its own `childIDs`, save one that
declares `opensOnOwnTitle` (`LayoutPreviewFoldTests` ▸
`opensOnItsOwnTitle` holds that to the live preview); an
anchor-less row lands on the destination root (under `.layoutMode`,
on that layout's card), which for a drawer's interior is a page showing nothing it named. A drawer
declared WITH children joins the register in
`SettingsSearchDrawerAnchorTests` — whose
`drawerHitsOpenTheirDrawer` reads each registered container's
indexed `.showMore` census rows live and requires each to resolve
to a child exactly one of its drawers expands for — and a
drawer declared CHILDLESS joins `SettingsCatalogDrawerTests`'
register with the reason it carries none; each register is
pinned against the catalog by reflection
(`filledRegisterIsComplete`, `childlessDrawersArePinned`), so
a drawer in neither reds. Name a drawer whose children carry no
census row in `filledRegisterIsComplete`'s union, with the reason.
Those suites read the CATALOG and never the view: the `.searchAnchored` half is
`SettingsCatalogSiteTests`' (a declaration no view references)
and `SettingsCatalogArgumentTests`' (a mount counted once), and
neither register sees a mount deleted while its declaration
stays. `GeneralAdvancedControls`, the two
bars' Style children and the Gaps drawers' `GapEdgeControls`
are the shape. The census↔catalog join reads the label key and
no instance (`SettingsSearchJoinTests` holds that no two
catalog entries in one destination carry one census row's
key), so two census rows sharing a label key stay anchor-less
until the census row carries an instance the join can read,
never resolved onto the first declared; which rows the fill takes at
all is `docs/design-decisions.md` ▸ *A search hit lands on the
control only where the section hides it* (#277).

**A behaviour card's switch takes the card's own catalog key as
its census label**, since the checkbox is named by the card's
title; its options row's drawer then carries the census rows
behind it like any drawer above (`SettingsSearchJoinTests` ▸
`cardSwitchesTakeTheCardsKey`, #4152).
