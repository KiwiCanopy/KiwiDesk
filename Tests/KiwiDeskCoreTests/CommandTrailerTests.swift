import Foundation
import Testing

@testable import KiwiDeskCore

/// What runs after a command (#4003): a setter that moves no window
/// runs no layout pass, and a failed command leaves one log line
/// whichever door ran it.
@Suite("Command trailer and failure log (#4003)", .serialized)
@MainActor
struct CommandTrailerTests {
    @Test(
        "a setter that moves no window runs no pass",
        arguments: [
            ("enable_wake_restore", [JSONValue.bool(false)]),
            ("set_wake_restore_delay", [.number(500)]),
            ("set_fallback_space", [.string("")]),
        ]
    )
    func noPass(command: String, args: [JSONValue]) {
        let core = makeTestCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        #expect(core.execute(command, args: args).isSuccess)
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
    }

    @Test("a named fallback Space runs no pass either")
    func namedFallbackNoPass() throws {
        let core = makeTestCore()
        let space = try #require(core.state.workspaces.allSpaces.first)
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let response = core.execute(
            "set_fallback_space",
            args: [.string(space.id.raw.description)]
        )
        #expect(response.isSuccess)
        #expect(core.fallbackSpace == space.id)
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
    }

    @Test("a failed command from a GUI door logs once")
    func guiDoorLogs() {
        let core = makeTestCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        // A bar menu or Settings action discards the reply.
        core.execute("set_wake_restore_delay", args: [])
        let lines = logs.filter {
            $0.contains("set_wake_restore_delay")
        }
        #expect(lines == ["set_wake_restore_delay: expected milliseconds"])
    }

    @Test("a failed Lua call logs exactly one line")
    func luaLogsOnce() throws {
        let core = makeTestCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        core.loadConfig()
        let lua = try #require(core.lua)
        logs.removeAll()
        _ = lua.run("KiwiDesk.set_wake_restore_delay('soon')")
        let lines = logs.filter {
            $0.contains("set_wake_restore_delay")
        }
        let line = #"set_wake_restore_delay ["soon"]: expected milliseconds"#
        #expect(lines == [line])
    }

    @Test("a failed query logs nothing")
    func queryIsQuiet() {
        let core = makeTestCore()
        var logs: [String] = []
        core.onLog = { logs.append($0) }
        let response = core.execute("get_settings", args: [.number(7)])
        #expect(!response.isSuccess)
        #expect(!logs.contains { $0.hasPrefix("get_settings") })
    }
}
