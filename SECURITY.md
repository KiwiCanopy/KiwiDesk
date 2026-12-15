# Security Policy

## Reporting a Vulnerability

Please **do not** open a public issue for security problems.

Instead, use GitHub's private vulnerability reporting
("Security" tab → "Report a vulnerability") on this
repository. You will get an acknowledgement within a few days.

Please include reproduction steps, the affected version or
commit, and your macOS version.

## Supported Versions

During the beta, only the latest `main` is supported. Fixes
land there first.

## Scope & Design Notes

Facts that matter when assessing KiwiDesk's attack surface:

- KiwiDesk runs entirely in **user-space** and never asks you
  to disable System Integrity Protection.
- The only required permission is **Accessibility** (to move
  and resize windows), which macOS 27.3 and later grants under
  **System & App Protection Override**. KiwiDesk never requests Input
  Monitoring; global hotkeys use the Carbon API. Its one
  keyboard event tap runs on Accessibility alone and notes
  when a key was last pressed, never which one; a sided
  shortcut, a modifier tap or a key sequence, once bound, is
  matched in that tap, which then may swallow a key it answers.
- The **IPC socket**
  (`~/Library/Application Support/KiwiDesk/KiwiDesk.sock`;
  `~/.config/KiwiDesk/` before 3.2) is a
  UNIX domain socket in the user's home directory, reachable
  only by processes of the same user. Anything reachable over
  it can rearrange windows and read window titles — the same
  power any process of your user already has via init.lua.
- **init.lua runs with full Lua stdlib** (including
  `os.execute`) because it is the user's own configuration,
  equivalent to a shell profile. The 500 ms watchdog stops a
  runaway Lua loop, not a call blocked outside Lua (a pipe
  read, a hung volume) and not a malicious config — do not
  paste configs you do not understand.
- Private macOS APIs (SkyLight) are resolved at runtime; tiling
  falls back to the public Accessibility API when one is
  unavailable, and a feature only a private API offers switches
  off instead.
