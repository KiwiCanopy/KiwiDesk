import Foundation
import Testing

@testable import KiwiDeskCore

/// `move_to_space_and_follow_lineup` (#4472): one switch files the
/// window and shows a lineup holding its Space, the focus on the
/// window; a refusal moves nothing.
@Suite("move_to_space_and_follow_lineup (#4472)", .serialized)
@MainActor
struct LineupMoveTests {
    private static let verb = "move_to_space_and_follow_lineup"
    private let window = WindowID(41)

    /// `LineupDesk` with a focused window in Space 1 and one in each
    /// of 3 and 4, so a lineup's own focus has somewhere to land.
    private func desk(
        mailFocus: Bool = false,
        in space: String = "1"
    ) throws -> LineupDesk {
        let desk = try LineupDesk.make(mailFocus: mailFocus)
        for (raw, home) in [(41, space), (43, "3"), (44, "4")] {
            let id = WindowID(UInt32(raw))
            desk.core.state.windows.upsert(
                ManagedWindow(
                    id: id,
                    pid: 900_000 + pid_t(raw),
                    appName: "App\(raw)"
                )
            )
            desk.core.state.workspaces.add(id, to: SpaceID(home))
        }
        desk.core.state.workspaces.focus(window, in: SpaceID(space))
        return desk
    }

    private func move(
        _ desk: LineupDesk,
        _ space: String,
        _ lineup: String? = nil
    ) -> CommandResponse {
        desk.core.execute(
            Self.verb,
            args: [
                .string(space), lineup.map(JSONValue.string) ?? .null,
                .number(Double(window.raw)),
            ]
        )
    }

    private func home(_ desk: LineupDesk) -> String? {
        desk.core.state.workspaces.space(of: window)?.raw
    }

    private func pick(_ desk: LineupDesk, _ space: String) -> String? {
        desk.core.lineup(
            holding: SpaceID(space),
            in: desk.core.lineupReadings
        )?.lineup.name
    }

    @Test("the window moves, every cell shows, the focus is the window's")
    func movesAndShows() throws {
        // Mail's own focus cell is the left one; the window goes right.
        let desk = try desk(mailFocus: true)
        #expect(move(desk, "3").isSuccess)
        #expect(home(desk) == "3")
        #expect(desk.shown == ["4", "3"])
        #expect(desk.focused == "3")
        #expect(desk.core.state.workspaces["3"]?.focused == window)
        #expect(desk.lineup == "Mail")
    }

    @Test("a lineup may be left out and the focused window moves")
    func bareForm() throws {
        let desk = try desk()
        let reply = desk.core.execute(Self.verb, args: [.string("4")])
        #expect(reply.isSuccess)
        #expect(home(desk) == "4")
        #expect(desk.shown == ["4", "3"])
    }

    @Test("an empty name leaves the lineup out, for the CLI")
    func emptyName() throws {
        let desk = try desk()
        #expect(move(desk, "3", "").isSuccess)
        #expect(desk.lineup == "Mail")
    }

    @Test("one space_change, then one lineup_change")
    func onePass() throws {
        let desk = try desk()
        var events: [KiwiNotification] = []
        desk.core.bus.addSink { event, _ in
            if event == .spaceChange || event == .lineupChange {
                events.append(event)
            }
        }
        #expect(move(desk, "3").isSuccess)
        #expect(events == [.spaceChange, .lineupChange])
    }

    @Test("the current lineup wins, else the first in the list")
    func pickOrder() throws {
        let desk = try desk()
        desk.define("Late", ["5", "3"])
        #expect(pick(desk, "3") == "Mail")
        desk.show("Late")
        #expect(pick(desk, "3") == "Late")
        // Shown last, yet not current: recency plays no part (#3135).
        desk.show("Project")
        #expect(pick(desk, "3") == "Mail")
    }

    @Test("another screen count, a dead cell and no lineup pick none")
    func pickNone() throws {
        let desk = try desk()
        let two = desk.core.execute(
            "define_lineup",
            args: [.string("Two"), .object(["2/1": .string("5")])]
        )
        #expect(two.isSuccess)
        // Space 6 lives on the right, so a left cell for it is dead.
        desk.define("Dead", ["6", "2"])
        #expect(pick(desk, "5") == nil)
        #expect(pick(desk, "6") == nil)
        #expect(pick(desk, "2") == "Project")
    }

    @Test("a named lineup shows over the current one")
    func named() throws {
        let desk = try desk()
        desk.define("Late", ["5", "3"])
        #expect(move(desk, "3", "Late").isSuccess)
        #expect(desk.shown == ["5", "3"])
        #expect(desk.lineup == "Late")
    }

    @Test("a refusal moves nothing, shows nothing and leaves no visit")
    func refusals() throws {
        let desk = try desk()
        let two = desk.core.execute(
            "define_lineup",
            args: [.string("Two"), .object(["2/1": .string("3")])]
        )
        #expect(two.isSuccess)
        let visits = desk.core.spaceHistory.trails
            .entries(under: .allScreens).list
        let cases: [(String, String?, String)] = [
            (
                "6", nil,
                "A window follows a lineup only into a Space that is "
                    + "in a lineup for these screens"
            ),
            ("3", "Nope", "no lineup named Nope"),
            (
                "3", "Two",
                "A lineup shows only with the screen count it is for: 2"
            ),
            (
                "3", "Project",
                "A window follows a lineup only into a Space the "
                    + "lineup holds in that Space's own area"
            ),
        ]
        for (space, lineup, error) in cases {
            #expect(move(desk, space, lineup).error == error)
            #expect(home(desk) == "1")
            #expect(desk.shown == ["1", "2"])
        }
        #expect(
            desk.core.spaceHistory.trails
                .entries(under: .allScreens).list == visits
        )
    }

    @Test("the move's own refusals show no lineup")
    func moveRefusals() throws {
        let desk = try desk()
        desk.core.state.apply(
            .windowFullscreenChanged(window, isFullscreen: true)
        )
        #expect(!move(desk, "3").isSuccess)
        desk.core.state.apply(
            .windowFullscreenChanged(window, isFullscreen: false)
        )
        var sticky = try #require(desk.core.state.windows[window])
        sticky.stickyScope = .global
        desk.core.state.windows.upsert(sticky)
        #expect(!move(desk, "3").isSuccess)
        #expect(desk.shown == ["1", "2"])
        #expect(desk.lineup != "Mail")
    }

    @Test("a window already in the Space still gets its lineup")
    func alreadyThere() throws {
        let desk = try desk()
        desk.define("Pair", ["1", "3"])
        #expect(move(desk, "1", "Pair").isSuccess)
        #expect(desk.shown == ["1", "3"])
        #expect(desk.core.state.workspaces["1"]?.focused == window)
        // Shown now, so there is nothing left to do.
        #expect(!move(desk, "1", "Pair").isSuccess)
    }

    @Test("a renamed Space and lineup carry a bound call along")
    func renames() {
        let bare = "KiwiDesk.\(Self.verb)(\"3\")"
        let full = "KiwiDesk.\(Self.verb)(\"3\", \"Work\")"
        #expect(
            SpaceLuaArg.rename(in: bare, from: "3", to: "a")
                == "KiwiDesk.\(Self.verb)(\"a\")"
        )
        #expect(
            SpaceLuaArg.rename(in: full, from: "3", to: "a")
                == "KiwiDesk.\(Self.verb)(\"a\", \"Work\")"
        )
        #expect(
            LineupLuaArg.moveRenamed(full, from: "Work", to: "Play")
                == "KiwiDesk.\(Self.verb)(\"3\", \"Play\")"
        )
        #expect(
            LineupLuaArg.moveRenamed(full, from: "3", to: "Play") == full
        )
    }

    /// A gone Space takes the call along, whatever literals follow
    /// it; Lua that does more than the one call stays.
    @Test("a removed Space takes a call naming a lineup along")
    func removal() {
        let call = "KiwiDesk.\(Self.verb)"
        for gone in [
            "(\"3\")", "(\"3\", \"Work\")", "(3, \"a, \\\"b)\")",
            "(\"3\", nil, 4711)",
        ] {
            #expect(SpaceLuaArg.names(call + gone, ["3"]), "\(gone)")
            #expect(!SpaceLuaArg.names(call + gone, ["4"]), "\(gone)")
        }
        for kept in [
            "(\"4\", \"3\")", "(\"3\", f())",
            "(\"3\", 1) KiwiDesk.focus_space(\"4\")",
        ] {
            #expect(!SpaceLuaArg.names(call + kept, ["3"]), "\(kept)")
        }
    }

    // MARK: KiwiHub's reading

    @Test("the overview names the command's pick for each Space")
    func overviewPicks() throws {
        let desk = try desk()
        let picks = desk.core.desktopOverview(on: nil).moveLineups
        #expect(
            picks == [
                "1": "Project", "2": "Project", "3": "Mail", "4": "Mail",
            ]
        )
    }

    @Test("the overview refuses a lineup gone since it was read")
    func overviewRefusal() throws {
        let desk = try desk()
        let ask = { (space: SpaceID, lineup: String) in
            desk.core.overviewMoveRefusal(
                window,
                into: space,
                follow: true,
                showing: lineup
            )
        }
        #expect(ask("3", "Mail") == nil)
        #expect(ask("3", "Gone") == .noLineup)
        #expect(ask("3", "Project") == .noLineup)
        // Its own Space, the lineup not up yet: the follow runs.
        desk.define("Pair", ["1", "3"])
        #expect(ask("1", "Pair") == nil)
        #expect(desk.core.overviewMove(window, into: "3", showing: "Mail"))
        #expect(desk.shown == ["4", "3"])
    }
}
