---
paths:
  - "Sources/KiwiDeskCore/OS/DesktopKeyPress*.swift"
  - "Sources/KiwiDeskCore/OS/KeyPoster.swift"
  - "Sources/KiwiDeskCore/OS/PasteKeyPress.swift"
  - "Sources/KiwiDeskCore/OS/AppDesktopMove*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+SymbolicHotkey*.swift"
  - "Sources/KiwiDeskCore/OS/SkyLight+ProcessAssign*.swift"
  - "Sources/KiwiDeskCore/OS/WMBridge+Desktops*.swift"
  - "Sources/KiwiDeskCore/App/KiwiCore+Accessors*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+AwayMoveVerdict*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopSwitch*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+LaunchReach*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopMove*.swift"
  - "Sources/KiwiDeskCore/Commands/KiwiCore+DesktopCommands*.swift"
  - "Sources/KiwiDeskCore/Profiles/DesktopMemory*.swift"
---

# Switching a Desktop and moving a window to one

Part of [os-private-apis.md](os-private-apis.md), which holds the
family's shared rules and its index.

- **Where the bridge refuses a switch, press macOS's own "Switch
  to Desktop N" through the one `DesktopKeyPress`, never a key of
  your own (#3931, owner 2026-12-15).** Ask `canSwitchDesktops`
  before a switch, `canMoveToDesktops` before a window move, and
  `canDriveDesktops` before a carry or a stamp: the last is
  the bridge alone. Pick the route by
  `canDriveDesktops`, never by what `setCurrentSpace` returns: an
  async operation macOS refused still reports that it performed
  (`DesktopKeySwitchTests` ▸ `deafBridgeIsNotAsked`). On the key
  route hide no origin, owe no Desktop cue (`DesktopKeySwitchTests`
  ▸ `owesNoCue`), and give anything timed on the switch
  `DesktopKeyPress.settle`, since macOS slides first. Send one press
  at a time: macOS drops a switch pressed before the last one arrived
  (`DesktopKeyPressTests` ▸ `laterPressIsHeld`). Turn off only
  a shortcut KiwiDesk turned on, land every press at a stop
  (`DesktopKeyPressTests` ▸ `coreStopRestores`), and record the
  shortcut as owed BEFORE turning it on, clearing it only on a
  turn-off macOS took: macOS keeps a shortcut on past the death of
  the process that turned it on (measured 2026-12-15, macOS 27.3;
  `DesktopKeyPressTests` ▸ `paysAKilledRun`,
  `DesktopKeyPressSeamTests` ▸ `startPays`). Mark a
  posted event with `KeyPoster.eventTag`, which the keyboard
  tap passes untouched (`DesktopKeyPressTests` ▸
  `tapLetsThePressThrough`). Construct the press in `DesktopMemory`
  alone and set a symbolic hotkey nowhere else
  (`DesktopKeyPressSeamTests` ▸ `onePressOneSetter`). Keep the press
  pinned unavailable in both `makeTestCore` twins: a live one
  switches the developer's Desktop.
- **Post a key only through `KeyPoster`, at the session, from the
  Desktop press and the paste alone (#4522;
  `DesktopKeyPressSeamTests` ▸ `twoPressAKey`).**
  Every key event replaces the modifier state with its own flags, so
  a key-up that still carries ⌃ leaves ⌃ down, and one with no flags
  drops a ⌥ the user holds. Give the key-up the hardware state's flags
  (`KeyPosterTests` ▸ `releasesToTheHand`), and compare again later
  for a key let go while the press was on its way (`lateRelease`).
  Never post at the HID level: that changes the hardware state too,
  and nothing is left that says what the user holds
  (`DesktopKeyPressSeamTests` ▸ `postsOnlyAKey`). It also resets the
  key-down age `secondsSinceUserPress` reads, so the press counts as
  the user's; a session press leaves both alone (measured 2026-12-31,
  macOS 27.3).
- **Where the bridge refuses a move, assign the app through the one
  `AppDesktopMove`, and only for an app's one window (#3943, owner
  2026-12-16).** `SLSProcessAssignToSpace` takes every window of the
  process (measured 2026-12-16, macOS 27.3), so ask
  `moveTakesOtherWindows` before `sendToDesktop` and refuse a busy
  app (`DesktopAppMoveTests` ▸ `secondWindowRefuses`; its callers
  are `DesktopAppMoveSeamTests`'s). Follow each
  assignment with one to Space 0, or the app's later windows open on
  the Desktop it was sent to (`DesktopAppMoveTests` ▸
  `movesAndReleases`). Never read its status as proof that a window
  moved (measured 2026-12-16). Never send KiwiDesk's own process,
  whose bars would go along (`DesktopAppMoveTests` ▸
  `strangersDoNotCount`). Keep it pinned unavailable in both `makeTestCore` twins.
- **The space-pointer write performs no transition (#1023).**
  `ManagedDisplaySetCurrentSpaceOperation` moves the pointer and
  composites the target's windows, but never hides the origin's
  — both Desktops render at once until a genuine gesture
  completes the swap, while EVERY pointer read
  (`SLSGetActiveSpace`, `SLSManagedDisplayGetCurrentSpace`, the
  managed-display plist) reports the switch landed within
  ~120 ms, so no re-query on this surface can see the difference
  (device-measured 2026-08-26, macOS 26.6.2, both displays, both
  a Dock-hidden and a bridge-hidden target). A switching caller
  therefore pairs an ACCEPTED set with
  `WMBridge.hideSpaces([origin])`, origin read from the same
  snapshot that resolved the target — set-then-hide measured as
  a complete switch — and the deferred pointer re-query verifies
  only that the set was not dropped (`DesktopCommandTests`,
  `DesktopSwitchGuardTests`).
  The bare C `SLSShowSpaces`/`SLSHideSpaces` are silent no-ops
  from a foreign process; the bridged operations are not.
- A bridge-driven Desktop switch reaches KiwiDesk through the
  SAME `NSWorkspace` notification a swipe does — observed on
  device 2026-08-25, `focus_desktop` producing the target
  Desktop's window census — but that notification fires on the
  POINTER moving, which can precede the moved window's
  composite, so its reconcile may run before the window is
  listable (device-traced 2026-08-26, the "ignored until
  minimized" report: the adoption heal then quiets the id as a
  permanent mismatch). A verb that moved a window somewhere
  hidden therefore owns its own bookkeeping either way: the
  no-follow `move_to_desktop` reaps the window it sent away,
  stamps the switch window so the removal reads as `vanished`,
  and stamps the move latch (`DesktopCommandTests`); the FOLLOW
  folds the departure eagerly — state AND the event loop's
  element registration, or every later reconcile treats the
  window as already known — and arms a reveal reap the heal's
  quieting cannot gate (`DesktopSwitchGuardTests`). The #1023
  bullet's deferred re-query stays a drop diagnostic that only
  logs.
