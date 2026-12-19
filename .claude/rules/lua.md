---
paths:
  - "Sources/KiwiDeskCore/Lua/**"
---

# Lua VM bridge

Canonical for this subsystem (AGENTS.md §5 indexes it). When
editing the Lua bridge:

- The runaway-script watchdog is an instruction-count hook; it
  **cannot** interrupt blocking C calls (`system()`, pipe reads),
  which run zero VM instructions and freeze the main thread
  forever. Never add an API that blocks in C on the main thread —
  external commands go through `ExecLauncher`.
- Lua registry refs (`luaL_ref`) are VM-specific and their slots
  are reused. Never deliver a ref into a different interpreter than
  minted it — capture the owning `LuaInterpreter` weakly, as
  `KiwiCore+ExecAPI` does, so a pending callback never keeps a
  reloaded-away VM alive (`ExecTests` ▸
  `reloadDropsPendingCallbacks`).
- A function registered into Lua refuses through the shared path,
  which returns `nil, message` (#3830): `KiwiCore.refusal` in a
  hand-registered closure, `.refused` only in the dispatcher's
  loop. Never log a refusal and return nothing. A refusal decided
  in a callee returns its message up to the closure rather than
  logging there, as `KeybindingManager.switchLayer` does
  (`LuaRefusalPathTests` ▸ `bodiesReachThePath`, which cannot see
  a callee). A callee with a further way to end returns a typed
  result its caller switches over exhaustively, as
  `ExecLauncher.Outcome` (#4074, `ExecTestsDedup` ▸
  `failedStartIsRefused`). Where a success returns a value, a no-op
  the caller asked for returns a distinct non-nil one, never a bare
  `nil` (`ExecTestsDedup` ▸ `luaExecDedupsByDefault`).
