---
paths:
  - "Sources/KiwiDeskCore/Events/EventLoop+ShadowWindows*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+WindowTraits*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Reconcile.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tracking*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+ListedWindows*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+Tabs*.swift"
  - "Sources/KiwiDeskCore/Events/EventLoop+WindowPolicy*.swift"
---

# Shadow windows

Part of [accessibility.md](accessibility.md), which holds the
family's shared rules and its index.

- **A shadow window never becomes a tile (#1785).** A window
  with no title-bar button and no AX child beside a buttoned
  window of its own process (Orion's "Orion Preview") is refused
  at `track`, whatever its subrole reads — its own title element
  counting as no child, since NoMachine's twin lists nothing else
  (#2346, `ShadowRuleTests` ▸ `titleChildIsNoContent`,
  `WindowFactsSeamTests` ▸ `traitsTakeTheFold`). Six
  obligations. **Ask the verdict of every window `track`
  offers, in ONE batched round trip** (`AXHelper.windowTraits`,
  the four buttons, the children, the title element and the
  frame in one call): the twin read `AXUnknown`
  as often as `AXStandardWindow` (device, 2026-09-30), and a
  subrole gate let it in as a float; only a shell reads its
  siblings, since `track` runs inside the boot scan's budget,
  and a sibling's children are read, never consulted. **A lone
  shell waits `ShadowWindows.hostWait` for a host only while its
  process shows no tracked window** — a fresh Orion listed the
  twin over a second before the real window (device,
  2026-09-30) — and tiles at once beside a tracked window of its
  app, so a decoration-less app's next window pays nothing, save
  beside a sibling in a fullscreen transition (#2935, the
  fullscreen arm in
  [accessibility-removals.md](accessibility-removals.md)), where it is asked again next pass; the
  launch-time wait is `docs/accepted-limitations.md`'s row.
  **A tracked window that reads as a shell beside a buttoned
  sibling is handed back at the reconcile that lists it**
  (`retireShadows`, one round trip per tracked listed window,
  none for a pass listing one window, and a queued boot step
  whose budget runs out between its reads deferred and completed
  after the pass, #803's shape), as a HIDE and never a close: no
  close-return raise and no closed-return mark for a window
  nobody closed. **A read that fails takes no verdict back**: a
  known shadow stays one, and only readings with no verdict
  between them count toward the wait — a twin whose element died
  mid-read was tracked for a third of a second that way (device,
  2026-09-30). **A record dies with its host**, pruned at that
  same door, so a window judged a shadow beside a sibling that
  then closed is asked again. `ShadowWindows.judged` outlives that
  prune on purpose, for a twin whose host is on another Desktop:
  end it with every verdict that makes the window one, or a
  Desktop move takes it along uncounted (#3943,
  `DesktopAppMoveTests`). **A shadow is never a tab**: the
  re-key's `appeared` skips what the rule holds, or a carrier
  vanishing at the twin's frame is re-keyed onto it
  (`ShadowRuleTests`, `ShadowWindowTests`,
  `ShadowWindowReconcileTests`, `ShadowWindowFocusTests`,
  `ProcessIdentitySeamTests` ▸ `trackAsksTheVerdict`,
  `reconcileReasksAfterTheSweep`, `tabRekeySkipsShadows`). What a
  focus report naming a shadow does is
  [input-and-animation-focus-reports.md](input-and-animation-focus-reports.md)'s.
