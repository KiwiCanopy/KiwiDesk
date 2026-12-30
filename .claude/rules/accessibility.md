---
paths:
  - "Sources/KiwiDeskCore/AX/**"
  - "Sources/KiwiDeskCore/Events/EventLoop*.swift"
  - "Sources/KiwiDeskCore/Events/ProcessIdentity*.swift"
  - "Sources/KiwiDeskCore/Events/SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Boot.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+BootUnknownWindows*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+WindowServerWakeUp*.swift"
  # The one file outside AX/ that messages an app (#1508).
  - "Sources/KiwiDeskCore/OS/WindowControl*.swift"
---

# Accessibility (AX) bridge

Canonical for this subsystem (AGENTS.md §5 indexes it). This
file holds the rules that bind every AX call and the index of its
siblings below.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [off-main](accessibility-off-main.md) | an AX read an event arm makes: the off-main doors, a reading in flight, what is read with the window list, `track`'s layer |
| [bulk-passes](accessibility-bulk-passes.md) | a pass over every observed app: the Desktop switch's batch and what waits for its fold, a bound Desktop's rule sweep, the WindowServer gate, the settle's arrival sweep |
| [float-detection](accessibility-float-detection.md) | `WindowFacts`, the ignore predicate and its title-bar button, a float reason, letting an ignored window go, the wait for a window that has not drawn |
| [app-rules](accessibility-app-rules.md) | reading or writing a float or titled Space rule, and the key a user rule names an app by |
| [observers](accessibility-observers.md) | an `AXObserver`'s registration: its thread and its run loop modes |
| [heal](accessibility-heal.md) | the adoption heal, a refused registration, a locked or returning session, a WindowServer create or destroy |
| [boot-scan](accessibility-boot-scan.md) | the boot scan and startup sweep: the messaging timeout, chunks, the per-app budget, an early return inside `reconcile`, the skipped warmup |
| [boot-replay](accessibility-boot-replay.md) | what boot restores before its first layout pass, and a new restore source |
| [processes](accessibility-processes.md) | the running-app list, a pid, a process's activation policy |
| [shadows](accessibility-shadows.md) | the button-less twin window: its verdict, its wait, handing it back |
| [hidden-apps](accessibility-hidden-apps.md) | a hidden app's windows: the drop, adoption, the warm |
| [removals](accessibility-removals.md) | a sweep's removal of a window AX stopped listing: the census gate, and the carried, reach-departure and fullscreen arms |

## Every AX call

- AX calls are slow and can block. Never call them inside tight
  loops or layout math — snapshot state first, then compute.
- **Every AX message to another app runs inside
  `WorkMeter.shared.ax { … }`** (#1508) — the attribute reads
  and writes, the actions, the multi-attribute read, the
  window id lookup (`_AXUIElementGetWindow`) and an observer's
  notification adds and removes, wherever in Core they are
  spelled. The per-switch AX count is what a
  performance change is measured by (the `measure-work` skill),
  and an unmetered call makes that count lie in the change that
  adds it. `WorkMeterAXSeamTests` reds a bare call. **A change
  that adds AX messages on the Space-switch path states how many
  per switch, and why, in its PR and at the read's docstring**
  (owner, 2026-10-17): a release comparison that finds the count
  grown then reads a decision, not a bug to chase — 3.0.0's +14 on
  bsp ↔ scrolling was left unattributed for want of that line.
- Electron/WebKit apps answer AX queries lazily (100–300 ms).
  `AXEnhancedUserInterface` is set to `true` on managed apps to
  keep their AX tree warm; do not remove it without a replacement.
