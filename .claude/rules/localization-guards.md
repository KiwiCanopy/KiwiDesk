---
paths:
  - "scripts/localization_guards.py"
  - "scripts/extract-keys"
  - "scripts/merge-keys"
  - "docs/translating.md"
  - "docs/localization-naming.md"
---

# What the guards read in a catalog, and a new locale

Part of [localization.md](localization.md), which holds the
family's shared rules and its index.

## The content guards (#95)

The scripts' other checks read *keys*;
`scripts/localization_guards.py` reads the *copy*, and `--check`
hard-fails on each. **That script's own docstring is the authority
on how many there are** — the list below is a reader's map, not a
second register, so add a guard there and let this follow. (The
docstring contracts the exact-and-heuristic ones individually; the
feature-name pair is described here and in
`docs/localization-naming.md`.) There is **no baseline / exemption
file** — a hit is a real defect. What the guards carry instead is a
grouped `GLOSSARY` of terms that stay English; a new such term joins
it, in the group that justifies it, in the same change set.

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
