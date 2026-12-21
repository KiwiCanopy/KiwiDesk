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
vocabulary spans Lua and profile JSON:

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

- **mark** — the on-window state glyph (sticky, floating). Retired as a
  name for it: *indicator*, *chip*.
- **overflow mark** — the "+n" on the edge window at each end of a
  Stack or Track run that hides windows (#2235). It is a *mark* —
  drawn on a window — that counts rather than marks state, so copy
  and code name it in full and never a bare *mark*, which stays the
  state glyph's. Retired as its name: *bubble*, the issue's working
  name; never a *badge*, which sits on a bar item, nor an
  *indicator*. A layout preview's "+n" chip is the overflow mark
  alone, built only by `SchematicOverflowMarks` — a preview that
  cannot fit what the desk draws drops or shrinks it, never counts
  it with a "+n" (#2891, `StackMasterZoneTests`).
- **peek** — the label or list a bar item shows beside itself — a
  label on hover, a list on a click, grown out of its item — and
  the overflow mark's list, the same peek grown out of its mark
  (#1946, #2563, #2571; `animations.on_peek`). It names that
  surface alone: prose saying a parked window "peeks" past an edge
  uses the verb, never a
  setting or label. Never a *tooltip*, which the peek replaced, nor
  a *popover* or *preview*.
- **cell plate** — the panel that stands in a split layout's cell
  for a window whose app's minimum the cell cannot hold, wearing
  the app's icon and the window's title while the window parks
  (#3808, `CellPlateOverlay` in code). Name it a *cell plate* at
  first mention in copy and `docs/` prose, and a bare *plate*
  only where no other plate can be read: the shelf's plate, the
  pocket plate, the Desktop plate and KiwiVision's plate are all
  spoken for. The plated window **opens** while it has focus and
  closes back when focus leaves; never say it *peeks*, the bar
  surface's noun (**peek**, above), nor that it *expands*, the
  shelf's (**expand**, below). Rejected for it: *placeholder*,
  *stand-in*, *ghost* (the drag ghost) and *tile*, which names
  a tiled window.
- **shortcut group** — the band a KiwiHub row is listed in: a
  built-in group named by its Lua token, or one a binding's
  `group` makes (#2544, `ShortcutGroup`). Say *shortcut group* in
  copy; a bare *group* stays the App Bar's same-app group, and a
  command's namespace is a *namespace*; `docs/` prose names one
  *shortcut group* at first mention. The `</>` its row falls back
  to is shown, never named: copy writes `</>`, and *Lua mark* is
  the code's name alone (`LuaMark.symbol`), since *mark* is the
  window glyph's word.
- **badge** — a small disc on a bar item's corner: the group
  count badge, and the Space Bar's sticky / floating / pocket
  state badges (`group_badge_*`, `space_bar.sticky_badge`). One
  family; each on an app glyph takes its own corner (#2831). In
  Settings, the override count on a Space row's Customize button
  is a badge too (#2674): it counts, so it takes the word.
- **Space marker** — a glyph drawn after a Space's identifier, in
  its ink and with no plate: a held Space's (#1507) or a temporary
  one's (#1790), one slot shared since a Space is never both.
  Never a *badge*, which counts or marks window state.
- **half-moon** — the small disc an App Bar item draws before its
  icon while its window is partly visible (#2234,
  `AppBarHalfMoon`): its filled half is the side still in view,
  and a covered window draws it empty. It says where a window sits
  in the layout, never a window's state, so it is neither a
  *badge* nor a *mark*, and copy naming it says *half-moon*. Not a
  *dot*, which #2142's Desktop plate spends and #761's retired
  Space dots spent,
  nor a *pill* or an *indicator* (below).
- **Space dots** — one dot per Space, the current one wide, that an
  Auto Space Bar's handle carried (#761) until the progress fill
  replaced them (#3360). Retired: give no new dot the name, and
  never a *pill*, an *indicator* or a *badge*, each spoken for
  here, nor a *half-moon*.
- **progress fill** — the ink that runs along an Auto bar's handle
  as the pointer comes near, the bar opening as it completes
  (#3360; `ShelfHandleSpec.Fill`, `ShelfRevealer.fills` in code).
  Copy and docs write *progress fill* at first mention, never a
  bare *Fill*, which is the shelf's Fill colour (`fill_color`), nor
  a *countdown*, *timer* or *pulse*.
- **handle** — what an `auto` bar leaves at its edge: a thin line
  along the bar's run that the pointer reaches for to bring the bar
  in (owner, #2567, #3349). Name it a *handle* — the bar's handle
  where another handle could be read — never a *strip*, which is the
  shelf's reserved strip (`ShelfStrip`, `KiwiShelf.thickness`), nor
  a *mark*, the on-window glyph's word, nor an *indicator*, the
  active item's. Rejected for it: *stub*, *trace*, *sliver*, *cue*.
- **held Space** — a Space with windows kept live for the
  arrangement it left, when a switch does not name it (#1507,
  #1790). *Held* is the word in copy and
  code (`space_bar.item.ax.held`, `heldSpaces`); its glyph is the
  **Space marker**, never a *mark* — a mark is on a window. Retired as
  a name for it: *transient*, the issue's working name.
- **temporary Space** — a Space made on the fly and not yet in
  the profile (#1790). *Temporary* is the word in copy and code
  (`space_bar.item.ax.temporary`, `temporarySpaces`); its
  opposite is a Space **in the profile**, never *permanent*,
  *saved* or *pinned*, which would collide with a Screen pin.
  A *temporary layout* (#1179) is a different thing — a mode not
  kept in the profile — so a sentence naming either says which.
- **pocket** — the ordered list that keeps windows one key away
  (#2446, #2678; Lua and CLI `pocket`, `StateCoordinator.pocket`).
  A window on it is a **pocket window**, the verb is *pocket*, and its
  two states are *pocketed* and *out*. Copy writes **Pocket** as
  a Family A name, verbatim in every catalog
  (`docs/localization-naming.md`). Never a *scratchpad*, the
  other window managers' word; a *stash*, the park that hides a
  window at a corner (`TilingEngine` stash), which the pocket
  uses but is not; or a *drawer*, Settings' Lua bindings drawer.
  Choosing the window is **Toggle Pocket** in copy (owner,
  #2675) and `toggle_pocket_window` in Lua and CLI, neither
  spending *mark*, which stays the on-window glyph's — the
  pocket *mark*; docs prose may say a window is *marked*. The
  bar menus' unmark is **Remove from Pocket** (#2612): it takes
  the window off the pocket's list, never the *out* state.
  The window an app's own key keeps (`pocket_app` in Lua and CLI,
  #2612) is **the app's pocket window** in copy and prose; never
  an *app pocket*, since there is one pocket, nor a *pinned*
  window, the Screen pin's word.
- **pin** — two relations, and only ONE of them still spends the
  word (#1022). A **Screen pin** binds a Space to a screen and
  takes the word in its labels (`diff.label.space_pin`,
  `spaces.pin_badge.help`, `monitors.orphan_pins.title`). The
  app→Space relation is real but is named by its EFFECT instead —
  **Open in a Space** (`app_rules.space_list.title`), spoken as
  **Opens in** on its menu (`app_rules.space`) — and App
  Rules spends no pin word anywhere, which is how #1022
  resolved having two relations named alike in one window. The
  argument is `docs/design-decisions.md` ▸ App rules.

  **A LABEL naming either relation carries its object**, because
  a label is read with nothing around it: "Screen pin", never a
  bare "Pin". A SENTENCE may lean on its subject instead, which
  is why `home.card.app_rules.subtitle`'s "%1$d apps pinned or
  floating" (the app→Space sense) and
  `home.card.monitors.subtitle`'s "%2$d Spaces pinned" (the
  Screen sense) are both correct as they stand — the thing being
  pinned is already named in each.

  Two obligations, and no claim about what the corpus currently
  says: **author every new label to this**, and **do not sweep
  the existing ones as a rider on some other branch** — the
  sweep reaches the census, the site corpus and ten catalogs,
  and #1022 measured the residue at one genuine site
  (`spaces.pin_offline_badge`, "Pin offline", whose `de` is
  already the qualified "Monitor-Pin offline") plus the two
  `monitor_chip.hint.*` drag hints, which lean on a chip whose
  third sibling names the screen. Retired as
  names for either: *attach*, *assign*, *lock*. What a locale
  spells them is its own to settle under
  `docs/localization-naming.md` ▸ Family C — **one word per
  catalog for BOTH senses unless that catalog's own two words
  track the two objects**, which no catalog's do today (`de`'s
  «pinnen»/«anheften» split runs across both, which is why its
  count decides and not the sense). Never *Fixierung* in `de`:
  that is the rendering it was reharmonized off for **Sticky**,
  so Family C rule 1 retires it whatever its count.
- **pill** — two ruled senses, deliberately (2026-08-10): a
  transient worded on-window cue — the sticky mark's EXPANDED
  state (#435) and, since #933, the size-limit refusal
  flash (`SizeLimitOverlay`) — and the Settings window's
  floating **save pill** (#678 turn 9, always with "save"
  attached in copy and code). The contexts cannot collide —
  one is an on-window overlay, the other Settings chrome —
  which is what a third sense would have to prove before
  joining; the ruling is in `docs/design-decisions.md`
  ▸ the floating pill.
- **indicator** — the bar's **active-item** marker
  (`active_indicator`): which item is current, never a window's
  state. Live and correct — T1 retired "indicator" only as a
  name for the sticky mark.
- **chip** — a Settings-app token widget (`Settings/Chips.swift`:
  `SpaceChip`, `BadgeChip`, `SpaceAssignmentChip`). Live and
  correct; retired only as a name for the sticky mark.
- **KiwiShelf** / **shelf** — **KiwiShelf** is the product name
  of what both bars share — when they show, where they sit, and
  how they look — not of a
  strip: the bars may sit on one edge or each on its own (Lua
  `kiwishelf.*`, JSON `settings.kiwishelf`, #1517, #1731). Write **KiwiShelf** in UI
  copy and never the common noun *shelf*, which the owner struck
  from labels and captions; `docs/` prose and doc comments may
  say *the shelf* once KiwiShelf is named. As a product name it
  appears verbatim in every catalog —
  `scripts/localization_guards.py`'s `PRODUCT_NAMES` is the
  register. **Title the Settings destination by what it holds,
  "Bars & Pocket", never "KiwiShelf"** (owner ruling 2026-11-24,
  #3608): the door names its contents as "Gaps & Borders" does,
  and KiwiShelf stays the name of the shelf inside it — its card,
  its drawers, `kiwishelf.*`. It is not the palette picker's source-only
  `PaletteShelf` type: do not name a bar concept after that type,
  or a palette concept after KiwiShelf.
- **look** — a named set of presentation STYLING — the bars,
  Liquid Glass, the focus border's shape, the global gaps and, in
  a saved look, the animations — and the colours it wears (#1684,
  #1752, `LookKeys` and `ColorPaletteKeys`); a
  palette is a colour recipe painted into it.
  Never a *theme* or *skin*, and never a *preset*, which names
  a layout arrangement — in English copy and, by owner ruling
  2026-09-28, in no catalog either, whose word is otherwise
  settled under `docs/localization-naming.md` ▸ Family C.
  Code already says "look" for a bar's resolved drawing inputs
  (`SpaceBarLook`, `AppBarLook`, `LayoutAppBar.look(on:)`);
  that is a contributor-only sense and never reaches copy.
- **shared look** — the one look in `gui.json` that every profile
  without its own wears (#1752); the other is its **own look**.
  Never the *global* look: *global* already names the value a
  per-Space override falls back to ("Inheriting the global
  value", `space_override.off.help`).
- **item** — one entry in a bar (a window, a same-app group, a
  space). Its geometry is `item_gap`, and its length follows its
  content: give it no size knob of its own, since the App Bar's
  `title_cap` is the one width control (#1517,
  `docs/design-decisions.md` ▸ One shelf holds both bars). Never
  "tab": that word belongs to macOS **native tabs** (§5) and to
  the user guide's gesture prose alone — see
  [state-and-layout-tabs.md](state-and-layout-tabs.md).
- **glyph** vs **symbol** — a *glyph* is ANY app mark a bar
  draws, image or App Font ("Glyphs per Space", "Glyph gap",
  "Glyph size",
  "Text and glyphs on both bars", and the picker itself, "App
  glyph style"); a *symbol* is the App Font's monochrome mark,
  the `app_font` option of that picker, whose sibling is "App
  icons" (#1690, owner rulings 2026-09-26/27). Never label the
  option, or anything naming marks of either kind, with the
  other's word: a count of glyphs must not read as a count of
  symbols, and a sentence about every mark must not read as one
  about app icons. The one other sanctioned "Symbols" is the
  icon picker's SF Symbols tab (`icon_picker.symbols`) — the
  same kind of monochrome mark — and a layout's symbol, the
  `LayoutMode.symbol` the Layout menu and the Space Bar's
  `item_label` draw (#1535), is that same SF Symbol kind; a
  further use of the word owes this row an entry. A shortcut's
  `symbol` (#2544) is that same SF Symbol kind. In a catalog,
  the two words are the
  translator's own under `docs/localization-naming.md` ▸
  Family C, and must differ from each other and from the
  catalog's word for an app icon. `AppSymbolNounTests` holds
  one half: the option's label must not appear inside any row
  whose English says "glyph" and not "symbol". Its residue is
  review's — containment runs one direction (a glyph word
  inside the option's phrase passes), an English plural slips
  past a singular row ("Symbols" against a "Symbol gap"), an
  inflected reuse passes (`ru`), a row naming both kinds is not
  compared, and the option matching the app-icon word is not
  compared at all.
- **title** vs **name** — a *title* is the text a window itself
  reports (`app_bar.set_title_cap`,
  `space_bar.set_front_app_title_cap`, the app rules' "Title
  contains…"); a *name* is the label of
  the app that owns the window, which a bar draws only where a
  title cannot speak. Name a new drawn-text knob after the
  *title*, and coin no third word for either; the ruling is
  `docs/design-decisions.md` ▸ The bars name the WINDOW, not
  its app.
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
- **area** — one of the side-by-side or top-to-bottom parts a
  screen is **split** into, each with its own Spaces (#3517); an
  area may be split again the other way (#3541); *split* is the
  verb. In copy an area is named by position — the words Left /
  Middle / Right and Top / Bottom, a nested area by one key per
  two-word name, "Area 1" onwards where `ScreenSplit.positions`
  numbers them — or by the name a user gave it, and a Space's place
  reads "Screen 1 – Left" (the screen as its **Screen N**, below). Never *segment* (the Space Bar's
  front-app segment and segmented pickers spend it), *part*,
  *region*, *zone*, *display* or *monitor*, and never a bare
  *screen*, which keeps meaning the physical one. Author no other
  sense of *area* in copy; the code type `SettingsArea` is not
  copy, and the Swift type for a split part is `ScreenArea` so the
  two never meet. The wire spells it in the frozen display family
  (`display_areas`, `set_display_areas`).
- **lineup** — a named choice of one Space for each **area** it
  names (an unsplit screen counting as one) under one screen
  count, shown together, while each area still switches on its
  own afterwards (#3821 ruling 1). Its entry for one area is a
  **cell**, keyed by screen and area — `2#1` stored under the
  lineup's `count`, the full slot key `"2/2#1"` in Lua (rulings
  16, 19); a sentence that could read as a layout's cell
  (**cell plate**) names which. Lua and JSON take the noun as it
  stands (`define_lineup`, the profile key `lineups`), and a new
  lineup verb, key or reply field does the same, never coining a
  synonym. Rejected for it: *layer*, the keybinding set's; *set*,
  which the `set_*` verbs spend and #2103 retired for lenses;
  *scene*, likewise retired for lenses; *setup*, a screen
  setup's; *view*, KiwiHub's View side's; *group*, *preset* and
  *deck*. The stack layout's direction a zone lines its windows
  up in is its *orientation* (`StackPosition.stackOrientation`,
  `master_orientation`), never a *lineup*.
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
- **setup** — a combination of screens, a **screen setup** (owner,
  #3644 ▸ ruling 2026-12-01; extended by #3757): what a profile
  holds and Known screen setups lists. Copy spends the noun on that alone; the verb sense of
  setting something up stays ("KiwiDesk Setup", the AI page's
  setup prompt). Never call a profile, a Space arrangement, the
  Standard fallback or what sync copies a *setup*: a profile is a
  *profile*, what it lays out its *Spaces*, the fallback **the
  Standard Spaces** (below), and what sync copies the
  **configuration**, defined once in `general.sync.help`. A catalog
  spends its screen-setup word there alone too, so those other
  senses take another word in it; #3757's ruling lists the words
  each catalog avoids. Binds copy and new `docs/` prose, as **the
  Starter** does; existing docs sentences are a sweep of their own.
- **the Standard Spaces** — the Spaces KiwiDesk lays out for a
  screen count no profile holds, until a profile is picked
  (`new_screen_setup.standard`, #3757). Copy names it **the
  Standard Spaces**, its verbs plural; never the *Standard setup*,
  being no combination of screens, nor a *Standard profile*, being
  no profile. "New profile from Standard…" and the profile banner's
  "Standard: ‹name›" keep the short form, naming where a profile
  starts and which Standard runs.
- **Screen N** — the number a profile gives a screen (#3647):
  copy names it "Screen 2", through the `monitor_card.number_badge`
  frame, and never a bare numeral, which reads as a count — except in
  the save pill's "Screen numbers" row, whose label names the noun
  for every entry ("1 LG UltraWide · 2 Studio Display"), and the New
  Screen Setup window's tags ("keeps 1, as in Desk", "new · takes
  2"), which sit under the card's "Screen N" badge (owner,
  2026-11-30, #3648). A sentence
  naming a pinned number says "Screen N"; one naming the physical
  screen says its name. Where every setup has its own Screen 1 —
  Known screen setups — copy names screens by name alone.
- **the Starter** — the built-in profile KiwiDesk seeds from the
  screens a Mac has and recomposes when they change (#485; the
  profile flagged `isStarterSetup`, its one row in the Profiles page's
  Built-in card). Copy names it **the Starter**, capitalised, every
  Starter file reading as that one noun (#3644 ▸ ruling
  2026-12-01); its generated name (**Ultrawide**, **Widescreen +
  1**) is a title, not a second noun. Never call it a *setup*
  (**setup**, above). Retired as its name: *starter setup*, *starter
  profile*. Binds copy — a label, a catalog value, CLI text — and
  new `docs/` prose; the existing docs sentences are a sweep of
  their own. A catalog puts its word for *profile* before its
  translated name only where the bare name reads as an ordinary
  word (fr «Départ», "departure"); where it does not, the bare
  name stands alone (owner ruling 2026-12-18, #4000). The
  catalog's `profiles.which_loads.the_starter` records which form
  it took, and every sentence naming the Starter follows it.
  Nothing guards this; it is review's.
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
- **expand** vs **reveal** — the *expand* is the shelf changing
  shape as the bars it shows change (`animations.set_on_expand`,
  `set_expand_duration`): a bar growing out of its neighbour, the
  plate gliding, the App Bar's row dissolving; a *reveal* is a
  hiding bar coming onto its edge (`kiwishelf.set_reveal_style`,
  `animations.set_reveal_duration`). An App Bar group *expanding*
  is neither, and a sentence that could read as two of them names
  its subject.
- **animation** vs **motion** — KiwiDesk's own word for its
  window movement is **animation**, in every catalog and in the
  destination that holds it (#1017). *Motion* is reserved for
  quoting Apple's "Reduce Motion", which the same card's help
  text does — using it for our own feature made the destination
  read as the accessibility setting, worst of all in German
  where *Bewegung* is macOS's own word for it.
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
- **padding** — room INSIDE a thing, between its own edge and
  its content: the third of the set, since a gap sits between
  things and a margin outside one. A locale keeps it apart from
  its gap and margin words, and from its colour *fill* noun. Name
  a shelf knob for what it produces, never for padding: #1682's
  `kiwishelf.set_item_padding` became `kiwishelf.set_glyph_size`
  before shipping (#1713, `GlyphSizeTests`) — and never an *item
  size*, which the **item** row rules out.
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
- **sizing** — the collective of a layout's size adjustments:
  the BSP and stack ratios, the scrolling slot size, the
  stack/track weights and the run sizes (`Space.runSizes`,
  #2709) — what `resize` writes and
  `reset_layout_sizing` clears (#764, `ResetLayoutSizingTests`).
  A single extent stays a *size* (`slot_size`,
  `min_window_size`), and a *count* or *limit* (`master_count`,
  `track.set_limit`, grid `columns`/`rows`) is structure rather
  than sizing; the ruling is `docs/design-decisions.md` ▸ A
  reset of layout sizing. Do not coin *dimensions*,
  *proportions* or *geometry* for the set.
- **zone** — three ruled senses, and no fourth without an
  argument: the stack layout's master/stack **zones**
  (`layout_params.stack_position.help`), the drag **drop zone**
  (`drag.drop_zone`), and — since #1255/#1258 — the region an
  axis divides, in the resize refusal pills ("This zone divides
  widths, not heights", "This zone has nothing to divide"),
  which is layout-agnostic and so covers bsp and track where
  neither layout has zones of its own. Do not coin *region* or
  *area* for that third sense: *area* names a screen's split
  (the **area** entry), and the reason `zone` was struck off the
  Space-rename candidates is that it already meant two things
  (`docs/design-decisions.md`).
- **style** — names WHERE or HOW something is drawn, not what
  the drawn thing is called (`background_style`).
- **layer** — a named alternate keybinding set; only the active
  one fires (`KeyLayer`, `config.layers`, `define_layer` /
  `switch_layer`). Retired as a name for it: *mode*, which a
  space's layout spends (`LayoutMode`, `space_modes`); the
  ruling is `docs/design-decisions.md` ▸ Shortcuts.
- **cascade level** — one step of the global ← profile
  resolution. Say this, not "layer", now that *layer* names the
  keybinding set (`docs/lua-reference.md`'s Config Cascade
  section is where the two collide), and not "tier" either:
  *tier* is already spoken for twice over by `SettingTier` /
  row tiers (`docs/ui-patterns.md`) and the bars' dim tiers.
- **lens** — a named KiwiVision: the apps it keeps clear, its
  own shortcut and any KiwiVision setting it overrides (#2103
  ruling 28; JSON `kiwivision.lenses`, its Lua verbs
  `kiwivision.define_lens` and `kiwivision.toggle(lens)`). Each catalog translates the common noun,
  and the user names each one ("Writing"). Retired as names for
  it: *set*, *room*, *scene*, *session*, *focus*, *layer* and
  *mode*, each already spoken for or rejected on #2103.
- **KiwiHub** — the product name of the key panel and its
  sides (Lua `kiwihub.show(side)`, #2265). Write **KiwiHub** where
  copy — a label, a catalog value, `docs/` prose — names the whole
  panel, and a side's own name where it names one; a row title
  stays a verb phrase on the side's name (#2245). As a product
  name it appears verbatim in every catalog —
  `scripts/localization_guards.py`'s `PRODUCT_NAMES` is the
  register — and a string naming the panel takes the
  `kiwihub.name` key rather than a second key spelling it.
  Retired as its name in a label, a catalog value or a user doc:
  *key panel*, which `docs/design-decisions.md` may still argue in.
- **shortcuts panel** — the key panel's Shortcuts side, the
  read-only list ⌃⌥K opens (#326, #2246); its VoiceOver name.
  Retired as names for it: *shortcuts reference*, *reference
  panel*. Binds **copy** — a label, a catalog value, CLI help
  text, `docs/` prose — and not identifiers, so
  `ShortcutsReferenceBuilder` and `ShortcutsReferenceTests` stay
  as they are; the doc comments that still spell the retired
  name describe those types and are the sweep a rename of them
  would carry. The split was not a coining but a drift — everything
  POINTING at the panel said "shortcuts panel" while the panel's
  own accessibility name said "Shortcuts reference", so a
  sighted user read one noun and a VoiceOver user heard another
  for one surface, and all ten catalogs faithfully mirrored it
  (#1316). The general class is two words for one thing, which
  `DestinationNameCollisionTests`' exact-collision predicate
  cannot see — but THIS surface is held:
  `ShortcutsPanelNounTests` asks, per catalog, that the panel's
  own accessibility name is the noun the shortcut opening it
  already uses, and the same of every side of the key panel
  (#2245); the last-app opener's row is held to the app strip's
  name instead (#4097, [gui-strings.md](gui-strings.md) ▸
  Strings). **A panel a shortcut row opens joins that suite's
  `pairs` in the change that adds it.**
- **window switcher** / **view picker** — the key panel's
  Windows and View sides, which ⌃⌥J and ⌃⌥L open, by their
  VoiceOver names (#2245, #2309); with the shortcuts panel between
  them the panel's first three sides are J, K and L (#2246); a side
  name is translated, never kept as an English word. Retired as
  the panel's NAME: *Jump to window*, which stays its field
  prompt — the panel's own verb is *Jump* — and never a brand
  name.
- **Desktops** / **Desktop overview** — KiwiHub's fourth side
  (Lua `kiwihub.show("desktops")`, #1229): **Desktops** as the
  side's title, **Desktop overview** as its VoiceOver name and in
  its Shortcuts row, "Show Desktop overview". Inside it a Space's
  line in a Desktop's column is a **place**; a window taken along is
  **picked up** and **dropped**, never *grabbed*, *cut* or
  *pasted*, and **Put back** undoes a pick. A key it adds is a
  stored `KiwiHubKey` name, named for the act, so a rename owes a
  `ConfigMigration` step. Never a *map*, *board* or *Exposé*.
- **View** — the ⌃⌥L side's name (Lua `kiwihub.show("view")`,
  #2309): one chord reaching the Layout, Profile and KiwiVision
  lines, each a **line** of chips or tiles. Write **View** as the
  side's name and **view picker** where its VoiceOver name is
  meant. Retired as the side's name: *Layouts*, which names its
  Layout line alone, and *layout picker*. The word binds copy
  naming that side; it does not reach a sentence about a window
  or a screen.
- **look picker** — the full-screen panel ⌃⌥⇧L opens (Lua
  `look.show_picker()`, #3038), by its VoiceOver name and in its
  Shortcuts row, "Show look picker", the two held to one noun by
  `ShortcutsPanelNounTests`. It is KiwiDesk's own panel
  and no KiwiHub side, so copy naming it never says *KiwiHub* or
  *side*; never a *theme picker*, since a look is never a
  *theme*.

See `docs/design-decisions.md` for each ruling's rationale, and
`docs/ui-patterns.md` ("Labels & wire names") for when a rename
moves the label vs the wire.
