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
        ("set_new_space_mode", [.string("stack")]),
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
        ("monocle.set_orientation", [.string("vertical")]),
        (
            "monocle.set_orientation_override",
            [.string("1"), .string("vertical")]
        ),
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
        ("monocle.set_app_bar_title_cap", [.number(30)]),
        ("scroll.set_app_bar_title_cap", [.number(30)]),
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

    /// A prefix takes in every verb added under it, so each look verb
    /// is named here: one that moves a window belongs in `repaints`'
    /// false arm. The bars and the shelf need no name, since the
    /// reservation compare judges them.
    @Test("every look setter that skips the pass is named (#4327)")
    func repaintedLooks() {
        let looks = APIReference.dispatchable.filter { command in
            KiwiCore.repaints(command)
                && !["app_bar.", "space_bar.", "kiwishelf."]
                    .contains(where: command.hasPrefix)
        }
        let layoutBars = ["monocle", "scroll"].flatMap { layout in
            [
                "visibility", "active_indicator", "title_cap",
                "group_adjacent_windows",
            ].map { "\(layout).set_app_bar_\($0)" }
        }
        #expect(
            Set(looks)
                == Set(
                    [
                        "set_space_icon",
                        "border.set_enabled", "border.set_width",
                        "border.set_focused_color",
                        "border.set_unfocused_enabled",
                        "border.set_unfocused_color",
                        "border.set_corner_style", "border.set_glow",
                        "border.set_glow_size", "border.set_sheen",
                        "border.set_draw_order",
                        "sticky.set_mark", "sticky.set_color",
                        "sticky.set_desktop_reach",
                        "sticky.set_liquid_glass",
                        "floating.set_mark", "floating.set_color",
                        "pocket.set_color", "pocket.toggle_list",
                        "tiling.set_off_hides_borders",
                        "tiling.set_off_hides_bars",
                    ] + layoutBars
                )
        )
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
