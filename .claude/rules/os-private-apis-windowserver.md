---
paths:
  - "Sources/KiwiDeskCore/OS/WindowListRead*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowLevel*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowVisibility*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+Transaction*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowMove*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLightEventPort*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLightWindow*.swift"
  - "Sources/KiwiDeskCore/OS/WindowServerWatch*.swift"
  - "Sources/KiwiDeskCore/OS/PrivatePathProbe*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+WindowBounds*.swift"
  - "Sources/KiwiDeskCore/AX/FloatDetection*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+WindowServer*.swift"
---

# Window lists, order and events from the WindowServer

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

- **No SkyLight ORDER applies to an AppKit-owned window
  (#1962).** Probed 2026-10-05 on macOS 27.0.1 with the stack read
  back from `CGWindowListCopyWindowInfo`, in the same run-loop pass
  and after it: `SLSTransactionOrderWindow` committed with
  `SLSTransactionCommit`, `SLSOrderWindow` (which returns 0) and
  `SLSTransactionOrderWindowGroup` with a plain commit all left an
  `NSPanel` where it was. AppKit's own `order(_:relativeTo:)` makes
  that group call with the same arguments, commits through
  `sls_transaction_commit_ca`, and applies it through
  `SLSWindowBridgedOrder`. A SkyLight MOVE of the same panel
  (`SLSTransactionMoveWindowWithGroup`) does apply (#1956). So an
  own window is re-stacked through AppKit, and Core resolves none
  of those order symbols (`BorderOrderCensusTests`).
- **A public window-list read can stall the main actor from any
  thread (#2531).** `CGWindowListCopyWindowInfo` first waits for
  WindowServer to take this process's pending window updates, and
  holds the connection lock while it waits; a main-actor
  CATransaction commit then waits on that lock — ~500 ms per read
  while a slow app held WindowServer (sampled 2026-10-26). So
  moving such a read off the main actor does not take it off the
  main actor's path: a per-window layer reads `SLSGetWindowLevel`
  (`FloatDetection.windowLayer(of:)`, `layerReader`, the public
  read their fallback), as does the raise gate's on-screen flag
  (`FloatDetection.isOnScreen`; why it takes two SLS reads is
  `SkyLight+WindowVisibility.swift`'s docstring). **A per-window
  read standing in for a public one whose consumer abstains on
  nil answers nil wherever the public read has no entry, never
  only its value**: the raise gate abstains on nil, and a SkyLight
  `false` there turns that into a refusal
  (`WindowVisibilityReadTests`, `RaiseGateOnScreenSeamTests`).
  A new whole-list read states its
  cadence and why no per-window read answers it. Every public
  list read goes through `WindowListRead.copy` with a site name,
  which logs a read past 50 ms with its site and thread, so a
  stalled turn is attributed to the read that held it
  (`WindowListReadSeamTests`, `WindowListReadTests`; #2634). The
  line writes through its own `Logger`, since reads run off the
  main actor and `KiwiCore.onLog` is `@MainActor`; a sibling read
  of the same class (`CGWindowListCreate*`) takes the door too.
- **WindowServer's window create/destroy notifications are a
  WAKE-UP, never a source of truth (#1877).** Codes 1325/1326
  through `SLSRegisterNotifyProc`, window id at payload offset 8
  (probed 2026-10-06, macOS 27, recorded on #1877); what a hit
  may do is [accessibility-heal.md](accessibility-heal.md)'s. **The main
  connection's event port has ONE owner, `SkyLightEventPort`**,
  and every notify-proc consumer registers its codes through it
  and drains through it, never through a second `CFMachPort` on
  the same port: a proc hears nothing until the port is drained,
  and a second port splits the drain
  (`SkyLightEventPortSeamTests`).
