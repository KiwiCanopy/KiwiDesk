---
paths:
  - "Sources/KiwiDeskCore/Resources/Locales/**"
  - "docs/translating.md"
  - "docs/localization-naming.md"
---

# A label's length, grammar and wording

Part of [localization.md](localization.md), which holds the
family's shared rules and its index.

## A translated label still has to fit, and still has to match

Obligations a translator meets while editing a catalog, which is
why they are here rather than beside the views:

- **A destination label wants to be a short noun in every
  language** — it is a sidebar row, a page title and a search
  row all at once, drawn single-line in the sidebar's fixed
  width (`SettingsSidebarRow` owns the `lineLimit`, #4152), so
  an over-long label truncates there. Check a new or lengthened
  label against that width in every catalog, and shorten with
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
  ordinary-row one** — shorten it to fit. `SettingsDiffRowsView`
  draws it inside the detail panel, sharing that width with the
  old→new value pair, capped by its `lineLimit`, so a label sized
  for a section body breaks over several short lines and can then
  truncate. Nothing guards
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
