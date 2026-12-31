---
paths:
  - "Sources/KiwiDesk/**"
---

# GUI: strings and screen names

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## A sentence with controls in it is one frame

**A sentence with controls in it is one localized frame, not
connectives between fixed stack positions.** Author the frame
with positional specifiers, split on them, and emit the pieces
in the translation's order (`SentenceFrame`,
`SentenceFrameTests` ▸ `verbFinalOrderSurvives`) — a row
assembled from `"opens in"` and `"and"` keys placed by an
`HStack` cannot be reordered by any catalog, and this app ships
four verb-final locales. KiwiHub's row title (`JumpTitle`)
is the worked case; the argument is in
`docs/design-decisions.md` ▸ App rules.

**And the stack that lays such a frame out adds no spacing —
the frame's own literals carry it** (`SentenceFrameTests` ▸
`splitsInOrder` holds that the split hands them over with their
spaces intact). A per-segment gap reads as merely wide in
English, whose literals already carry their
spaces, and is wrong outright wherever the literal between two
slots opens with a particle that must hug the noun before it
(`は`, `에`): the gap tears it off, in exactly the languages the
frame exists for. So the spacing is the translator's too. A
source scan held this until #1022 retired the App Rules sentence
it was written over, and it never reached per-segment spacing
that is not a stack argument anyway (a `.padding`, a `Spacer`, a
`.frame`), so the whole obligation is review's: a frame laid out
with a gap between its segments is a defect a reviewer names.

## A screen is named through one door (#3502)

**Copy that names a connected screen takes
`ScreenLabel.displayName`, `SettingsModel.screenLabel(_:)` or
`ScreenLabel.named(_:at:)`, never a `Display`'s `name`**, so a twin
reads by its position ("Twin (left)") wherever it is named. A stored
value and an identity readout (Settings ▸ Screens' fingerprint row)
keep macOS's name. A surface that holds only a stored name or
fingerprint words it through `SettingsModel.screenWords(where:)`,
which names a screen only where exactly one connected screen
matches. `TwinScreenWordsTests` and `JumpRowScreenTests` hold the
surfaces this was written over; a new surface is review's. **Copy
that names a screen's area takes `SettingsModel.areaName(_:on:)`**,
a stored screen or area key takes `SettingsModel.perScreenName(key:)`,
and a surface with no model `perScreenName(screen:key:splits:area:)`
— its stored name, else its stored split's position — never "Area
n" of its own (#3612; `PerScreenAreaNameTests` holds the picker, a
new surface is review's). A split pane's own name line, inside a
card whose band names the screen, takes the bare
`SettingsModel.areaLabel(_:on:)` that `areaName` builds on, and the
pane's label and hover keep `areaName` (#3697,
`ScreenAreaNameTests`).

## Strings

- **A shortcut row's title is a verb phrase saying what pressing
  it does: "Show ‹panel name›" for a panel, using the panel's
  VoiceOver name; "Open" for a window** (#2245,
  `JumpSideNameTests`, `ShortcutsPanelNounTests`), save the window
  switcher's last-app opener, "Show recent apps", named for the app
  strip it lands on (#4097), and KiwiHub's Spaces side, "Show Spaces
  in KiwiHub", since a bare "Show Spaces" reads as the Spaces
  themselves (#4527), a further one being a ruling of its own. The
  pairing of a row with its panel's name is
  [config-vocabulary-kiwihub.md](config-vocabulary-kiwihub.md)'s ▸
  shortcuts panel. Renaming a row leaves the verb INSIDE its panel
  ("Jump") alone.
- **A surface narrating the boot count reads
  `BootCountText.line(for:)`**, the one author of that sentence
  (#1715). Every surface naming the count says it word for word,
  the quick menu's count row included (#2874), so a reader of
  two never meets two numbers; a surface writing its own "N of
  M" is the drift the owner's wording pick closed.
  `WhatsNewRelaunchTests` ▸ `grantReadsTheOneAuthor` holds the
  grant screen, the narration and the quick menu; a new surface
  is review's.

Nearly every `L()` call site in the repo is in this tree, so the
authoring rules apply here even though the catalogs live in Core:

- Every user-facing string goes through `L("key", "English")`
  (issue #9). English is the source of truth, inlined at the call
  site.
- **The AI page's setup prompt is not this carve-out** — it is
  never drawn, only copied for an AI app's model, and is ruled
  in [localization-call-sites.md](localization-call-sites.md).
- **One carve-out, and it is CLOSED: the four modifier
  abbreviations the tour draws.** `OnboardingModifierNames` draws
  `ctrl` / `opt` / `shift` / `cmd` under `⌃ ⌥ ⇧ ⌘` with no catalog
  keys at all. Treat that list as exhaustive — **a new verbatim
  user-facing string is a ruling, not a judgement an author makes
  at the call site**, and there is no test to apply: the obvious
  one is false. (An earlier draft of this bullet offered
  "is the token the same in every catalog, checkable against
  `key_recorder.help_press`" — and that key, which carries each
  locale's FULL modifier names, is translated in `es`, `it` and
  `pt-BR` ("Opción", "Controllo", "Comando"). The check returns
  *this is narration, it takes a key*, which is the opposite of
  what it was written to establish.)
  So the honest scope, stated rather than derived: the four are
  drawn verbatim because an abbreviation of a modifier reads
  alike across the languages KiwiDesk ships, and in the three
  catalogs that DO localize the full name the app therefore names
  one key two ways — the tour's `opt` against the editor's
  "Opción". That split is known and accepted, not overlooked.
  The argument is `docs/design-decisions.md` ▸ the tour teaches
  the tier; the translator-facing half is `docs/translating.md`.
- A value interpolated into a sentence (a name, a count) MUST use
  the `L(key, english, args...)` overload with **positional**
  `%1$@` / `%1$d` specifiers — never `+`-concatenated fragments.
  A translation cannot reorder pieces stitched together in Swift,
  and many languages need to.
- **That holds when the pieces are sibling VIEWS, not just
  string fragments.** `HStack { Text(prose); <the value> }` is
  the same defect with a layout container doing the stitching:
  the value can only ever land at one end, so every key must be
  authored dangling, and a translation still cannot move it.
  Nothing catches this — `extract-keys` sees one well-formed
  key, the specifier-drift and content guards see nothing wrong
  with it, and it reads as ordinary SwiftUI. It shipped for four
  cross-reference captions until `CrossReferenceRow` was made to
  render its link AT a positional specifier, by which point
  `ja`, `ko`, `zh-Hans`, `zh-Hant` and `ru` had each ended their
  translation on a colon or a bare preposition, having no way to
  write a sentence. So: a value that belongs INSIDE a sentence
  is interpolated into it, whatever kind of thing renders it.
  `CrossReferenceRowSlotTests` holds the cross-reference family;
  a second family of stitched sentence owes its own guard, since
  that one is scoped to `CrossReferenceRow(` call sites.
- **A link lands on what its sentence names (#4388).** Pass the
  `row:` wherever the sentence names a layout or a row; without
  one a `CrossReferenceRow` opens the page's top. A link to Layout
  Defaults always passes one, since that page opens on the
  most-used layout (`CrossReferenceLandingTests` ▸
  `layoutLinksNameARow`, which reads a literal destination only).
- Replacing a SwiftUI control with an AppKit one **re-earns what
  the control gave away free** — focus, keyboard activation,
  VoiceOver, and `isEnabled`, which `.disabled()` sets in the
  environment and which no `NSView` inside an
  `NSViewRepresentable` reads on its own. `LinkedCaption` and
  `LinkedCaptionHitTests` are the worked example, and the first
  cut of it shipped none of the four.
- **A word that would have to AGREE with its sentence** — an
  adjective, a participle, a noun in a case the frame sets — is
  never interpolated as a shared value: author one key per
  resulting sentence. A name or a number is fine. The argument is in
  [localization-call-sites.md](localization-call-sites.md),
  which does not load for most of this tree, and nothing scans for
  it.
- A frame interpolating a **count** is authored so nothing has to
  agree with it — put the number last behind a label ("Keys taken:
  %1$d"), in the English too. The argument, and what the app's
  two-form picking can and cannot express, is
  [localization-labels.md](localization-labels.md) ▸ a frame
  interpolating a COUNT; it is repeated here because that file never
  loads while you are authoring a call site in this tree.
- **A sentence that names another control INTERPOLATES that
  control's label key; it never spells the label out** (#818,
  `InterpolatedLabelTests`). Repeated here for the same reason
  as the bullet above — the obligation binds the English author,
  and every call site in this class is in this tree. Quoting is
  a hand-kept mirror across ten catalogs with nothing checking
  it, and it had already drifted in five of them: `es` named the
  boxed style "En casillas" against a picker reading "En caja",
  `it` a colour row "Elemento sotto il puntatore" against a row
  reading "Elemento al passaggio mouse". Interpolated, the
  anchor is held by `placeholder_drift` in every locale. Two
  authoring rules fall out. **Spend each specifier once** — the
  drift guard compares a multiset, so a repeated `%1$@` makes a
  stylistic second mention mandatory in every language and fails
  a translation that pronominalises it; carry the second mention
  with a common noun instead. And **do not name a place
  deictically** ("below", "above") unless the thing is on this
  page: `app_bar.icon_source.help` said its colour rows were
  below while they rendered on another page, then Power User
  only.
- **Never hand-edit `Resources/Locales/*.json`.** `en.json` is
  regenerated from real call sites; the other catalogs are
  translation-owned and edited only through `scripts/*-key(s)`.
- A cosmetic English edit (typo, punctuation) keeps translations;
  a **meaning** change runs `scripts/drop-key <key>` in the same
  change set.

The tooling, the content guards and the "Core names, the GUI
narrates" seam (#96) are in the files
[localization.md](localization.md) indexes. Before you store a
localized value, share a key under `common.`, or pass a frame an
argument that may be empty, read the row for it there; before you
render a census label away from its row, read that file itself.

Naming a `KeyBinding` for display has one door; the obligation
and its guard are in
[localization-core-names.md](localization-core-names.md) (#2111).
