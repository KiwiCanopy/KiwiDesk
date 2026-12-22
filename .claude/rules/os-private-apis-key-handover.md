---
paths:
  - "Sources/KiwiDeskCore/Commands/DesktopKeyHandOver*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopKeyReturn*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopYield*.swift"
  - "Sources/KiwiDeskCore/AX/AXHelper+DesktopKey*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+DesktopKey*.swift"
---

# The desktop's key window

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

- **The desktop takes the key through `DesktopKeyHandOver` alone
  (#3848).** Its event records have an undocumented layout and their
  status proves nothing, so re-read which window holds the key. A key
  that did not land falls back to activating Finder
  (`DesktopKeyHandOverTests` ▸ `fallsBack`); a missing symbol goes
  there at once, its log line naming the piece. Only the desktop's own
  name is a landing: an app that names nothing has let go without
  taking it (`nothingIsNoLanding`), and one that did not answer proves
  nothing, so with Finder in front it activates nothing either, which
  could key a hidden window (`DesktopKeyHandOverTests` ▸
  `silenceIsNoLanding`). Keep the answers apart in
  `AXHelper.desktopKey`.
  Post the release of Finder's own key window only where Finder has
  one, and follow it with a take, or Finder is left with no key
  window; a window that took the key in the gap keeps it, and a newer
  hand-over answers for what the one it replaced already did
  (`DesktopKeyHandOverTests` ▸ `releaseComesFirst`, `movedOnInTheGap`,
  `clickedInTheGap`, `replacedInTheGap`, `replacedThenLeft`,
  `replacedBehindTheSwitch`). End the debt (`owed`) only where a window
  took the key or the give-back ran, since the hand-over's own restore
  reads it (`DesktopYieldEchoTests` ▸ `goneWindowKeepsTheDebt`).
  **Give the key back to the window it came from once another app is
  in front**, through `returnDesktopKey(leftFor:)`, or ⌘Tab to Finder
  ends on the desktop. Use the public AXMain write: no event record
  undoes the take (macOS 27.2, 2026-12-12). Both writers of Finder's
  key window stay on `DesktopKeyHandOver`, each waiting for the one it
  finds running, since a give-back beside a hand-over keys the hidden
  window; never write while Finder is in front, nor once its key moved
  to another window or Finder did not answer (`DesktopKeyReturnTests`
  ▸ `waitsForTheHandOver`, `newerHandOverStops`,
  `appInFrontKeepsTheDesktop`, `pickedWindowKeepsTheKey`,
  `silenceKeepsTheDebt`; `DesktopYieldSeamTests` ▸ `giveBackIsWired`).
