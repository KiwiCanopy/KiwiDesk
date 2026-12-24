import Foundation
import Testing

@testable import KiwiDeskCore

/// The Desktop overview's lineups (#4229): what each would show, the
/// one shown now, and why one cannot. One screen of two areas, Space
/// 1 left and 2 right.
@Suite("Desktop overview lineups (#4229)", .serialized)
@MainActor
struct DesktopOverviewLineupTests {
    private func lineup(
        _ desk: LineupDesk,
        _ name: String
    ) throws -> DesktopOverview.Lineup {
        try #require(
            desk.core.desktopOverview(on: nil).lineups
                .first { $0.name == name }
        )
    }

    @Test("lineups list in definition order, the shown one current")
    func current() throws {
        let desk = try LineupDesk.make()
        desk.show("Project")
        #expect(
            desk.core.desktopOverview(on: nil).lineups == [
                .init(name: "Project", isCurrent: true, spaces: ["1", "2"]),
                .init(name: "Mail", spaces: ["4", "3"]),
            ]
        )
        // Partly shown is not current.
        desk.go("4")
        #expect(try !lineup(desk, "Project").isCurrent)
        #expect(try !lineup(desk, "Mail").isCurrent)
    }

    @Test("a moved Space is not one the lineup would show")
    func deadCell() throws {
        let desk = try LineupDesk.make()
        // Space 6 sits in the right area, this cell in the left.
        desk.define("Half", ["6", "3"])
        #expect(try lineup(desk, "Half").spaces == ["3"])
        #expect(try lineup(desk, "Half").block == nil)
    }

    @Test("one for another screen count is left out; a dead one says why")
    func blocks() throws {
        let desk = try LineupDesk.make()
        desk.define("Dead", ["6", "4"])
        #expect(
            desk.core.execute(
                "define_lineup",
                args: [
                    .string("Three"),
                    .object(["3/1": .string("1"), "3/2": .string("2")]),
                ]
            ).isSuccess
        )
        #expect(try lineup(desk, "Dead").block == .noSpace)
        #expect(
            desk.core.desktopOverview(on: nil).lineups.map(\.name)
                == ["Project", "Mail", "Dead"]
        )
        #expect(desk.core.overviewLineupBlock("Dead") == .noSpace)
        #expect(desk.core.overviewLineupBlock("Three") == .otherScreenCount)
        #expect(desk.core.overviewLineupBlock("Mail") == nil)
        #expect(desk.core.overviewLineupBlock("No such") == .gone)
    }

    @Test("the landing app is the one in front once it shows")
    func landing() throws {
        let desk = try LineupDesk.make()
        // The right area leads, so the first cell is not the answer.
        desk.go("2")
        for (id, space) in [(41, "4"), (31, "3")] as [(UInt32, SpaceID)] {
            desk.core.state.apply(
                .windowCreated(
                    ManagedWindow(
                        id: WindowID(id),
                        pid: pid_t(900_000 + id),
                        appName: "App"
                    )
                )
            )
            desk.core.state.workspaces.add(WindowID(id), to: space)
            desk.core.state.workspaces.focus(WindowID(id), in: space)
        }
        let pid = desk.core.overviewLandingPid(lineup: "Mail")
        #expect(desk.core.overviewShow(lineup: "Mail"))
        let front = try #require(desk.core.focusedWindowID)
        #expect(pid == desk.core.state.windows[front]?.pid)
        #expect(pid != nil)
        #expect(desk.core.overviewLandingPid(lineup: "No such") == nil)
    }

    @Test("showing one puts all its Spaces on the screens")
    func shows() throws {
        let desk = try LineupDesk.make()
        #expect(desk.core.overviewShow(lineup: "Mail"))
        #expect(desk.shown == ["4", "3"])
        #expect(try lineup(desk, "Mail").isCurrent)
        #expect(!desk.core.overviewShow(lineup: "No such"))
    }
}
