---
paths:
  - "Sources/KiwiDeskCore/Profiles/**"
  - "Sources/KiwiDeskCore/Models/Screen*.swift"
  - "Sources/KiwiDeskCore/Config/SpaceOverview*.swift"
  - "Sources/KiwiDesk/SpaceOverview/**"
  - "Sources/KiwiDeskCore/Models/TemporarySpace*.swift"
  - "Sources/KiwiDeskCore/Models/HeldOrigin*.swift"
  - "Sources/KiwiDeskCore/Config/Lineup*.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+Lineups*.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+ScreenArea*.swift"
  - "Sources/KiwiDeskCore/Config/GuiConfig+Spaces*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+Lineup*.swift"
  - "Sources/KiwiDeskCore/Commands/LineupReading*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DisplayAreaCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceLifecycleCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+SpaceDisplayCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Lineups*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+SpaceChipLifecycle*.swift"
  - "Sources/KiwiDeskCore/Resources/Locales/**"
  - "Sources/KiwiDesk/Settings/Components/Screens/**"
  - "Sources/KiwiDesk/Settings/Components/Profiles/**"
  - "Sources/KiwiDesk/Settings/Components/Lineups/**"
  - "Sources/KiwiDesk/Settings/Components/AppRules/**"
  - "Sources/KiwiDesk/Settings/Sections/Space*.swift"
  - "Sources/KiwiDesk/Settings/Sections/Screens*.swift"
  - "Sources/KiwiDesk/Settings/Sections/Profiles*.swift"
  - "Sources/KiwiDesk/Settings/Sections/Starter*.swift"
  - "Sources/KiwiDesk/Settings/Sections/Standard*.swift"
  - "Sources/KiwiDesk/Settings/Sections/AppRule*.swift"
  - "Sources/KiwiDesk/Settings/ProfileHeader*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Screens*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Screens*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Spaces*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Spaces*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Profiles*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Profiles*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+AppRules*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+AppRules*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Lineups*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingView+Spaces*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingStart*.swift"
  - "Sources/KiwiDesk/NewScreenSetup/**"
  - "Sources/KiwiDeskCore/Bar/SpaceBarItemView+Marker*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Coding*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SpacePin*.swift"
  - "Sources/KiwiDesk/Settings/PageSummary*.swift"
  - "Sources/KiwiDesk/Settings/Components/General/SyncText*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Root*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+ForgetSetup*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+StarterRestore*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Discard*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+SaveAction*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+Lineups*.swift"
  - "Sources/KiwiDesk/Settings/SettingsHeaderBar+Status*.swift"
  - "Sources/KiwiDesk/Settings/SettingsDiffRowSource+Drift*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingCatalog+Lineups*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingGroups*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/OrphanedShortcutsGroup*.swift"
  - "Sources/KiwiDesk/Settings/Components/Bars/BarsGates*.swift"
  - "site/src/i18n/**"
  - "docs/user-guide*"
  - "docs/lua-reference*"
  - "docs/spaces-and-desktops*"
---

# Vocabulary: Spaces, screens and profiles

Part of [config-vocabulary.md](config-vocabulary.md), which holds the
family's shared rules and its index.

A bold noun this file does not define is in the file that index
names for it.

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
  is why `page_summary.app_rules.subtitle`'s "%1$d apps pinned or
  floating" (the app→Space sense) and
  `page_summary.monitors.subtitle`'s "%2$d Spaces pinned" (the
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
- **area** — one of the side-by-side or top-to-bottom parts a
  screen is **split** into, each with its own Spaces (#3517); an
  area may be split again the other way (#3541); *split* is the
  verb. In copy an area is named by position — the words Left /
  Middle / Right and Top / Bottom, a nested area by one key per
  two-word name, "Area 1" onwards where `ScreenSplit.positions`
  numbers them — or by the name a user gave it, and a Space's place
  reads "Screen 1 – Left" (the screen as its **Screen N**,
  below). Never *segment* (the Space Bar's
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
- **Space overview** — the full-screen picture of every screen's
  Spaces (#4528), `space_overview` in Lua, `gui.json` and code. Name it
  in full; *the overview* may only follow the full name within the
  same text, since `DesktopOverview` and the key `kiwihub.overview`
  spend the bare word on KiwiHub's **Spaces side**. Never call it
  *Mission Control*, which is macOS's own.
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
