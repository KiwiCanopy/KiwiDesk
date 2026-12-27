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

Canonical for this subsystem (AGENTS.md §5 indexes it). This
file holds the rules that bind every catalog and script edit, and
the index of its siblings below.
`Resources/Locales/*.json` is **generated / translation-owned**.

## Which file owns this

Read the sibling before you do what its row names. A sibling loads
only for a file its `paths:` match, and a view under
`Sources/KiwiDesk` that authors a string matches almost none of
them: it loads [gui-strings.md](gui-strings.md), which repeats only
some of these rules. A Core file that draws its own copy loads none.
When a file starts doing what a sibling
governs, add it to that sibling's `paths:` in the same change; a
view that only authors strings joins none.

| File | Read it before you touch |
|---|---|
| [call-sites](localization-call-sites.md) | any `L()` call: positional specifiers, a value that must agree with its sentence, a `common.` key, one key authored at two sites, a localized `static let`, the ruled exceptions; or where the language pick is stored |
| [core-names](localization-core-names.md) | a condition Core detects and the GUI words, a CLI error string, a `KeyBinding` named for display |
| [worksheets](localization-worksheets.md) | what `extract-keys <locale>` carries, drops or refuses, and how `merge-keys` agrees with it |
| [catalog-files](localization-catalog-files.md) | a file in a catalog directory, or a reader of one |
| [guards](localization-guards.md) | a content guard, a term that stays English, a frame whose argument may render empty (`WITHHELD_ARGUMENTS`), a new locale |
| [labels](localization-labels.md) | a translation, or English copy a translator must follow: a destination, action or diff-row label, a count, a breadcrumb, a named control, one word per concept |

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
copies drift. `CensusLabelReaderTests` pins the caller set; the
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
| One locale's translation is bad | `scripts/drop-key --locale <locale> <key>` (a live worksheet can carry the retired text back — see the carry predicate in [localization-worksheets.md](localization-worksheets.md)) |
| Remove orphans | `scripts/extract-keys --prune` |

`drop-key` in the same change set makes every locale fall back to
the new English and puts the key back on the to-translate list.
Cosmetic English edits (typo, punctuation) **keep** translations.
The per-locale form exists because the content guards report per
locale — dropping every copy would discard good work. See
`docs/translating.md`.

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
