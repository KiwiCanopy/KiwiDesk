import Foundation
import Testing

@testable import KiwiDeskCore

/// What runs after a command (#4003): a setter that moves no window
/// runs no layout pass, and a failed command leaves one log line
/// whichever door ran it.
@Suite("Command trailer and failure log (#4003)", .serialized)
@MainActor
struct CommandTrailerTests {
    private nonisolated static let quietCalls: [(String, [JSONValue])] = [
        ("enable_wake_restore", [.bool(false)]),
        ("set_wake_restore_delay", [.number(500)]),
        ("set_fallback_space", [.string("")]),
        ("set_mouse_resize", [.string("snap_back")]),
        (
            "set_new_window_placement_override",
            [.string("1"), .string("last")]
        ),
        ("stack.set_new_window_placement", [.string("last")]),
        ("bsp.set_new_window_placement", [.string("last")]),
        ("scroll.set_new_window_placement", [.string("last")]),
        ("grid.set_new_window_placement", [.string("last")]),
        ("monocle.set_new_window_placement", [.string("last")]),
        ("track.set_new_window", [.string("own_track")]),
        ("track.set_new_window_position", [.string("last")]),
        ("maximize.set_follow_focus", [.bool(true)]),
        ("animations.set_on_scrolling", [.bool(false)]),
        ("animations.set_on_window_resize", [.bool(false)]),
        ("animations.set_on_window_swap", [.bool(false)]),
        ("animations.set_on_relayout", [.bool(false)]),
        ("animations.set_on_state_change", [.bool(false)]),
        ("animations.set_duration", [.number(200)]),
        ("animations.set_size_rate", [.number(60)]),
        ("mouse.set_follows_focus", [.bool(true)]),
        ("mouse.set_hover_focus", [.bool(true)]),
        ("mouse.set_hover_focus_delay", [.number(80)]),
        ("drag.set_liquid_glass", [.bool(false)]),
        ("drag.set_ghost_enabled", [.bool(true)]),
        ("drag.set_drop_zone_enabled", [.bool(false)]),
    ]

    @Test(
        "a setter that moves no window runs no pass",
        arguments: quietCalls
    )
    func noPass(command: String, args: [JSONValue]) {
        let core = makeTestCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        #expect(core.execute(command, args: args).isSuccess)
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
    }

    private nonisolated static let repaintCalls: [(String, [JSONValue])] = [
        ("set_space_icon", [.string("1"), .string("star")]),
        ("border.set_width", [.number(6)]),
        ("border.set_focused_color", [.string("#112233")]),
        ("sticky.set_mark", [.bool(false)]),
        ("sticky.set_color", [.string("#112233")]),
        ("sticky.set_liquid_glass", [.bool(false)]),
        ("sticky.set_desktop_reach", [.bool(false)]),
        ("floating.set_mark", [.bool(false)]),
        ("floating.set_color", [.string("#112233")]),
        ("pocket.set_color", [.string("#112233")]),
        ("tiling.set_off_hides_borders", [.bool(true)]),
        ("tiling.set_off_hides_bars", [.bool(true)]),
    ]

    /// A forced pass opens every plated window until it settles.
    @Test(
        "a setter that changes a look repaints with no pass (#4327)",
        arguments: repaintCalls
    )
    func repaintsWithoutAPass(command: String, args: [JSONValue]) {
        let core = makeTestCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let response = core.execute(command, args: args)
        #expect(response.isSuccess, "\(response.error ?? "")")
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld == 0)
        #expect(counts.barRenders > 0)
        #expect(counts.borderSyncs > 0)
    }

    @Test("fitting the gaps to the ring still runs its pass")
    func fitGapsRunsAPass() {
        let core = makeTestCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        #expect(core.execute("border.fit_gaps", args: []).isSuccess)
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld > 0)
    }

    /// The control: `maximize.*` splits between the two doors, so a
    /// prefix routed whole would drop this setter's pass (#4321).
    @Test("a setter that moves windows still runs its pass")
    func placementSetterRunsAPass() {
        let core = makeTestCore()
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        let response = core.execute(
            "maximize.set_share",
            args: [.string("width"), .number(0.5)]
        )
        #expect(response.isSuccess, "\(response.error ?? "")")
        let counts = meter.snapshot(reset: false).counts
        #expect(counts.retiles + counts.passesHeld > 0)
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
