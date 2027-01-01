---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+ReconcileOffMain*.swift"
  - "Sources/KiwiDeskCore/Events/OffMainReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+SwitchReconcile*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tracking*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ShadowWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowServerWakeUp*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ActivationFocus*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Apps*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Notifications*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FocusReport*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+FlightDepartures*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Lifecycle*.swift"
  - "Sources/KiwiDeskCore/Events/AXReadCoalescer*.swift"
  - "Sources/KiwiDeskCore/AX/FloatDetection+Ignore*.swift"
---

# Reads off the main actor

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **The activation, focus, close and hide arms, and the
  #1157/#675 one-shots, read OFF the main actor (#1930,
  #1888, #2027).** `appActivated`,
  `handleFocusedWindowChanged`, the destroy/minimize arm,
  `appHideChanged`, `scheduleRemovalRecheck` and
  `scheduleTransientRetrack` reconcile through
  `reconcileOffMain` — an unhide that adopts a window of the
  active app then re-asks the activation's focus through
  `requestActivationFocus`, since the activation's own report
  can settle on the hide drop first, and lands it as the focus
  command (`onUnhideFocus`), since the unhide's retile just
  placed the window and a report would read as its #1161
  bounce (`ReconcileOffMainRecheckTests` ▸
  `unhideFocusesTheActiveApp`, `PlacementIntentTests` ▸
  `unhideFocusIsHonored`) —
  and the activation reads its focused window through
  `requestFocusedWindowID`; a new
  event-driven caller takes the same doors or joins
  `SyncReconcileCensusTests`' `allowed` map with its reason. The
  cost of these reads is the APP's: System Settings answered its
  window list in 100–157 ms idle and up to 745 ms under a
  saturated GPU, and its focused window in up to 120 ms (device,
  2026-10-03), on every Space switch that touched it; one
  Finder close cost up to 930 ms in the destroy arm's
  reconcile (2026-10-06). A close the arm DEFERS (a tab
  carrier, an expected absence) stays synchronous: its removal
  is the reconcile's and must land before the successor's
  focus report, or the close-return raise stands down (#936,
  `ReconcileOffMainTests`). An unnamed close's window was
  already swept, so it reads off main like a reported one.
  Three
  obligations come with an off-main read:
  - **The flight stays out of the sweep.** The list is up to one
    read old when it applies, so `PrefetchedWindows` keeps a
    window tracked during the read live and refuses to re-adopt
    one gone during it; one list read is outstanding per app,
    and what waits on it is owed by that read's one reconcile.
    A path that ends or minimizes a window notes it in
    `FlightDepartures`, and a reconcile adopts from a reading
    only through `adoptableArrivals`, so a window that departed
    during the read is read live rather than adopted from it
    (`ArrivalAdoptionTests` ▸ `closedDuringTheReadIsNotAdopted`,
    `serverDestroyedDuringTheReadIsNotAdopted`).
  - **A late report is judged at delivery**, by the gates
    [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s delivery
    clause owns; an untracked window waits for a reconcile begun
    after its event — the one parked behind a read in flight,
    else that read, else a fresh one.
  - **The app the user left lands after the new app's report**
    whenever its read is slower; what that means for the
    close-return raise is
    [state-and-layout-raise-order.md](state-and-layout-raise-order.md)'s
    (#1930).

  **What the apply needs of each window is read WITH the list
  (#1933)** — what `ListedWindow` and `TrackedReading` carry —
  through `ListedWindowReader`, built on the loop's own seams;
  before this, System Settings' `AXFullScreen` alone cost up to
  123 ms on the main actor (2026-10-03). A value the apply comes
  to need joins the reader rather than being read beside it, and
  a seam the reader captures reads no `EventLoop` state — it runs
  off the main actor; one that needs loop state is resolved at
  request time, as the tracked set is. A window untracked when
  the read began is read for its adoption too (`ArrivalReading`),
  and `track` takes that reading in place of its own AX reads, so
  a Desktop switch's arrivals cost the main actor no AX call per
  window (`ArrivalAdoptionTests`); the hidden refusal, the
  observer registration and every verdict stay on the main
  actor. A window the read did not cover is read the way the
  synchronous reconcile reads it.
  `ReconcileOffMainTests`, `ReconcileOffMainDebtTests`,
  `ReconcileOffMainRecheckTests` and `ReconcileSnapshotTests`
  hold the behaviour. **A list read, off the main actor or on it,
  takes each listed window's layer through
  `FloatDetection.layerReader`, never a public window-list read** —
  the instance of os-private-apis-windowserver.md's WindowServer-read rule
  (#2531, `ListLayerReadSeamTests`). **`track` prefers the
  window's level, `EventLoop.readLevel`, over the public
  snapshot's layer, and takes no verdict on a raised window that
  snapshot does not list yet** — AX lists a window being ordered
  in first, and its nil layer, read as 0, tiled a raised launcher
  (#3443); the retrack judges it with its alpha and bounds read,
  and adoption returns the id's retry, since the launcher is one
  reused window (`ArrivalAdoptionTests` ▸ `raisedArrivalWaits`,
  `adoptionReturnsTheRetry`, `ListLayerReadSeamTests` ▸
  `trackPrefersTheLevel`). A fixture pins `readLevel` and the
  list read's `readLayers` to one answer: both read the same
  level in production, and a split reads as a changed layer.
