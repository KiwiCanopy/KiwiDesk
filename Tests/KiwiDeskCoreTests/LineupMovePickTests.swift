import Foundation
import Testing

@testable import KiwiDeskCore

/// Which lineup a move without a name shows (#4529, owner ruling
/// 2026-12-31): the current one, else the one left most recently,
/// else the first in the list, each only where it shows the Space.
@Suite("Move and show lineup: the pick", .serialized)
@MainActor
struct LineupMovePickTests {
    /// `LineupDesk` with a second and a third lineup over Space 3,
    /// listed after Mail.
    private func desk() throws -> LineupDesk {
        let desk = try LineupDesk.make()
        desk.define("Late", ["5", "3"])
        desk.define("Last", ["1", "3"])
        return desk
    }

    private func pick(_ desk: LineupDesk, _ space: String) -> String? {
        desk.core.lineup(
            holding: SpaceID(space),
            in: desk.core.lineupReadings
        )?.lineup.name
    }

    @Test("with none left, the first in the list")
    func listOrder() throws {
        #expect(pick(try desk(), "3") == "Mail")
    }

    @Test("the current lineup wins over one left later in the list")
    func currentWins() throws {
        let desk = try desk()
        desk.show("Last")
        desk.show("Late")
        #expect(desk.core.lineupHistory.left.first == "Last")
        #expect(pick(desk, "3") == "Late")
    }

    @Test("else the lineup left most recently that holds the Space")
    func leftLast() throws {
        let desk = try desk()
        desk.show("Last")
        desk.show("Late")
        desk.show("Project")
        #expect(desk.core.lineupHistory.left.first == "Late")
        #expect(pick(desk, "3") == "Late")
    }

    @Test("a lineup left that does not hold the Space is passed")
    func leftElsewhere() throws {
        let desk = try desk()
        desk.show("Last")
        desk.show("Late")
        desk.go("6")
        #expect(
            desk.core.lineupHistory.left == ["Late", "Last", "Project"]
        )
        // Project leads the list, and Late does not hold Space 1.
        #expect(pick(desk, "1") == "Last")
    }

    @Test("a lineup left that can no longer show the Space is passed")
    func leftDead() throws {
        let desk = try desk()
        desk.show("Last")
        desk.show("Late")
        desk.show("Project")
        // Space 3 lays out on the right, so Late's left cell is dead.
        desk.define("Late", ["3", "6"])
        #expect(pick(desk, "3") == "Last")
    }

    @Test("a deleted lineup leaves the pick")
    func deleted() throws {
        let desk = try desk()
        desk.show("Late")
        desk.show("Project")
        #expect(pick(desk, "3") == "Late")
        let gone = desk.core.execute(
            "delete_lineup",
            args: [.string("Late")]
        )
        #expect(gone.isSuccess)
        // Defined again under its old name, it was never left.
        desk.define("Late", ["5", "3"])
        #expect(pick(desk, "3") == "Mail")
    }

    /// Late is broken by a change no retile has read yet, so the
    /// trail still calls it current.
    private func unsettled() throws -> LineupDesk {
        let desk = try desk()
        desk.show("Late")
        desk.core.state.workspaces.show(SpaceID(6), on: desk.areas[1])
        try #require(desk.lineup == "Late")
        try #require(desk.core.lineupHistory.left == ["Project"])
        return desk
    }

    @Test("the command settles a break before it picks")
    func commandSettles() throws {
        let desk = try unsettled()
        let id = WindowID(41)
        desk.core.state.windows.upsert(
            ManagedWindow(id: id, pid: 900_041, appName: "App")
        )
        desk.core.state.workspaces.add(id, to: SpaceID("5"))
        let reply = desk.core.execute(
            KiwiCore.moveFollowingLineupCommand,
            args: [.string("3"), .null, .number(41)]
        )
        #expect(reply.isSuccess)
        #expect(desk.lineup == "Late")
        #expect(desk.shown == ["5", "3"])
    }

    @Test("KiwiHub settles a break before it names a lineup")
    func overviewSettles() throws {
        let desk = try unsettled()
        let picks = desk.core.desktopOverview(on: nil).moveLineups
        #expect(picks["3"] == "Late")
        #expect(desk.lineup == nil)
    }
}
