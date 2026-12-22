---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+ProcessIdentity*.swift"
  - "Sources/KiwiDeskCore/Events/ProcessIdentity*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileAll*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+AppObservation*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+BootScan*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Heal*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowServerWakeUp*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FloatVerdict*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ActivationFocus*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Apps*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Notifications*.swift"
---

# Processes and their activation policy

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **Every pass that attaches apps reads `liveApps`, and a pid
  ≤ 0 never attaches (#1785).** The raw running-app list has no
  entry that could adopt a LaunchServices child — listed with
  pid -1, the measurement is
  [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s — and an
  observer keyed on -1 names every such process at once.
  `liveApps` adds each window owner the list lacks, resolved by
  the WindowServer's pid through `ProcessIdentity.appAt`, and
  prunes its register of a pid that stopped running;
  `syncObservation` and `attach` refuse an unnamed pid; and a
  terminate announced without a pid retires the observed
  processes that are gone — gone by the process table
  (`ProcessIdentity.runs`, a `sysctl` read where a zombie is gone
  too; `proc_pidinfo` answered ESRCH for one and `kill(pid, 0)`
  still 0 on macOS 27.0, 2026-09-30), never by a record
  LaunchServices may have lost (`ProcessIdentityTests`,
  `ProcessPolicyReadingTests` ▸ `unnamedExitReadsTheProcessTable`,
  `ProcessIdentitySeamTests` ▸ `rawListHasItsReaders`). The one
  pass reading the raw list is `reconcileAll` before `start()`,
  where nothing attaches (#672); its branch says so.
- **A missing LaunchServices record is not a prohibited process
  (#1785).** `NSRunningApplication(processIdentifier:)` answered
  nil for a RUNNING process for tens of milliseconds as its app
  activated (device, 2026-09-30, the listed process too), and
  `?? .prohibited` at an ownership gate detached it with every
  window it held. So a process's activation policy has ONE
  reading, `EventLoop.policy(of:)`: for an observed process the
  policy last FILED, else LaunchServices' answer; and one door
  files it, `notePolicy`, which keeps the policy last read
  while `ProcessIdentity.runs` says the process is alive and
  files `.prohibited` once it is gone. An observed process's
  policy is read through `policy(of:)` on every notification
  path, never from LaunchServices, which is a synchronous XPC
  round trip that an app activation re-arms even on a retained
  `NSRunningApplication`: 1.2 s of main thread in 30 s of Space
  switching (#1936, device 2026-10-03). A fresh read is filed
  only where one is already in hand or is worth its one read —
  the off-main window-list read, a pass that walked the list,
  and a created or returning window through `refreshPolicy`,
  since an app flips its policy without activating — and a new
  filer joins `ProcessIdentitySeamTests`' census with its
  reason. For the round-trip reason the heal sweep walks the
  running-app list only for an unwatched app its gate lets in
  (`ProcessPolicyReadingTests` ▸
  `healWalksTheListOnlyForAnUnwatchedApp`). The reading's hidden
  state is one read old, so only the live `appIsHidden` may
  drop an app's windows (`ReconcileSnapshotTests` ▸
  `unhideDuringTheReadKeepsWindows`). The reconcile and
  notification ownership gates, the boot sweep's step and the
  float and overlay verdicts take `policy(of:)`, and a new
  reader of a policy takes it too (`ProcessPolicyReadingTests` ▸
  `lostRecordKeepsARunningProcess`, `lostRecordDetachesAGoneProcess`,
  `keptPolicyFollowsTheLastRead`,
  `observedProcessAsksNothing`, `freshReadsAreFiled`;
  `ReconcileSnapshotTests` ▸
  `readingCarriesPolicyAndHidden`; `ProcessIdentitySeamTests` ▸
  `policyHasOneReading`).
