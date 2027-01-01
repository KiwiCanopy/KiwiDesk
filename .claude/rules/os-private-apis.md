---
paths:
  - "Sources/KiwiDeskCore/OS/**"
  - "**/SkyLight*.swift"
  # Not an AX rule: this one file holds the sanctioned
  # `@_silgen_name`, so the carve-out below has to arrive with the
  # rule it excepts. `accessibility.md` is silent on it, so a
  # reviewer loading only that file would see neither. Pinned to
  # the file, not `AX/**`, which would tell every AX editor that
  # private window-server rules bind their file. `InstructionPinTests`
  # fails if the pin stops resolving.
  - "Sources/KiwiDeskCore/AX/AXHelper.swift"
  # The one private AppKit method KiwiDesk answers (#2569): its
  # home sits in Bar/, so the bullet below must arrive there.
  - "Sources/KiwiDeskCore/Bar/GlassActiveAppearance.swift"
  # The desktop's hand-over drives SkyLight from here (#3848).
  - "Sources/KiwiDeskCore/Commands/DesktopKeyHandOver.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopKeyReturn.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopYield.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+DesktopKey.swift"
  # The switch picks the bridge or the key press here (#3931).
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach.swift"
  # The Screen Recording check ahead of a capture (#4528).
  - "Sources/KiwiDeskCore/Permissions/ScreenCaptureAccess.swift"
  - "Sources/KiwiDeskCore/Permissions/PicturePermission.swift"
  - "Sources/KiwiDeskCore/Appearance/WallpaperPicture.swift"
---

# OS layer — private SkyLight/CGS APIs

Canonical for this subsystem (AGENTS.md §5 indexes it). This
file holds the rules that bind every private path and the index of
its siblings below.

## Which file owns this door

Read the sibling before you add or change a door of its kind. A
sibling loads only for a file its `paths:` match. A new file may
match none, or only some of those that bind it, and so may an
existing file that starts doing what a sibling governs. Find every
row its doors fall under, and add the file to each sibling's
`paths:` that misses it in the same change.

| File | Read it before you touch |
|---|---|
| [bridge](os-private-apis-bridge.md) | `WMBridge`: an operation, its availability, what a performed one proves |
| [desktop-routes](os-private-apis-desktop-routes.md) | a Desktop switch or a window's move to another Desktop: the bridge, macOS's own shortcut, a posted key press, the app assignment |
| [desktop-store](os-private-apis-desktop-store.md) | a key stamped on a Desktop, or an identity that must survive a replug |
| [desktop-reads](os-private-apis-desktop-reads.md) | which Desktop hosts a window, the per-Desktop census, the Space topology |
| [windowserver](os-private-apis-windowserver.md) | a public window-list read, a window's level or visibility, SkyLight order or move, the event port |
| [key-handover](os-private-apis-key-handover.md) | giving the desktop the key and giving it back |
| [arrangement](os-private-apis-arrangement.md) | writing macOS's Displays arrangement |

## Every private path

- Resolve private SkyLight/CGS symbols at runtime via `dlsym`
  (`SkyLight.swift`). **Never** link them with `@_silgen_name` — a
  linked symbol that disappears in a macOS update crashes the app
  at launch; a failed `dlsym` lookup returns nil and falls back.
- One symbol is exempt, and the exemption does not generalise:
  `_AXUIElementGetWindow`, linked with `@_silgen_name` in
  `AX/AXHelper.swift`. It is a stable Accessibility symbol, not
  SkyLight/CGS — the crash argument above is about the private
  window-server surface, which churns across releases. Do not read
  it as licence for a second linked symbol, and do not "fix" this
  one to `dlsym`.
- An AX message in `OS/` (`WindowControl`'s writes) runs inside
  `WorkMeter.shared.ax { … }` like every other in Core — the
  argument is [accessibility.md](accessibility.md)'s, and
  `WorkMeterAXSeamTests` reds a bare call (#1508).
- **Every** private fast path must have a public-API fallback
  (`AXUIElement`). No fallback = not acceptable — with one
  carve-out, which is not a loophole: where macOS exposes a
  capability ONLY through the private surface, there is no
  fallback to write, and the code **refuses** rather than
  synthesizing a substitute (a Desktop move refuses when
  `canMoveToDesktops` is false). Absent is allowed; faked is not.
  The ruled exceptions are in
  [os-private-apis-desktop-routes.md](os-private-apis-desktop-routes.md):
  the Desktop switch's press of
  macOS's own shortcut (#3931) and the move of an app's one window
  (#3943); a further one is a ruling of its own.
  `docs/design-decisions.md` ▸ *The
  window-management bridge is not a SIP escape hatch* argues
  which private surfaces may be adopted at all.
- Never disable SIP, and never ask the user to.
- **Another app's window cannot be transformed or faded from
  here, and is captured for the Space overview alone** (measured
  2026-09-16 for #1391): `SLSSetWindowTransform` and
  `SLSSetWindowAlpha` on a foreign window perform and apply
  nothing — #884's performed-not-applied shape — and its live
  pixels need Screen Recording. Read them (#4528) only through the
  public ScreenCaptureKit in its one home
  (`ScreenCaptureSeamTests`), and only behind `WindowPictures.want`,
  the wallpaper's window included (`KiwiCore.wallpaperWindow(on:)`),
  which asks `ScreenCaptureAccess` ahead of any capture call, since
  the first may make macOS prompt (`WindowPicturesTests` ▸
  `deniedCallsNothing`). Ask for the permission only through
  `KiwiCore.openPicturePermission()` (`ScreenCaptureSeamTests` ▸
  `oneAsker`). The overview opens a wallpaper's file only past
  `WallpaperMachineCopies.readable`, since another file can make macOS
  ask for a folder (`WallpaperPictureTests` ▸ `readable`). A further
  reader of another app's pixels is a ruling of its own. A
  feature that animates a real window's pixels starts from that, not
  a re-probe.
- **A SkyLight C-symbol write is verified the WMBridge way too:
  by a live re-query a no-op would fail** — `BorderPanelMoveLiveTests`
  for the move, `BorderStackingTests` ▸ `reorderMovesTheRing` for
  the order — never by its status, which means nothing, and never
  by a device check a no-op passes as well. #1925's re-stack was
  "device-checked" and moved nothing, because a ring that never
  moves still starts out behind its window.
- **A private AppKit method KiwiDesk answers is spelled once, as a
  `privateSelector`, added at runtime to the panels its home lists,
  never to `NSPanel` itself** — the glass's key-window look, on
  the panel classes `GlassActiveAppearance.classes` lists, where
  an `ActiveGlassPanel` answers its own `wearsActiveLook` on every
  ask (measured on macOS 27, 2026-10-23/24;
  `GlassActiveAppearanceTests`). Its fallback is that a macOS
  no longer asking leaves the added method uncalled, so the glass
  draws as it would anyway; it owes a `self_test` row like a
  symbol (`PrivatePathCensusTests` reads the spelling).
- **Every private path is a `self_test` row (#1889).** A new
  `dlsym` symbol is a `PrivateSymbol`, its name spelled once at
  the lookup, and owes a row in the `selfTestProbes` of the home
  that resolves it, named and judged by that `PrivateSymbol` —
  never looked up again, and the function pointer stays as
  private as it was (`PrivatePathCensusTests` ▸
  `catalogMatchesTheSource`, `nameIsSpelledOnce`). A new bridge
  operation is a `WMBridge.Operation` case, which `make` takes
  and the probes enumerate.
  - A READ is called and judged against a second reader where
    one exists (`works`), since performed is not applied; where
    none does it reports `answered`, liveness only, and its row
    says so in a comment.
  - A WRITE — or a read whose call would take something
    KiwiDesk needs — is looked up and never called, so the
    default run touches no window, Desktop or setting. Which
    paths the run calls is a pinned roster, so a reclassified
    write reds: the C ones in `PrivatePathCensusTests` ▸
    `cReadRosterIsPinned`, the bridge's in
    `PrivatePathSelfTestTests` ▸ `readRosterIsPinned`, and a
    bridge write dispatched from inside a read's verification in
    `PrivatePathSelfTestTests` ▸ `writesAreNeverDispatched`.
  - A row reads a topology fact (the active Space, the Spaces)
    straight from `NativeSpaces` only when it checks that symbol;
    any other row takes it through `PrivatePathContext`, which
    `KiwiCore+SelfTest` fills from the core's topology, so a test
    pins it on the context (#4171, `SpaceReadSeamGuardTests` ▸
    `osReadsHaveRuledHomes`).
