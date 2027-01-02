import AppKit
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The commands on a Scrolling row's shared columns (#4619). A row is
/// written `"1 23 4"`: each digit a window, each group a column.
@Suite("Shared columns through commands (#4619)", .serialized)
@MainActor
struct ScrollColumnCommandTests {
    private let core = makeTestCore(
        configDirectory: testTemporaryDirectory.appendingPathComponent(
            "kiwidesk-tests-\(UUID().uuidString)"
        )
    )

    private func id(_ raw: Int) -> WindowID { WindowID(UInt32(raw)) }

    private func create(_ raw: Int, floating: Bool = false) {
        let window = ManagedWindow(
            id: id(raw),
            pid: pid_t(900_000 + raw),
            appName: "App\(raw)",
            isFloating: floating
        )
        core.stageArrival(for: window)
        core.state.apply(.windowCreated(window))
    }

    private func desk(_ row: String, focus: Int) -> SpaceID {
        let groups = row.split(separator: " ").map { group in
            group.map { id(Int(String($0))!) }
        }
        for window in groups.joined() { create(Int(window.raw)) }
        let space = core.state.workspaces.space(of: id(1))!
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("scrolling")]
        )
        core.state.workspaces.withSpace(space) {
            $0.windows = Array(groups.joined())
            for group in groups where group.count > 1 {
                let label = ColumnID()
                for id in group { $0.sharedColumns[id] = label }
            }
        }
        core.state.workspaces.focus(id(focus), in: space)
        return space
    }

    /// A fixed screen whose minimums leave every press below room.
    private func roomyScreen() {
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.execute("set_min_window_size", args: [.number(60)])
    }

    private func row(_ space: SpaceID) -> String {
        core.scrollColumns(of: core.state.workspaces[space]!)
            .map { $0.map { "\($0.raw)" }.joined() }
            .joined(separator: " ")
    }

    private func run(_ command: String, _ args: JSONValue...) -> Bool {
        core.execute(command, args: args).isSuccess
    }

    @Test("Focus goes column to column along the row, inside one across")
    func focus() {
        let space = desk("1 23 4", focus: 1)
        core.execute("set_focus_wrap", args: [.string("off")])
        for (direction, landing) in [
            ("right", [2, 3]), ("down", [3]), ("up", [2]),
            ("right", [4]), ("left", [2, 3]), ("left", [1]),
        ] {
            #expect(run("focus", .string(direction)))
            let focused = core.state.workspaces[space]?.focused
            #expect(
                landing.map { id($0) }.contains(focused),
                "\(direction) landed on \(String(describing: focused))"
            )
        }
    }

    @Test("Across the row, no press reaches another column")
    func noDiagonal() {
        let space = desk("1 23 4", focus: 1)
        core.execute("set_focus_wrap", args: [.string("off")])
        #expect(!run("focus", .string("down")))
        #expect(core.state.workspaces[space]?.focused == id(1))
        core.state.workspaces.focus(id(3), in: space)
        #expect(!run("focus", .string("down")))
        #expect(core.state.workspaces[space]?.focused == id(3))
    }

    @Test("A swap trades places and every column keeps its size")
    func swap() {
        let space = desk("1 23 4", focus: 2)
        core.execute("set_focus_wrap", args: [.string("off")])
        #expect(run("swap", .string("down")))
        #expect(row(space) == "1 32 4")
        #expect(run("swap", .string("right")))
        #expect(row(space) == "1 34 2")
    }

    @Test("A swap round the row's end moves a lone window there")
    func swapWraps() {
        let space = desk("1 23 4", focus: 4)
        core.execute("set_focus_wrap", args: [.string("this_screen")])
        #expect(run("swap", .string("right")))
        #expect(row(space) == "4 1 23")
    }

    @Test("move_to_track shares a column, then leaves it")
    func moveToTrack() {
        let space = desk("1 2 3", focus: 2)
        #expect(run("move_to_track", .string("next")))
        #expect(row(space) == "1 32")
        #expect(run("move_to_track", .string("next")))
        #expect(row(space) == "1 3 2")
        #expect(!run("move_to_track", .string("next")))
        #expect(row(space) == "1 3 2")
    }

    @Test("track.swap moves the whole column, with sharing off too")
    func trackSwap() {
        let space = desk("1 23 4", focus: 3)
        #expect(run("track.swap", .string("prev")))
        #expect(row(space) == "23 1 4")
        #expect(!run("track.swap", .string("prev")))
        core.execute("scroll.set_shared_tracks", args: [.bool(false)])
        #expect(run("track.swap", .string("next")))
        #expect(row(space) == "2 1 3 4")
    }

    @Test("Switched off, windows that shared get their own, in order")
    func switchedOff() {
        let space = desk("1 23 4", focus: 2)
        #expect(run("scroll.set_shared_tracks", .bool(false)))
        #expect(row(space) == "1 2 3 4")
        #expect(!run("move_to_track", .string("next")))
        #expect(row(space) == "1 2 3 4")
        #expect(run("scroll.set_shared_tracks", .bool(true)))
        #expect(row(space) == "1 2 3 4")
    }

    @Test("A Space's own setting ends its columns alone")
    func switchedOffHere() {
        let space = desk("1 23 4", focus: 2)
        #expect(
            run(
                "scroll.set_shared_tracks_override",
                .string("other"),
                .bool(false)
            )
        )
        #expect(row(space) == "1 23 4")
        #expect(
            run(
                "scroll.set_shared_tracks_override",
                .string(space.raw),
                .bool(false)
            )
        )
        #expect(row(space) == "1 2 3 4")
    }

    @Test("An undo never brings a column back once the setting is off")
    func undoAfterOff() {
        let space = desk("1 23 4", focus: 1)
        #expect(run("swap", .string("right")))
        core.execute("scroll.set_shared_tracks", args: [.bool(false)])
        #expect(!core.layoutHistory.history.holdsColumns(space))
        core.execute("undo_layout")
        #expect(
            core.state.workspaces[space]?.sharedColumns.isEmpty == true
        )
    }

    @Test("An undo step open at the switch loses its columns too")
    func openStepAfterOff() {
        let space = desk("1 23 4", focus: 1)
        core.recordingLayoutStep("test") {
            let open = core.layoutHistory.pending?.before[space]
            #expect(open?.sharedColumns.isEmpty == false)
            core.execute("scroll.set_shared_tracks", args: [.bool(false)])
            let after = core.layoutHistory.pending?.before[space]
            #expect(after?.sharedColumns.isEmpty == true)
        }
    }

    @Test("get_state lists each shared column's windows")
    func stateRecord() {
        _ = desk("1 23 4", focus: 1)
        guard case .object(let root)? = core.execute("get_state").data,
            case .array(let spaces)? = root["spaces"]
        else {
            Issue.record("unexpected get_state shape")
            return
        }
        let columns = spaces.compactMap { space -> JSONValue? in
            guard case .object(let record) = space else { return nil }
            return record["shared_columns"]
        }
        #expect(columns == [.array([.array([.number(2), .number(3)])])])
    }

    @Test("A new window gets a column of its own, or joins the focused")
    func arrivals() {
        let space = desk("1 23 4", focus: 2)
        create(5)
        #expect(row(space) == "1 23 5 4")
        #expect(run("scroll.set_new_window", .string("focused_track")))
        core.state.workspaces.focus(id(2), in: space)
        create(6)
        #expect(row(space) == "1 263 5 4")
        core.execute("scroll.set_shared_tracks", args: [.bool(false)])
        core.state.workspaces.focus(id(2), in: space)
        create(7)
        #expect(row(space) == "1 2 7 6 3 5 4")
    }

    @Test("A floating arrival joins no column")
    func floatingArrival() {
        let space = desk("1 23 4", focus: 2)
        #expect(run("scroll.set_new_window", .string("focused_track")))
        create(5, floating: true)
        #expect(
            core.state.workspaces[space]?.sharedColumns[id(5)] == nil
        )
        #expect(row(space) == "1 23 4")
    }

    @Test("move_to_window joins a column or stands beside it")
    func moveToWindow() {
        let space = desk("1 23 4", focus: 1)
        #expect(run("move_to_window", .number(3), .string("join_before")))
        #expect(row(space) == "213 4")
        #expect(run("move_to_window", .number(3), .string("after")))
        #expect(row(space) == "23 1 4")
        core.execute("scroll.set_shared_tracks", args: [.bool(false)])
        #expect(!run("move_to_window", .number(4), .string("join_after")))
        #expect(row(space) == "2 3 1 4")
    }

    @Test("Joining is refused in a layout without columns")
    func joinElsewhere() {
        let space = desk("1 2 3", focus: 1)
        core.execute(
            "set_mode",
            args: [.string(space.raw), .string("bsp")]
        )
        #expect(!run("move_to_window", .number(3), .string("join_after")))
        #expect(
            core.state.workspaces[space]?.windows
                == [1, 2, 3].map { id($0) }
        )
    }

    @Test(
        "resize across the row changes a shared window's part alone",
        .enabled(if: NSScreen.main != nil)
    )
    func resize() {
        roomyScreen()
        let space = desk("1 23 4", focus: 2)
        let slot = core.tiler.settings.scrolling.slotSize
        #expect(run("resize", .string("y"), .number(40)))
        #expect(
            (core.state.workspaces[space]?.stackWeights[id(2)] ?? 1) > 1
        )
        #expect(
            core.tiler.settings.resolvedScrolling(for: space).slotSize
                == slot
        )
    }

    @Test(
        "A Settings Save keeps shared columns; a reload ends them"
    )
    func reloadKeeps() {
        let space = desk("1 23 4", focus: 2)
        core.loadConfig(.keepingModesExcept([]))
        #expect(core.state.workspaces[space]?.mode == .scrolling)
        #expect(row(space) == "1 23 4")
        core.loadConfig()
        #expect(core.state.workspaces[space]?.sharedColumns.isEmpty == true)
    }

    @Test("focus_space_window walks every window of a shared column")
    func walk() {
        let space = desk("1 23 4", focus: 1)
        for landing in [2, 3, 4, 1] {
            #expect(run("focus_space_window", .string("next")))
            #expect(core.state.workspaces[space]?.focused == id(landing))
        }
    }

    @Test(
        "A full row refuses a shrink and keeps its stored size",
        .enabled(if: NSScreen.main != nil)
    )
    func stretchedShrink() {
        roomyScreen()
        let space = desk("1 2 3", focus: 2)
        core.execute("scroll.set_slot_size", args: [.string("20%")])
        core.execute("scroll.set_anchor", args: [.string("follow")])
        func stored() -> ScrollSize {
            core.tiler.settings.resolvedScrolling(
                for: core.state.workspaces[space]!,
                session: core.sessionRatios(of: space)
            ).slotSize
        }
        let before = stored()
        #expect(run("resize", .string("x"), .number(-40)))
        #expect(stored() == before)
        #expect(run("resize", .string("x"), .number(40)))
        #expect(stored() != before)
        core.execute("scroll.set_slot_size", args: [.string("20%")])
        core.execute("scroll.set_anchor", args: [.string("start")])
        let fixed = stored()
        #expect(run("resize", .string("x"), .number(-40)))
        #expect(stored() != fixed)
    }

    @Test("A drag across the row reads as a part of the column")
    func acrossRow() {
        let slot = CGRect(x: 0, y: 0, width: 400, height: 300)
        func across(_ width: CGFloat, _ height: CGFloat) -> CGFloat? {
            MouseResize.acrossRow(
                from: slot,
                to: CGRect(x: 0, y: 0, width: width, height: height),
                scrollVertical: false
            )
        }
        #expect(across(400, 360) == 60)
        #expect(across(420, 360) == 60)
        #expect(across(480, 360) == nil)
        #expect(across(400, 305) == nil)
    }
}
