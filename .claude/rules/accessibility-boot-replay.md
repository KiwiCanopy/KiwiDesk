---
paths:
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BootUnknownWindows*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Restore*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+CrossSession*.swift"
  - "Sources/KiwiDeskCore/State/CrossSessionMatch*.swift"
  - "Sources/KiwiDeskCore/Power/CrashRecovery*.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Adopt.swift"
  - "Sources/KiwiDeskCore/Models/StateSnapshot+Pending*.swift"
---

# The boot's replay of the last session

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **Boot replays the previous session before its first pass
  draws (#930).** The scan files what it finds in AX order into
  the active Space, remembering nothing, so a retile ahead of the
  replay tiles every hidden Space's windows on screen and parks
  them again — and the strand net re-centres a parked float
  before its capture is seeded. So nothing in `finishBoot` ahead
  of `arrangeBootDesk` issues a pass, and a new boot-time restore
  source joins `CrashRecovery.takeBootSnapshot` rather than
  replaying after it, as the crash autosave once did from
  `crash.start()`. The one ruled second door is the cross-session
  candidate (#1385): `arrangeBootDesk` takes
  `takeCrossSessionCandidate` — produced by that same
  `takeBootSnapshot` — only where the session is nil, and its
  late phases, the arrival claim and the title pass, run after
  boot by design, since macOS reopens windows for a minute
  (`CrossSessionRestoreTests`). `BootArrangeWiringTests` needles the tail;
  `BootArrangesAfterRestoreTests` and
  `InPlaceRestartNoMotionTests` drive `arrangeBootDesk` over a
  scanned desk and read every frame it issues through
  `FrameApplier.issued`. File a window that is up before the
  scan and outside `StateSnapshot.filedWindows` — "What's new"
  after an update (#3840), or any app's window opened while
  KiwiDesk was not running (#3852) — in the restored active Space
  ahead of `activateSpaceOfFocusedWindow`, which follows that
  filing (`fileUnknownWindowsInFront`). A window `filedWindows`
  names is known and keeps the replay's Space, and so does one
  an app rule filed, a sticky or full-screen one, and one whose
  app `CrossSessionMatch.mayStillPair` (`BootOwnWindowSpaceTests`,
  `BootUnknownWindowTests`). A new snapshot list that files
  a window joins `filedWindows`.
- **Boot's and the wake replay's layout passes wait for the
  hand to rest (#804)**: their state lands at once, the pass is
  owed — state-and-layout-passes.md ▸ Window motion says whose it is.
