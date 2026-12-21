---
paths:
  - "Sources/KiwiDeskCore/Localization/**"
  - "Sources/KiwiDeskCore/Resources/Locales/**"
  - "scripts/extract-keys"
  - "scripts/merge-keys"
  - "scripts/rename-key"
  - "scripts/drop-key"
  - "scripts/localization_guards.py"
  - "docs/translating.md"
  - "docs/localization-naming.md"
---

# Localization (issue #9)

Canonical for this subsystem (AGENTS.md §5 indexes it).
`Resources/Locales/*.json` is **generated / translation-owned**.

## Call sites

Every GUI string routes through `L("key", "English")`
(`LocalizationManager.swift`). English is the source of truth,
inlined at the call site, with per-key fallback when a locale
omits a key. Two exceptions are ruled. Everything drawn INSIDE
an update-notes card — headings, dates, links — reads
`UpdateNotesEnglish` and never `L()`, because the notes it frames
are English (#1849); the strip, the title and the buttons around
the cards stay `L()` (`NextOnMyListTests` ▸
`cardsSpellNoLocalizedString`). The AI page's setup prompt is
the second ruled exception (#1685): it is copied for an AI app's
model, which needs its command path and JSON verbatim, so it is
English with a "Reply in <language>." line and never `L()`
(`AISetupRowWiringTests` ▸ `setupPromptStaysEnglish`).

A value interpolated into a sentence (a name, a count) MUST go
through the `L(key, english, args...)` overload with **positional**
`%1$@` / `%1$d` specifiers, never `+`-concatenated fragments — a
translation can't reorder pieces stitched together in Swift, and
many languages need to.

**An interpolated value must not have to AGREE with the sentence
it lands in.** A name and a number never do (a COUNT carries its
own bullet further down — nothing may have to agree with that
either). A word that does — an adjective, a noun in a case the
frame sets — must not be handed around as one shared value: the
translator of that value never sees the frame, and two frames
wanting different cases cannot both be served. Author one key
per resulting sentence instead. English is where this hides,
since its adjectives do not inflect and always precede their
noun, so the call site reads correctly in the one language the
author checks. Nothing scans for it; what is held are the
sub-classes fixed so far — #1110's four track rows, pinned by
`TrackRowSentenceTests`, and #1287's App Bar cross-reference,
where a shared `common.on` participle went into two frames
whose noun is feminine in four catalogs, pinned by
`AppBarXrefSentenceTests`.

Ask whether the value must change form BETWEEN the frames it
serves, not whether it is a word. `keybinding.dir.*` next door
is words and is not this defect: "Focus window %1$@" and "Swap
with window %1$@" put the value in the same role, so whatever
form a locale finds serves both (`de` "links", `ru` "слева",
`ja` "左"). A second frame that puts the value somewhere else
is what a shared value cannot survive.

#1110 is the worked case: `keybinding.seq.next` / `.prev` —
"next" / "previous" standing alone — went into "Move window to
%1$@ track" and "Swap with %1$@ track". Five catalogs rendered a
row ungrammatically from the day it shipped — `de` "in den
nächste Track", `it` "sul track successiva", `ja` "トラック 次 に
移動", `ko` "트랙 다음(으)로 이동", `zh-Hans` "轨道 下一个". `ru`
paid the other half of the cost, and it is the half worth
knowing about: no form of «следующий» serves both frames, so
that catalog escaped by REWRITING the swap row as a coordination
— "Поменять местами текущий и следующий Track", naming the
current Track only to dodge the instrumental the natural
sentence wants. A frame like this does not always ship a visible
defect; it can instead spend the translator's only way out.

A key joins `common.` only when the same ENGLISH names the same
ACTION at every call site, **checked at each site rather than
inferred from the two values being byte-identical**. Identical
English is the symptom that prompts the look; two surfaces
happening to say "Open" is not one key. Where the test passes,
merge with `scripts/rename-key` — one key cannot disagree with
itself across ten locales, and a twin can, silently, at the next
round that touches one of them. Where it fails, an area-owned
key in each namespace is correct even when the two read alike.
Say in the merge which call sites you verified: nothing can
re-derive that they route to the same behavior, and `common.`
is one careless merge away from being a drawer.

**A localized value is COMPUTED per read, never stored in a
`static let`.** A `static let` is a lazily-initialised global: it
resolves `L()` once, at first touch, and caches for the life of
the process. `LocaleScopedRoot` rebuilds the whole view tree on a
language switch, so every per-read call follows — but it cannot
recompute a stored value, which keeps whichever locale was live
at that first read. The symptom is order-dependent, not
page-dependent, which is what made #1311 read as "only the Bars
page": the page visited while German froze German, and its twin,
first opened after the switch, was correct. Reach for a computed
`static var`; where an expensive value must stay cached, cache
the value and apply the localized part per read
(`BrandAssets.menuBarIcon`). Storing a CLOSURE that resolves
`L()` later is the sanctioned deferral, and `NavCommand` is the
one type that does it — its `displayLabel` / `help` /
`unavailable` are resolved by `resolvedLabel` at read.
`LocalizedStaticStorageTests` holds this over both source trees,
and an entry added to its `allowed` map must name what makes
that survivor safe. Know the reach: it follows a helper only
within ONE file, so a store fed by another file's localized
helper is review's, not the guard's.

The GUI language pick persists in `UserDefaults`
(`LocalizationPreference`), never `gui.json` — it is documented as
side-effect-free and must never create a sidecar or flip
`KiwiCore.isGuiManaged`.

## Never hand-edit a catalog

`en.json` is regenerated wholesale by `scripts/extract-keys` from
real call sites (it scans both `Sources/KiwiDesk` and
`Sources/KiwiDeskCore`, and ignores `//` / `///` comments so a
doc-comment example can't leak a phantom key). Since Phase 4 it
is ALSO read at runtime: **a surface that renders a
census-labelled key away from its owning row (diff rows, the
search index) routes through `SettingsCensusLabel`**, which
loads the manifest as its English fallback — never a second
`LocaleCatalog.load("en")` of its own, or two cached English
copies drift. `DetailPanelTests` pins the caller set; the
amendment is stated on `LocaleCatalog.load` and argued in
`docs/design-decisions.md`, and it changes nothing about
authoring: English still lives at the call sites, and a view
deleted in a restructure still re-authors its keys in the same
change. AI agents must not
hand-edit **any** `Resources/Locales/*.json`. Use the scripts:

| Task | Command |
|---|---|
| Translate a locale | `scripts/extract-keys <locale>` → `scripts/merge-keys <locale>` |
| Rename a key, keep translations | `scripts/rename-key <old> <new>` |
| English **meaning** changed | `scripts/drop-key <key>` (same change set) |
| One locale's translation is bad | `scripts/drop-key --locale <locale> <key>` (a live worksheet can carry the retired text back — see the carry predicate below) |
| Remove orphans | `scripts/extract-keys --prune` |

**A re-mint must never silently discard drafted work.**
`extract-keys <locale>` rewrites `missing_<locale>.json` from
`en.json` against `<locale>.json`, so it reads the worksheet
already on disk and carries across every non-empty `translation`
whose English still matches; a draft it cannot carry — for any
reason, a malformed entry included — is echoed with its text,
and a worksheet that will not parse is refused rather than
overwritten. `LocaleWorksheetCarryTests` holds the carry,
`LocaleWorksheetDiscardTests` what is dropped and said aloud,
and `LocaleWorksheetRefusalTests` the three ways a worksheet
stops being readable; `read_drafts` and `write_missing` in
`scripts/extract-keys` carry the reasoning per function.

That is a property to preserve, not a convenience: between
minting and merging, the worksheet is the ONLY copy of the work
in it — `locale-worksheets/` is gitignored, and `merge-keys` is
the one thing that moves a translation OUT of it. The re-mint
used to ignore that file and write every slot empty, which cost
a translator everything drafted since the last merge and
reported "N missing key(s) written" exactly as a first extract
does. Picking up newly-added English mid-draft is the ordinary
reason to re-run the extractor, so the destructive path was also
the intuitive one.

**A silent drop is the failure mode, not an unusual one** — the
fix's own first draft reintroduced it three times over, reading
a malformed entry as "nothing to save" when a bare-string entry
IS the draft, missing the field-name typo that leaves an entry
with no `translation` at all, and classifying a non-UTF-8 read
as a crash rather than a refusal. So: **a branch that drops text
a human typed names it on stderr and earns a case in
`LocaleWorksheetDiscardTests`.** Silence is reserved for a
branch that provably discards nothing — an empty slot, a null
entry — and a `continue` is where this keeps going wrong.

**A draft is carried only while its stored `source` still equals
the current English** — the same rule `merge-keys` merges by.
Once the English moves the draft translates text the app no
longer shows, so the slot is cleared and the loss reported;
carrying it would hand the translator a worksheet that looks
finished and a `merge-keys` run that silently refuses it.

**Keep the two scripts agreeing, and keep that agreement
guarded — the prose alone has already failed.** Each script
decodes the worksheet itself, and `read_drafts` was written with
`merge-keys._load_map` open beside it and still omitted
`UnicodeDecodeError`, so one refused where the other dumped a
traceback while both suites stayed green. Two guards hold the
two halves: `LocaleWorksheetDecodeParityTests` feeds one damaged
worksheet to BOTH scripts and demands the same verdict, and
`LocaleWorksheetCarryTests` ▸ the round trip proves a carried
draft is still one `merge-keys` will take. A new way of being
unreadable joins the parity suite's case list, which is what
demands it of both at once — the two are one round-trip, and a
carry rule looser than the merge rule strands work in the gap
between them.

`drop-key` in the same change set makes every locale fall back to
the new English and puts the key back on the to-translate list.
Cosmetic English edits (typo, punctuation) **keep** translations.
The per-locale form exists because the content guards report per
locale — dropping every copy would discard good work. See
`docs/translating.md`.

Because the same English text can in principle be authored at two
call sites for one key, `extract-keys` fails loudly on any such
drift rather than silently picking one.

## Only catalogs live in the catalog directory

Nothing but a flat `{key: string}` catalog may be added to
`Resources/Locales` (or `site/src/i18n`) under a `*.json` name —
that glob is how every reader of those directories finds its
input. A tool that mints a working file writes it under
`locale-worksheets/` — outside every tree a target ships from,
and `scripts/locale_paths.py` is the one definition of that path,
imported by both scripts that touch it rather than re-derived.
The `KIWIDESK_EXTRACT_*` env overrides belong to `extract-keys`
alone; `merge-keys` refuses to run while any is set (#1107,
`MergeKeysOverrideRefusalTests`), because honouring half the
family once rewrote a developer's real catalogs under a harness
that believed it was sandboxed — its one sanctioned harness is
the repo-shaped `ScriptFixture`, which needs no env hook, and a
new script wanting a quick env-var test hook must meet the same
bar rather than widen the family.
`LocaleWorksheetLocationTests` pins where `extract-keys` writes
and `LocaleWorksheetRejectionTests` pins that one found among the
catalogs is still *rejected*. Two rejections exist, deliberately:
`validate_locale_files` in `scripts/extract-keys` (reached by
`--check` and `--prune`) and the `CFBundleLocalizations` glob in
`scripts/build-app.sh`, which `AppPlistLocalizationTests` pins —
the packager needs its own because it is the path that produces a
signed artifact without running the gate.

**A reader that would *decode* a file must never skip one it
cannot** — name it instead, the way `SettingKeyLocaleTests` and
`LocalizationModeNamePolicyTests` do: skipping is how a misplaced
file survives, and the skip is invisible in a green run. A walker
that enumerates locale *codes* and decodes none of them is the
exception and filters `missing_` by name (`shipped_locale_files()`
is the authority the Swift one mirrors —
`LocalizationRegistryTests`); that filter exists so a walker
cannot rewrite or mis-report a stray worksheet before a rejection
has named it, and it must carry a comment saying so rather than
reading as an assumption about what lives there.

The cost of getting this wrong is spread across readers that have
no idea a translation pass is open: SwiftPM `.copy`s the whole
directory into the bundle, `LocaleCatalog.availableLocales()`
offers every `*.json` stem but `en` as a language,
`scripts/build-app.sh` globs the same directory for
`CFBundleLocalizations`, and the Swift guards decode all of it as
flat maps — which is how one `missing_de.json` read as a
`DecodingError` naming an innocent key.

`extract-keys --check` runs unconditionally in `scripts/lint.sh`
(so: verify gate, CI, and `pre-commit` whenever a Swift or locale
file is staged). It hard-fails if `en.json` is stale, or if any
shipped `<locale>.json` doesn't decode as a flat
`{string: string}` map — a broken file would otherwise make
`LocaleCatalog` soft-fail to `[:]` and silently revert that
locale to English. An orphan key (in a locale file, absent from
code) only warns.

## The content guards (#95)

Everything above reads *keys*; `scripts/localization_guards.py`
reads the *copy*, and `--check` hard-fails on each. **That
script's own docstring is the authority on how many there are** —
the list below is a reader's map, not a second register, so add a
guard there and let this follow. (The docstring contracts the
exact-and-heuristic ones individually; the feature-name pair is
described here and in `docs/localization-naming.md`.) There is **no
baseline / exemption file** — a hit is a real defect. What the
guards carry instead is a grouped `GLOSSARY` of terms that stay
English; a new such term joins it, in the group that justifies
it, in the same change set.

These are **exact contracts** and hold for any corpus:

- **wrong writing system** — Cyrillic→`ru`, Kana→`ja`,
  Han→`ja`/`zh-Hans`/`zh-Hant`, Hangul→`ko`. Latin is
  deliberately absent: every locale uses it, so its presence
  proves nothing.
- **tagged stub** — `"Icon & name (ES)"`, full-width `（JA）`
  included.
- **specifier drift** — the `%1$@` multiset must match the
  English. The only guard on a runtime path, since these reach
  `String(format:)`.
- **cross-language overlap** — two different languages sharing a
  file's worth of identical values.
- **collapsed translation** — one filler reused for many
  unrelated keys.
- **withheld-argument position** — a frame interpolating an
  argument the app may render EMPTY puts that specifier anywhere
  but last.

That last one carries an obligation on the Swift side, because
the catalog cannot show it: **a frame whose argument the GUI may
render empty registers that key in `WITHHELD_ARGUMENTS` in the
same change set.** The frame owns the space before the clause and
the caller trims it away with the clause — which only works at the
end, and every other key is told the opposite (the numbering
exists so a translation may move a specifier, and
`placeholder_drift` deliberately ignores order). Unregistered, the
failure is a doubled space and a stranded comma in a language
nobody reviewing the change reads.
`LocalizationWithheldArgumentTests` holds both directions and the
scope.

**English residue** in a translated sentence is instead a
heuristic, and the only one carrying a *corpus* scope as well as
a locale one: non-Latin-script locales, and the app catalogs only
(not `--site`, whose prose keeps third-party names and inline
HTML). In a Latin-script locale a retained English word is
indistinguishable from a cognate
(`"Item ativo"`, `"Mein Setup"`), so widening it would flag dozens
of good translations. Don't re-add a rule claiming to be precise
everywhere, as an `-ing`-weld sub-rule once did — German
`fing` / `Frühling` falsifies it.

The **feature-name pair** is the remaining group, and
`docs/localization-naming.md` is their one copy — read it before
touching either. In short: `dropped_product_names` requires
every name in `PRODUCT_NAMES` — the register; do not list its
members here — **present** in every locale, script irrelevant
(deliberately *not* the residue rule's mirror);
`untranslated_mode_names` requires the English mode name
**absent** in the CJK locales, which render them natively, and
skips the ones that keep the English word
(`LocalizationModeNamePolicyTests` holds which are which). A new name joins
a family by one checkable question — *does its own label key ship
untranslated in all eleven catalogs?* — never by arguing whether
it is a coinage. Matched as a phrase, not as tokens: `GLOSSARY`
holds `app`, `bar` and `space` separately, so a word-level test
cannot tell "App Bar" from "App-Leiste".

`merge-keys` runs the per-value guards so contamination never
lands.

## A translated label still has to fit, and still has to match

Obligations a translator meets while editing a catalog, which is
why they are here rather than beside the views:

- **A destination label wants to be a short noun in every
  language** — it is a card title, a back-chip heading and a
  search row all at once, drawn single-line (`HomeCard`'s
  title row owns the `lineLimit`; the metrics file keeps only
  the icon tile). Since #678
  turn 9 dropped the sidebar there is no fixed column to
  measure against (the label-width suite retired with it, as
  this bullet promised): a card flexes, so an over-long label
  truncates visibly rather than breaking a budget. Shorten with
  the whole meaning intact — the trimmed label is the only name
  the user ever reads. Ordinary *row* labels take the OPPOSITE
  line: the control is fixed and the label flexes and wraps.
- **An ACTION label must fit its control, and shortens to the
  bare verb where the surrounding copy carries the object.** A
  button's title is neither of the two cases above — the control
  is not fixed with a flexing label, and there is no card to
  flex — so it truncates, and it truncates *harder* when a
  second button joins the row beside it. Author the English as
  the shortest true verb ("Apply", not "Apply the preset"),
  because a translator handed a phrase writes a phrase, and check
  a shortened one still reads as an action rather than an
  adjective — the same string is often a census label a search
  row displays.

  #859 is the argument. `presets.apply` shipped as a bare verb in
  English and as "apply the preset" in six catalogs, which was
  harmless for as long as Apply was the card's only button. The
  moment a `Layouts` button joined it, `fr` measured 327 pt of
  pair inside a 266 pt card interior and clipped to "Appliquer le
  préré…" on the owner's screen; `es` was 2 pt over. **Nothing
  guarded it and nothing can cheaply**: the pair's fit depends on
  two keys, a control size, a card width and a band, and every one
  of those is legitimately variable. What is guardable is the
  English, so that is where the obligation sits — and a round that
  adds a control beside an existing one re-measures the pair
  rather than assuming the old label still fits. The width half
  is #862.
- **A diff row's label follows the destination line, not the
  ordinary-row one** — shorten it to fit. It is drawn
  single-line (`SettingsDiffRowsView` owns the `lineLimit`)
  inside the detail panel, sharing that width with the
  old→new value pair, so a label sized for a section body
  truncates mid-meaning instead of wrapping. Nothing guards
  the fit, which is why it is stated here: the #788
  translation round shipped four labels at 45–52 characters
  against an English 11–28 before an audit caught them, each
  losing exactly the clause that carried the setting's point.
- **A frame interpolating a COUNT is authored so that nothing
  has to agree with it.** The app picks between at most two
  values — a `.one` key and a plain one, the shape
  `TRANSLATION_BRIEF.md` contracts — which serves English and
  little else: Russian needs three. So a locale that inflects
  around the numeral must pick a single grammatical number and
  is then wrong at every other count, the way a German
  "1 Tasten belegt" or a French "0 touches attribuées" would
  be. #796's audit caught exactly that in `ru`, where the round
  had forced genitive plural onto every numeral in two keys.
  Put the count last behind a label ("Keys taken: %1$d"), which
  is correct at every value in every locale, and author the
  ENGLISH that way too: a translator handed a sentence writes a
  sentence. Nothing registers a count frame the way
  `WITHHELD_ARGUMENTS` registers a withheld one, so this is
  stated rather than guarded — a forced plural is fluent,
  native, and passes every predicate; register it there if you
  build the guard. The same string wants no terminal period: it
  is a label, and after a digit a period reads as a number
  separator (de, es, it and pt-BR group thousands with it).
- **`chord.side.left` / `.right` name a GROUP of modifiers, not
  one key**: their run of glyphs agrees with no noun, so a locale
  takes a form that stands before any run — an adverb (ru
  "Слева"), a usual abbreviation (es "Izq.") — and never reuses the
  single-key word `shortcuts.hyper_key.*` agrees in; VoiceOver
  speaks the run as those key names, so the short form costs no
  meaning (gui-shortcuts.md ▸ A sided chord, `ChordGlyphsWidthTests`). The
  frame glues its word to the run, no space before `%1$@` (owner,
  2026-11-19, #3487, `ChordGlyphsWidthTests`). A sided key spoken
  alone ("Right ⌘, press twice") takes `shortcuts.hyper_key.*`,
  whose word agrees with its key, and never this frame
  (`ModifierTapWordsTests`).
- **A `▸` breadcrumb names on-screen labels, so every segment
  must equal what that segment's own key renders to in YOUR
  locale** — the destination label for the head, your own
  `layout.<mode>.name` for a tail naming a mode.
  `SidebarCrossReferenceTests` holds it, and four catalogs were
  already violating it when the guard landed.
- **English prose that names a pane, a button or a role
  INTERPOLATES that label's key; it never quotes the label as
  text** (#818, `InterpolatedLabelTests`). A quotation is a
  hand-kept mirror every locale then has to keep in step with,
  and nothing checks that it does: `it` drifted to «sezione
  Abbreviazioni» while the pane read "Scorciatoie", and
  `spaces.delete_confirm.message` quoted a "Main" role with no
  label key anywhere, so three locales invented a name each.
  Interpolated, `placeholder_drift` holds the anchor in every
  catalog forever. This is an obligation on the **English
  author**, so it is repeated in [gui-strings.md](gui-strings.md) ▸ Strings,
  which is the file that loads while you are writing the call
  site. A label may sit beside a count in one frame: the guard
  counts the label-bearing ARGUMENTS against `%N$@` alone, so
  `…then %1$@. Restored: %2$d` is legal and a label's `%N$@`
  going missing reds (#1117) — never widen it to accept `%N$d`,
  which lets a label reverted to text hide behind the counts'
  specifiers. Its stated residue: beside a non-label `%N$@` (a
  link slot, a name) one label's missing specifier is masked,
  and the floor register in `InterpolatedLabelTests+Converted`
  is what sees that revert.
- **One KiwiDesk concept gets one word per catalog**, and a
  common noun — *layout*, *gap*, *profile*, *shortcut* — is
  settled with `docs/localization-naming.md` ▸ Family C, whose
  ladder is the one copy of how the winner is chosen. **No
  content-guard predicate can hold it** — every rival word is
  also correct somewhere in the same file, and
  `localization_guards.py` has no exemption file by policy, so a
  banned-word register would fire on hundreds of good values;
  that page argues it with the count. What IS held is the
  sub-class where the collision is exact:
  `DestinationNameCollisionTests` compares two strings one
  catalog ships and reds when a destination's name is some other
  feature's string, which is ladder rule 1 and the shape that
  shipped `zh-Hans`'s Profile as "configuration file".
  `ShortcutsPanelNounTests` holds a second such sub-class the
  same way — a surface that names ITSELF on one channel and is
  named on another, paired within one catalog (#1316) — so a
  further pairing is buildable rather than ruled out; what the
  page forecloses is the vocabulary register, not a comparison
  the catalog already contains. `AppSymbolNounTests` is the
  third (#1690): an option whose label must stay out of every
  row naming the general concept, the rows derived from the
  English. A bare name interpolated into prose whose row label
  carries a number is a second key for one name, so the pair is
  held per catalog: the bare name is the label with its number
  taken out, and a locale that differs takes a reasoned exception,
  never a wider strip (#3439, `GoToDesktopLabelParityTests` ▸
  `everyCatalogAgrees`).

## Registering a new locale

Locale policy is keyed by locale in **three** tables; a new locale
must be registered in all of them: `_STUB_TAGS`, plus a *script
declaration* — `SCRIPTS` for a non-Latin language,
`LATIN_LOCALES` otherwise.

Forgetting the tags makes a guard go silently quiet; forgetting
the script declaration used to do the same and now goes **loudly
wrong**, which is why it is a declaration rather than a default:
the feature-name guard holds Latin-script locales to keeping
"App Bar" verbatim, so a locale read as Latin by accident is
*demanded* to carry an ASCII phrase inside its own script.
`--check` refuses a locale missing from either, and
`LocalizationRegistryTests` pins both plus their disjointness.

## Every script has a sibling test suite

`LocalizationDriftGuardTests`, `LocalizationOrphanTests`,
`RenameKeyTests`, `DropKeyTests`,
`LocalizationContentGuardTests`, `LocalizationResidueGuardTests`,
`LocalizationProductNameGuardTests`,
`LocalizationOverlapGuardTests`,
`LocalizationCollapseGuardTests`, `LocalizationRegistryTests`,
`LocalizationWithheldArgumentTests`,
`MergeKeysContentGuardTests`, `LocaleWorksheetLocationTests`,
`LocaleWorksheetRejectionTests`, `LocaleWorksheetCarryTests`,
`LocaleWorksheetDiscardTests`, `LocaleWorksheetRefusalTests`,
`LocaleWorksheetDecodeParityTests`
— future scripts follow suit, so a
regression in the tooling is covered by `swift test`, not only by
running the script.

A guard suite exercises its predicate against strings the test
writes itself, **never the shipped corpus** — asserting against
the real catalogs would make the guard's coverage depend on the
corpus staying dirty, passing only while a bug was live.

## Core names, the GUI narrates (#96)

A user-facing condition detected in Core returns **structure** —
a case, an enum, a value type — and the GUI renders the sentence
at its own boundary (`Conflict.Target.systemShortcut(…)` →
`ConflictText`, `ConfigIssue.Kind` → `ConfigIssueText`). Never a
pre-rendered user-facing string across that seam. The reason is
**ownership**, not actor isolation: copy authored in Core cannot
be re-rendered when the user switches language, and an English
literal there never reaches `extract-keys`, so it never becomes a
key and no locale can translate it. (Some of Core genuinely is
actor-free and so genuinely cannot call `L()` — `StandardProfiles`,
`KeybindingConflicts`. But `KiwiCore` is `@MainActor` and *could*;
that is why "cannot reach `L()`" is the wrong test.)

**The rule is about the seam, not about file paths.** Until #601
this said "Core holds no `L()` call site outside
`Localization/`", which was false — Core draws some of its own
UI (the Space Bar, the sticky mark) and that copy crosses no
seam, so `L()` is right there. Worse, the literal reading
pointed at the wrong defect: the
four `ConfigIssue` messages that actually violated the seam never
used `L()` at all. They were hardcoded English, so
`extract-keys` could not see them, they never entered a catalog,
and **no locale could translate them however complete it was** —
which a ban phrased around `L()` would never have caught.
`CoreLocalizationBoundaryTests` pins the file list. It covers
only the `L()`-shaped half; a sentence built *without* `L()` is
invisible to any string scan, so that half is prevented by
carrying structure and pinned per family by a renderer test —
`ConfigIssueTextTests`.

CLI/IPC error strings are the deliberate exception and stay
English: they are a machine contract, not UI copy. A Lua
interpreter message carried as an associated value is the same
class — `ConfigIssue.Kind.luaError` keeps it verbatim and
localizes only the frame around it.

A `KeyBinding` is named for display only through
`KeybindingCatalog.localizedName(of:config:)`. Never use its
stored `label`, which is an English identifier no locale shows on
the row, and never a hand-written "label, else Lua" beside the
door (#2111, `BindingNameDoorTests`, which scans both trees). Core
hands the GUI the binding to name, and never a name it chose: a
`Conflict` carries both sides as bindings (#2116,
`KeybindingConflictsTests` ▸ `conflictsCarriesTheUnnamedRow`).
