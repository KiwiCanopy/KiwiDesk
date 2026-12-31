---
paths:
  - "Sources/KiwiDesk/Settings/**"
  - "Sources/KiwiDesk/Onboarding/**"
  - "Sources/KiwiDesk/Shortcuts/**"
  - "Sources/KiwiDesk/Updates/**"
  - "Sources/KiwiDesk/BootNotice/**"
  - "Sources/KiwiDesk/CuePlate/**"
  - "Sources/KiwiDesk/Jump/**"
  - "Sources/KiwiDesk/LookPicker/**"
  - "Sources/KiwiDesk/SpaceOverview/**"
  - "Sources/KiwiDesk/NewScreenSetup/**"
  - "Sources/KiwiDesk/ProfileFailure*.swift"
  - "Sources/KiwiDesk/ConfigIssuesWindow*.swift"
  - "Sources/KiwiDesk/AppDelegate*.swift"
  - "Sources/KiwiDesk/StatusItemController*.swift"
---

# GUI: sheets, popovers and alerts

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

- **A picture whose object is NOT the draft goes in a sheet, and
  writes nothing** (#859). Choose the container by whose object the
  picture is — draft → the page's own preview
  ([gui-pictures.md](gui-pictures.md)), anything the user
  is not editing → a sheet off the thing that names it, save that
  a page with no draft whose rows write at once previews its own
  live values (KiwiVision's Default chip, #2103 — a lens's
  chip is a draft like any other) — and keep the sheet
  read-only, a sheet that grows a commit being a dialog wearing
  the wrong chrome — save Compare and Copy, whose two Keeps run
  through the closures its row hands it (#2324 ruling 14), and the sync
  sheet at Save, whose one Save runs through the closure the shell hands
  it (#2450), and the switch-to-Shared prompt, whose answer runs through
  the closure the Shared look row hands it (#2820), and Clear History…,
  whose one clear runs through the closures its card hands it (#4167 ▸
  Settings; a further one is a ruling too). A read-only sheet also
  answers the keyboard both ways: Return on its one dismissal, and
  Escape, which a `Button` cannot carry beside `.defaultAction` so the
  content
  view takes `.onExitCommand`. `SheetPresentationSeamTests` is the
  register of which files may host one and holds the dismissal
  contract, including the structural half that matters most —
  no sheet's content takes a `SettingsModel`, so reaching the draft is a
  new stored property rather than a one-token edit. **Why**, in full, is
  `docs/design-decisions.md` ▸ the panel's object is the DRAFT;
  the popover/alert/sheet split is `docs/ui-patterns.md`'s. Do not
  re-argue either here.
- **A presentation whose content is built from ONE row is handed
  that row** — `.sheet(item:)` / `.popover(item:)` over an
  `Identifiable` request, never `isPresented:` (#843). Drawn at
  the presentation rather than at the sheet on purpose: the reason
  is that `isPresented:` builds content from parent state written
  in the same tick, which has nothing to do with which chrome is
  used, and the defect was found on a popover. Sheets are simply
  where the tree has no legacy call sites, so
  `SheetPresentationSeamTests` can hold it absolutely there while
  the existing `.popover(isPresented:)` sites are grandfathered.
  (An earlier draft of this bullet said how many those are, and was
  wrong — in the commit whose subject was three other false
  counts. A count in a rule file derives or cites a guard; this one
  can do neither, so it is gone rather than corrected.)
- **A profile act's failure with no warning line to land on is a
  `ProfileFailure`, shown through `present()`** (#4119), never a
  hand-built `NSAlert`; a save, a load or a setup pick that also
  shows on a line takes its sentence from the same type. The New
  Screen Setup window's own `.alert` is the exception, since its OK
  can close the window. When a failure is a line and when an alert is
  `docs/ui-patterns.md`'s; how a failed claim is worded is
  [profiles-monitor-sets.md](profiles-monitor-sets.md)'s.
