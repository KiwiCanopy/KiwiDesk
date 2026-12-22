---
paths:
  - "Sources/KiwiDeskCore/AX/WindowRules*.swift"
  - "Sources/KiwiDeskCore/AX/FloatDetection+Ignore*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+TitleReport*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FloatVerdict*.swift"
  - "Sources/KiwiDeskCore/Config/RuleReach+Families*.swift"
  - "Sources/KiwiDeskCore/Models/AppTitleRule*.swift"
  - "Sources/KiwiDeskCore/Models/TitledSpaceRules*.swift"
  - "Sources/KiwiDeskCore/Models/WindowModel*.swift"
  - "Sources/KiwiDeskCore/State/StateCoordinator+TitledRules*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AppRuleCommands*.swift"
---

# How a rule names an app and a title

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **A float or titled Space rule is read only through
  `AppTitleRule.parse` and spelled only through
  `AppTitleRule.rule(app:title:)` (#2345, #3341).**
  The engine, the profile reach and the Settings lists all
  read the same `app` / `app:title` grammar, and every split or
  colon test written beside that reading has disagreed with it on
  some input — a mixed-case app, a bare trailing colon. So a
  reader asks `app(of:)`, `title(of:)` or `parse`, a key folds
  through `appKey`, and a writer spells through `rule(app:title:)`;
  `FloatRuleGrammarSeamTests` counts every colon split, colon test
  and `\(…):\(…)` spelling in both trees against its register,
  and `FloatRuleGrammarTests` holds the grammar itself.
- **A user rule names an app by `AppRef.listKey`, never by its
  bundle id (#3211).** A float, Tile, ignore or Space rule matches
  the key — the bundle id, or the lowercased process name where the
  app has none — so a matcher takes the key or the `AppRef`, never
  a bare bundle id, and a process with no key matches nothing, a
  guard that lives in `listKey` alone. Only the built-in lists
  (`isBuiltInIgnoredApp`, `ignoresRaisedWindows`) stay keyed by
  bundle id (`AppRuleProcessNameTests`).
