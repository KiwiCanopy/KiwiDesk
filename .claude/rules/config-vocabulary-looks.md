---
paths:
  - "Sources/KiwiDeskCore/Appearance/**"
  - "Sources/KiwiDeskCore/Animation/ReduceMotion*.swift"
  - "Sources/KiwiDeskCore/Config/VisionLens*.swift"
  - "Sources/KiwiDeskCore/Config/VisionLook*.swift"
  - "Sources/KiwiDeskCore/Tiling/AnimationSettings*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LookCommands*.swift"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Look*.swift"
  - "Sources/KiwiDeskCore/Vision/LensRefusal*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionLens*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionReach*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+VisionHold*.swift"
  - "Sources/KiwiDesk/Settings/Components/Looks/**"
  - "Sources/KiwiDesk/Settings/Components/Colors/**"
  - "Sources/KiwiDesk/Settings/Components/KiwiVision/**"
  - "Sources/KiwiDesk/Settings/Sections/LooksSection*.swift"
  - "Sources/KiwiDesk/Settings/Sections/KiwiVisionSection*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+Colours*.swift"
  - "Sources/KiwiDesk/Settings/SettingsValueReadout+Colours*.swift"
  - "Sources/KiwiDesk/Settings/Census/SettingKey+KiwiVision*.swift"
  - "Sources/KiwiDesk/Settings/SettingsCatalog+KiwiVision*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingLooks*.swift"
  - "Sources/KiwiDesk/Onboarding/OnboardingWallpaper*.swift"
  - "Sources/KiwiDesk/LookPicker/**"
  - "Sources/KiwiDeskCore/Commands/Reference/APIRecords+Overlays*.swift"
  - "Sources/KiwiDeskCore/Tiling/TilingSettings+Coding*.swift"
  - "Sources/KiwiDeskCore/Profiles/Profile+CodingKeys*.swift"
  - "Sources/KiwiDeskCore/Commands/ChangeReport*.swift"
  - "Sources/KiwiDesk/Settings/Components/Keybindings/KeybindingCatalog*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LookReach*.swift"
  - "Sources/KiwiDesk/Settings/SettingsModel+LensDiff*.swift"
  - "Sources/KiwiDesk/Settings/SettingsDiffRowSource+LookFold*.swift"
  - "Sources/KiwiDesk/Settings/SettingsDiffRowsView*.swift"
  - "Sources/KiwiDesk/Settings/Components/Simple/SimpleLookCard*.swift"
  - "Sources/KiwiDesk/Settings/Sections/ProfilesSection*.swift"
  - "Sources/KiwiDesk/Settings/SettingsDestination*.swift"
  - "site/src/i18n/**"
  - "docs/user-guide*"
  - "docs/lua-reference*"
---

# Vocabulary: looks, lenses and animation

Part of [config-vocabulary.md](config-vocabulary.md), which holds the
family's shared rules and its index.

A bold noun this file does not define is in the file that index
names for it.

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
- **animation** vs **motion** — KiwiDesk's own word for its
  window movement is **animation**, in every catalog and in the
  destination that holds it (#1017). *Motion* is reserved for
  quoting Apple's "Reduce Motion", which the same card's help
  text does — using it for our own feature made the destination
  read as the accessibility setting, worst of all in German
  where *Bewegung* is macOS's own word for it.
- **lens** — a named KiwiVision: the apps it keeps clear, its
  own shortcut and any KiwiVision setting it overrides (#2103
  ruling 28; JSON `kiwivision.lenses`, its Lua verbs
  `kiwivision.define_lens` and `kiwivision.toggle(lens)`). Each catalog translates the common noun,
  and the user names each one ("Writing"). Retired as names for
  it: *set*, *room*, *scene*, *session*, *focus*, *layer* and
  *mode*, each already spoken for or rejected on #2103.
- **look picker** — the full-screen panel ⌃⌥⇧L opens (Lua
  `look.show_picker()`, #3038), by its VoiceOver name and in its
  Shortcuts row, "Show look picker", the two held to one noun by
  `ShortcutsPanelNounTests`. It is KiwiDesk's own panel
  and no KiwiHub side, so copy naming it never says *KiwiHub* or
  *side*; never a *theme picker*, since a look is never a
  *theme*.
