---
paths:
  - "Sources/KiwiDeskCore/Config/**"
  - "Sources/KiwiDeskCore/Profiles/**"
  - "Sources/KiwiDeskCore/Commands/**"
  # The `CodingKeys` and labels the glossary below governs are
  # authored here, not in the three dirs above — scoping this
  # file to Commands alone is why the same nouns drifted twice.
  - "Sources/KiwiDeskCore/Layouts/**"
  - "Sources/KiwiDeskCore/Tiling/**"
  - "Sources/KiwiDeskCore/Borders/**"
  - "Sources/KiwiDeskCore/Bar/**"
  # These author `CodingKeys` and user-facing knobs too — palettes,
  # shared value types, the animation rates.
  - "Sources/KiwiDeskCore/Appearance/**"
  - "Sources/KiwiDeskCore/Models/**"
  - "Sources/KiwiDeskCore/Animation/**"
  # The event payloads' keys are authored here (#2963).
  - "Sources/KiwiDeskCore/App/KiwiCore+Emitters.swift"
  - "Sources/KiwiDesk/Settings/**"
  # The space/Desktop rule below governs COPY, which is authored
  # in none of the dirs above — #768 swept eleven catalogs, four
  # Onboarding files, the site and ten docs pages, and an author
  # editing any of them would otherwise be handed
  # gui.md/localization.md/docs.md, none of which name the two
  # senses. Same reasoning as the Layouts entry above: the rule
  # has to load where the words are written.
  - "Sources/KiwiDesk/Onboarding/**"
  - "Sources/KiwiDeskCore/Resources/Locales/**"
  - "site/src/i18n/**"
  - "docs/**"
  # README.md is deliberately absent: it is in
  # .github/ci-ignore.txt, and CiPathFilterTests reds on a rule
  # file pinning a path CI skips — a pin nothing builds is a
  # promise nothing keeps.
---

# Config / profile vocabulary

Canonical for this vocabulary (AGENTS.md §5 indexes it). One
vocabulary spans Lua and profile JSON. This file holds how a key is
derived, the nouns that bind every directory, and the index of its
siblings below.

## Which file holds this noun

Look the noun up here before you name anything or write copy, and
read the sibling that holds it. A sibling loads only for a file its
`paths:` match: a new file, or an existing one that starts to spell
one of these nouns in copy or in a key, may match none, or only
some of those that bind it. Add it to each sibling's `paths:` that
misses it, in the same change. A catalog edit owes every sibling
whose noun it renders, whether or not it loaded. The nouns no row
lists are in the glossary below.

A noun has one picture as it has one word: draw a Desktop, a Space,
a screen or layouts in general through `ConceptSymbol`, never a typed
symbol name (`ConceptSymbolTests`).

| File | Nouns it holds |
|---|---|
| [bars](config-vocabulary-bars.md) | peek, badge, Space marker, half-moon, Space dots, progress fill, handle, indicator, KiwiShelf, item, glyph vs symbol, title vs name, expand vs reveal, padding |
| [windows](config-vocabulary-windows.md) | mark, overflow mark, cell plate, pocket, pill, chip, sizing, zone |
| [spaces](config-vocabulary-spaces.md) | held Space, temporary Space, pin, area, lineup, setup, the Standard Spaces, Screen N, the Starter |
| [looks](config-vocabulary-looks.md) | look, shared look, animation vs motion, lens, look picker |
| [kiwihub](config-vocabulary-kiwihub.md) | shortcut group, layer, KiwiHub, shortcuts panel, window switcher, view picker, Spaces (KiwiHub's side), Clipboard, View |

## Deriving a key

- A profile JSON key is the Lua command name with the `set_` verb
  stripped, snake_case, grouped by namespace:
  `set_gap_override` → `gap.override`, `bsp.set_ratio_h` →
  `layout.bsp.ratio_h`, `stack.set_master_ratio` →
  `layout.stack.master_ratio`. Multi-part element names nest
  further when the element is a configurable unit:
  `drag.set_ghost_enabled` → `drag.ghost.enabled`.
  **A `set_X` verb whose optional scope argument (a screen, a
  Space) writes a sparse map stores that map at `X_override`
  beside `X`, keyed by the scope's identifier** — a Space by its
  id, a screen by its Screen N at its screen count (`C/N`, or
  `C/N#id` for an area, #3647, #3644), never its fingerprint:
  `space_bar.set_edge(edge, screen)` → `space_bar.edge_override`
  beside `space_bar.edge` (#1948), the storage shape
  `gap.override` has beside `gap.global`. For the two bars the
  namespace parity derives the writing verb from that suffix
  (`setterField(of:)`), so a scoped map named another way fails
  as a missing verb (`AppBarCommandParityTests` ▸
  `appBarNamespaceParity`, `SpaceBarCommandTests` ▸
  `namespaceRegistered`); elsewhere the name is review's.
- Groups are **singular** (`gap`, `layout`, `drag`); never invent
  synonyms or plurals.
- When adding a setting, pick the Lua name first and derive the
  JSON key via `CodingKeys`. `SettingsCodingTests` pins this shape.
- **A query reply or event key names one concept, and a concept
  takes one key (#2963).** Put a new reply field in the reply whose
  job owns it, name a derived verdict apart from the stored fact it
  reads (`effective_float` beside `floating`), and name a rule list
  after the Lua global it mirrors. A rename takes no alias, no
  dual-emit and no `ConfigMigration` — a reply is no stored value —
  and a retired key joins `ReplyKeyVocabularyTests`' `retired`,
  which also holds one value kind per key across Core. The "wire
  is exempt" clauses below freeze the screen and Space nouns in
  existing wire names; they do not exempt a new reply key from
  this rule. The argument is `docs/design-decisions.md` ▸ *Each
  query reply owns its fields, and a concept has one key*.

## Noun glossary (R6/#406)

The rules above settle key *derivation*, never which noun to
pick — which is why the same terms drifted twice (#228 split
`tab_background`; R6 renamed it). Reuse these; don't coin a
synonym:

- **space** vs **Desktop** — a *space* is one of KiwiDesk's own
  window lists (`SpaceID`, `focus_space`, `space_modes`, the
  Space Bar). Name a macOS Mission Control desktop **Desktop**
  and never a "space" — in a label, a doc sentence or a doc
  comment — and where a sentence names both, write both words:
  one readable either way is the whole defect the rename
  removed. Retired as names for KiwiDesk's: *workspace*,
  *virtual space*. The word also stops naming a generic screen
  area ("empty space", "the available space") — say the width,
  the height or the area that is meant. The **wire is exempt
  and frozen**, so this rule governs copy only; the design
  decision cited at the end of this bullet names which wire
  names those are, and naming them here too would be one list
  rotting in two files. **Quote Apple verbatim** where copy
  names one of
  Apple's own controls — the "Displays have separate Spaces"
  checkbox, the Mission Control shortcut rows
  (`system_shortcut.mission_control_space_*`) — because the
  string's job there is to send the user to a row they can find
  on screen, and a locale must reach for Apple's own translation
  rather than coin a name for someone else's control.
  **In the ENGLISH of a user-facing STRING, capitalise
  KiwiDesk's own noun** (Space, Spaces): the capital is what
  makes the Desktop/Space contrast visible in a sentence naming
  both, and `Sources/KiwiDeskCore/Resources/Locales/en.json` and
  `site/src/i18n/en.json` are the two corpora it binds. It does
  **not** reach an identifier — a census row id, a search
  keyword, a dictionary key — where a capitalisation sweep has
  already once re-keyed `(action) spaces.delete`. Nor does it
  reach `docs/` running prose, which is written about the app
  rather than displayed by it. And it is **not** a claim that the
  word survives translation: `scripts/localization_guards.py`'s
  `PRODUCT_NAMES` is the one register of what must appear
  verbatim in every catalog, "Space" is deliberately absent from
  it. **A translator matches whatever noun their own catalog has
  settled on and never introduces a second** — that is the
  obligation. What the catalogs actually DO is an observation, and
  it was stated wrongly here: as measured 2026-08-17, nine of the
  ten translate it (`スペース`, `공간`, `пространство`, `Espacios`,
  `Espaces`, `Spazi`, `Espaços`, `空间`, `空間`) and **`de`
  keeps the Latin "Spaces"** — its `destination.spaces` IS
  "Spaces" and ~135 of its values use it, so that is `de`'s
  settled answer rather than a lapse. This row previously read
  "every locale rightly translates the noun", which was false for
  one catalog in ten and was then handed to a translation round as
  a constraint, where the drafter refused it against the file
  (#859). Whether `de` should join the nine is a catalog-wide
  sweep and its own ruling. The
  ruling, and the table of names already eliminated so none is
  re-proposed, is `docs/design-decisions.md` ▸ Vocabulary: macOS
  has Desktops, KiwiDesk has Spaces, which also owns the list of
  wire names this rule exempts.
  The same obligation binds the OTHER noun, and `de` is where it
  broke: the app catalog said *Schreibtisch* while the site's
  `compare_*` keys said *Desktop*, so one reader met two words
  for one thing (#1337, swept to Schreibtisch on the owner's
  ruling 2026-09-08). Which word won is the catalog's own to
  record — `docs/localization-naming.md` ▸ Family C forecloses a
  per-locale word list here, and rule 2 makes the file itself the
  register. What the incident adds to the LADDER is one clause,
  and it lives there: a locale shipping in both corpora is two
  files, and rule 2 reads both.
- **screen** vs **display** vs **monitor** — a physical screen is
  a **screen**, in a label, a caption or a doc comment. *Display*
  is reserved for **quoting Apple**: System Settings ▸ Displays,
  the "Displays have separate Spaces" checkbox, anywhere copy
  sends the user to a control Apple named — the same reservation
  the space/Desktop bullet above makes, one noun over, and for
  the same reason. A sentence naming both writes both words.
  Retired as names for a screen: *monitor*, *display*. The
  **wire is exempt**, as it is above: a Lua verb, an event name
  or a profile key spelling either word keeps it, and this
  bullet governs copy alone; naming those here would be one list
  rotting in two files, the same reason the bullet above names
  none. A **proper name** is not the common noun and is not
  bound here — a preset keeps its own name.

  Two obligations, and no claim about what the corpus currently
  says: **author every new string to this**, and give a retired
  noun a user still types to search rather than back to a label
  — a destination title's to
  `SettingsSearchSynonyms.destinationTerms(for:)`, a row
  label's to `SettingsSearchSynonyms.terms(for:)`
  (`SettingsSearchTests` ▸ `retiredScreenNounsFindTheirPage`).
  #865 is the sweep; the keys it deliberately left alone are
  listed in `docs/design-decisions.md` ▸ Vocabulary: a screen is
  a screen, as Family C requires. A locale
  applies the ladder to its OWN file: this settles the English,
  never which of a catalog's two candidates wins there
  (`docs/localization-naming.md` ▸ Family C, whose rule 2 is
  the one copy of how that is decided). The argument, and the
  counts it was decided on, are `docs/design-decisions.md` ▸
  Vocabulary: a screen is a screen.
- **duration** vs **speed** vs **rate** vs **delay** — name the
  quantity you STORE. A time a thing takes is a **duration**
  (`animations.set_duration`,
  `animations.set_scroll_duration`); raising it makes the thing
  slower, which is why "speed" ran backwards and was retired
  from that knob (#1020). A genuine per-second quantity is a
  **rate** (`animations.set_size_rate`, in Hz) and keeps that
  name — the rule is not that "speed" is banned. Time spent
  waiting BEFORE something starts is a **delay**
  (`core.set_wake_restore_delay`), a third quantity again.
  *Speed* survives only as a search synonym, because it is the
  word a user reaches for (`SettingsSearchSynonyms`).
- **timeout** — a time after which KiwiDesk ENDS a state on its
  own, `0` meaning never (`kiwishelf.set_reveal_timeout`, how long
  a shelf the show/hide action revealed stays shown). Name such a
  knob a *timeout*, never a *duration*, which is the time a motion
  takes, nor a *delay*, which waits before something starts.
  Rejected for it: *hold*, spoken for by a **held Space**, and
  *pin*, spoken for by a **Screen pin**.
- **width** vs **thickness** — a *stroke* has a width
  (`border.set_width`); a *bar* has a thickness
  (`kiwishelf.set_thickness`).
- **gap** vs **margin** — a *gap* is room between the things a
  surface lays out: windows (`set_gap_global`'s outer and inner
  gaps) or the shelf's items and bars (`kiwishelf.set_item_gap`);
  a *margin* is the shelf's own clearance from what it sits
  beside (`kiwishelf.set_outer_margin` to the screen edge,
  `kiwishelf.set_inner_margin` on its window side, #1516). Both
  reuse the `inner` / `outer` adjectives rather than coining a
  third pair.
- **limit** / **cap** / **count** — a `limit` is a user-set
  maximum (`track.set_limit`); `cap` is the same idea where it
  already reads better (`app_bar.set_title_cap`, and
  `trackCap` / `normalCap` in code); a `count` is how many exist
  right now. `stack.set_master_count` is a retained exception —
  the user names how many windows are masters, and it shipped
  that way. Grid's `columns`/`rows` (`grid.set_dimensions`) are
  a second: a limit since #2541 whose wire names stay (the ruling
  is `docs/design-decisions.md` ▸ A full Grid scrolls its overflow
  through its last track); label them as limits — *Column limit*
  / *Row limit* — never as a bare count. A **span** is a
  count shown around a focus, where an end of the row shows one
  more (`space_bar.set_glyph_span`, #1528) — a cap it is not,
  since nothing stops at it.
- **style** — names WHERE or HOW something is drawn, not what
  the drawn thing is called (`background_style`).
- **cascade level** — one step of the global ← profile
  resolution. Say this, not "layer", now that *layer* names the
  keybinding set (`docs/lua-reference.md`'s Config Cascade
  section is where the two collide), and not "tier" either:
  *tier* is already spoken for twice over by `SettingTier` /
  row tiers (`docs/ui-patterns.md`) and the bars' dim tiers.

See `docs/design-decisions.md` for each ruling's rationale, and
`docs/ui-patterns.md` ("Labels & wire names") for when a rename
moves the label vs the wire.
