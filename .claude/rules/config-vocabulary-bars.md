---
paths:
  - "Sources/KiwiDeskCore/Bar/**"
  - "Sources/KiwiDeskCore/Layouts/AppBar*.swift"
  - "Sources/KiwiDeskCore/Layouts/SpaceBar*.swift"
  - "Sources/KiwiDeskCore/Layouts/Bar*.swift"
  - "Sources/KiwiDeskCore/Layouts/KiwiShelf*.swift"
  - "Sources/KiwiDeskCore/Layouts/Shelf*.swift"
  - "Sources/KiwiDeskCore/Layouts/LayoutAppBar*.swift"
  - "Sources/KiwiDeskCore/Models/LayoutMode+Symbol*.swift"
  - "Sources/KiwiDeskCore/Commands/AppBarCommandSetting*.swift"
  - "Sources/KiwiDeskCore/Commands/SpaceBarCommandSetting*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiShelfCommandSetting*.swift"
  - "Sources/KiwiDeskCore/Commands/BarSettingChoice*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AppBarCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+AppBar*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+SpaceBar*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+KiwiShelf*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Bar*Menus*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+ShelfRevealCue*.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/**"
  - "Sources/KiwiDesk/Settings/Components/Icons/**"
  - "Sources/KiwiDesk/Settings/Sections/BarsSection*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+AppBar*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+AppBar*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+SpaceBar*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+SpaceBar*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+KiwiShelf*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+KiwiShelf*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+LayoutAppBar*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+LayoutAppBar*.swift"
  - "Sources/KiwiDesk/Settings/SettingsCatalog+Bars*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingBars*.swift"
  - "Sources/KiwiDeskCore/Tiling/AnimationSettings*.swift"
  - "Sources/KiwiDeskCore/Config/AppWideSettings+Groups*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SettingsCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Layouts*.swift"
  - "Sources/KiwiDesk/Settings/Components/Colors/**"
  - "Sources/KiwiDesk/Settings/SettingsDestination*.swift"
  - "Sources/KiwiDesk/Settings/HomeCardContent*.swift"
  - "Sources/KiwiDesk/Settings/HeaderSearch*.swift"
  - "site/src/i18n/**"
  - "docs/user-guide*"
  - "docs/lua-reference*"
---

# Vocabulary: the bars

Part of [config-vocabulary.md](config-vocabulary.md), which holds the
family's shared rules and its index.

A bold noun this file does not define is in the file that index
names for it.

- **peek** — the label or list a bar item shows beside itself — a
  label on hover, a list on a click, grown out of its item — and
  the overflow mark's list, the same peek grown out of its mark
  (#1946, #2563, #2571; `animations.on_peek`). It names that
  surface alone: prose saying a parked window "peeks" past an edge
  uses the verb, never a
  setting or label. Never a *tooltip*, which the peek replaced, nor
  a *popover* or *preview*.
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
  nor a *pill* or an *indicator*.
- **Space dots** — one dot per Space, the current one wide, that an
  Auto Space Bar's handle carried (#761) until the progress fill
  replaced them (#3360). Retired: give no new dot the name, and
  never a *pill*, an *indicator* or a *badge*, each spoken for
  in this glossary, nor a *half-moon*.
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
- **indicator** — the bar's **active-item** marker
  (`active_indicator`): which item is current, never a window's
  state. Live and correct — T1 retired "indicator" only as a
  name for the sticky mark.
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
- **expand** vs **reveal** — the *expand* is the shelf changing
  shape as the bars it shows change (`animations.set_on_expand`,
  `set_expand_duration`): a bar growing out of its neighbour, the
  plate gliding, the App Bar's row dissolving; a *reveal* is a
  hiding bar coming onto its edge (`kiwishelf.set_reveal_style`,
  `animations.set_reveal_duration`). An App Bar group *expanding*
  is neither, and a sentence that could read as two of them names
  its subject.
- **padding** — room INSIDE a thing, between its own edge and
  its content: the third of the set, since a gap sits between
  things and a margin outside one. A locale keeps it apart from
  its gap and margin words, and from its colour *fill* noun. Name
  a shelf knob for what it produces, never for padding: #1682's
  `kiwishelf.set_item_padding` became `kiwishelf.set_glyph_size`
  before shipping (#1713, `GlyphSizeTests`) — and never an *item
  size*, which the **item** row rules out.
