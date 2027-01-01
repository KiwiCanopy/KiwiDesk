---
paths:
  - "Sources/KiwiDesk/Settings/Components/KiwiHub/**"
  - "Sources/KiwiDesk/Settings/Sections/KiwiHubSection*.swift"
  - "Sources/KiwiDesk/Settings/SettingsCatalog+KiwiHub*.swift"
  - "Sources/KiwiDeskCore/Config/KiwiHubKeys*.swift"
  - "Sources/KiwiDeskCore/Config/KiwiHubSides*.swift"
  - "Sources/KiwiDeskCore/Config/KiwiHubSpaceParts*.swift"
  - "Sources/KiwiDeskCore/Config/KiwiHubWindowRules*.swift"
  - "Sources/KiwiDeskCore/Config/KeyLayer*.swift"
  - "Sources/KiwiDeskCore/Config/LayerGestures*.swift"
  - "Sources/KiwiDeskCore/Config/ShortcutGroup*.swift"
  - "Sources/KiwiDeskCore/Config/ShortcutOffer*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+KiwiHub*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ShortcutGroups*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+ShortcutCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LayerCommands.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Layer*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Shortcut*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/**"
  - "Sources/KiwiDesk/Settings/Sections/Shortcut*.swift"
  - "Sources/KiwiDesk/Settings/Sections/Layer*.swift"
  - "Sources/KiwiDesk/Settings/Sections/KeySequences*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Shortcuts*.swift"
  - "Sources/KiwiDesk/Settings/SettingsCatalog+Shortcuts*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Shortcuts*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingKey*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingView+Keys*.swift"
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/Shortcuts/**"
  - "Sources/KiwiDesk/CLIHelpText*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingSwitcher*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingGestures*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Overlays*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+LuaOnly*.swift"
  - "Sources/KiwiDesk/Settings/Components/Lua/**"
  - "Sources/KiwiDesk/Settings/Sections/DefaultShortcutsRow*.swift"
  - "Sources/KiwiDesk/Settings/SettingsDiffRowsView*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LayerReachDiff*.swift"
  - "Sources/KiwiDesk/Settings/SimpleHeaderSubtitle*.swift"
  - "Sources/KiwiDesk/Settings/Components/Simple/SimpleKiwiHubKeys*.swift"
  - "Sources/KiwiDesk/Settings/SettingsCensusLabel*.swift"
  - "site/src/i18n/**"
  - "docs/user-guide*"
  - "docs/lua-reference*"
---

# Vocabulary: KiwiHub and shortcuts

Part of [config-vocabulary.md](config-vocabulary.md), which holds the
family's shared rules and its index.

A bold noun this file does not define is in the file that index
names for it.

- **shortcut group** — the band a KiwiHub row is listed in: a
  built-in group named by its Lua token, or one a binding's
  `group` makes (#2544, `ShortcutGroup`). Say *shortcut group* in
  copy; a bare *group* stays the App Bar's same-app group, and a
  command's namespace is a *namespace*; `docs/` prose names one
  *shortcut group* at first mention. The `</>` its row falls back
  to is shown, never named: copy writes `</>`, and *Lua mark* is
  the code's name alone (`LuaMark.symbol`), since *mark* is the
  window glyph's word.
- **layer** — a named alternate keybinding set; only the active
  one fires (`KeyLayer`, `config.layers`, `define_layer` /
  `switch_layer`). Retired as a name for it: *mode*, which a
  space's layout spends (`LayoutMode`, `space_modes`); the
  ruling is `docs/design-decisions.md` ▸ Shortcuts.
- **KiwiHub** — the product name of the key panel and its
  sides (Lua `kiwihub.show(side)`, #2265). Write **KiwiHub** where
  copy — a label, a catalog value, `docs/` prose — names the whole
  panel, and a side's own name where it names one; a row title
  stays a verb phrase on the side's name (#2245). As a product
  name it appears verbatim in every catalog —
  `scripts/localization_guards.py`'s `PRODUCT_NAMES` is the
  register — and a string naming the panel takes the
  `kiwihub.name` key rather than a second key spelling it, save the
  Settings page, titled `destination.kiwihub` as every page is (#4166).
  Retired as its name in a label, a catalog value or a user doc:
  *key panel*, which `docs/design-decisions.md` may still argue in.
- **KiwiHub window rule** — an app's or a title's `list`, `more`
  or `never` in Jump to window (Lua `kiwihub.set_window_rule`, #4526),
  Lua-only. With a title it also reaches a dialog, panel or popup
  (#4539): say it so, never "an extra window". Write it whole: a
  bare *window rule* is `float_rules`, `app_rules` and their kind.
- **extra window** — a titled window an app floats above its others,
  such as picture-in-picture or a mini player
  (`ManagedWindow.isExtraWindow`, #4525), a docs word alone. Never
  *overlay*, which takes in menus and popups.
- **More windows** — the section of Jump to window that starts closed
  (`JumpEntry.isUnderMore`, Lua value `more`, #4539). It holds extra
  windows and whatever a rule puts there, so never *extra windows* as
  its name.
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
- **Spaces** — KiwiHub's fourth side (Lua `kiwihub.show("spaces")`,
  #1229, #4527): **Spaces** as its title, its VoiceOver name and in
  its Shortcuts row, "Show Spaces in KiwiHub". Where a bare *Spaces*
  would read as the Spaces themselves, write *the Spaces side* or
  *Spaces in KiwiHub*. Retired as its names: *Desktops*, which names
  macOS's own, and *Desktop overview*, kept as the seeded binding's
  stored label alone, which nothing shows. Binds copy, comments and
  the wire: the `Desktops*` and `DesktopOverview*` types and the
  `desktop_overview.*` catalog keys keep their names. Inside it a Space's
  line in a screen's column is a **place**; a window taken along is
  **picked up** and **dropped**, never *grabbed*, *cut* or
  *pasted*, and **Put back** undoes a pick. A key it adds is a
  stored `KiwiHubKey` name, named for the act, so a rename owes a
  `ConfigMigration` step. Never a *map*, *board* or *Exposé*.
- **Clipboard** — KiwiHub's side over the clipboard history
  (#4167): **Clipboard** as the side's title, **Clipboard history**
  as its VoiceOver name, and *the clipboard history* for the stored
  copies. What it lists is an **item**; one kept past every limit is
  a **favorite**, marked with a kiwi slice, never *pinned*, *starred*
  or *saved*. An item copied without its formatting is **plain
  text**. Say an item was *copied*, or that ⌘V was pressed; never
  that it *was pasted*, which no app answers. Retired before it
  shipped: *clipboard manager*, *clips*, *snippets*.
- **View** — the ⌃⌥L side's name (Lua `kiwihub.show("view")`,
  #2309): one chord reaching the Layout, Profile and KiwiVision
  lines, each a **line** of chips or tiles. Write **View** as the
  side's name and **view picker** where its VoiceOver name is
  meant. Retired as the side's name: *Layouts*, which names its
  Layout line alone, and *layout picker*. The word binds copy
  naming that side; it does not reach a sentence about a window
  or a screen.
