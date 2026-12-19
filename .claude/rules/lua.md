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
  logging there, as `KeybindingManager.switchLayer` does, and one
  with more than one way to end returns a typed result the closure
  switches over exhaustively, as `ExecLauncher.Outcome` is (#4074,
  `LuaRefusalPathTests` ▸ `bodiesReachThePath`, which cannot see
  a callee). A no-op the caller asked for is no refusal: return a
  distinct non-nil value, never a bare `nil` (`ExecTestsDedup` ▸
  `luaExecDedupsByDefault`).
