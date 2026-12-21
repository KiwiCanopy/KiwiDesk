---
paths:
  - "Sources/KiwiDesk/CLI*.swift"
  - "Sources/KiwiDesk/MCP/**"
  - "Sources/KiwiDesk/Settings/Components/Common/AppIconCache*.swift"
  - "Sources/KiwiDesk/Settings/Components/Looks/**"
---

# GUI: the CLI's local verbs

Part of [gui.md](gui.md), which holds the
family's shared rules and its index.

## The CLI's local verbs (#1685)

**A verb the CLI answers without the app joins `CLIRoute` and
owes no API record** — a record is for a command the socket or
Lua dispatches (core-boundaries.md). `runCLI` switches on the
route and shell completion reads it, so a local verb is never an
`if` ahead of that switch, and it never takes a spelling a socket
command has, save the ruled `help` (`CLIRouteTests`,
`CLIHelpSeamTests`).

**A CLI path that outlives its reader ignores SIGPIPE at an
entry no test calls, and writes only with a throwing write**
(#2852, #2870). The disposition is process-wide and the test
targets share one process, so an ignore in a function a suite
drives — `runCLI`, `CLIEventStream.subscribe` — would hold for the
rest of the run and blind every guard that needs a real SIGPIPE;
the ignores sit in `CLIWatch.run`, `MCPServer.run` and
`runSocketCommand`'s subscribe branch (`CLIBrokenPipeTests`). Once
SIGPIPE is ignored a non-throwing `FileHandle.write(_:)` to a
closed pipe raises an exception instead, so such a path writes
with `write(contentsOf:)`. A socket the CLI opens fails a send to
a gone app through `SocketClient`'s `SO_NOSIGPIPE`
(`SocketClientBrokenPipeTests`).

**`preview` renders the look tile's `LookPlate` headless**
(#1740): keep that view and what it draws free of `NSApp`, an
environment object and a live model, or the gallery's previews
stop (`CLIPreviewTests`). Its App Bar art reads `AppIconCache`
and `AppFont`, which therefore stay free of the same. Its verb, usage line and PNG size are
read by the KiwiDesk-Looks CI, so a change there moves that repo
in step (`CLIPreviewContractTests`).

**`look-schema`'s verb, usage line and output keys are read by
the KiwiDesk-Looks schema sync** (#3892): it probes the usage
line to tell a build that has the verb and merges the output into
its `schema/keys.json`, so a change to the verb, a top-level key
or a rule's spelling moves that repo in step
(`LookSchemaContractTests`). Derive each style rule from the
constant its setter clamps or parses with, never a literal
(`LookSchemaTests`).
