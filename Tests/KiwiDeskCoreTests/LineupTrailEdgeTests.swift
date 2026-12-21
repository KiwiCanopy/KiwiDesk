import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The lineup trail's edges (#3821 rulings 12, 13, 18):
/// `lineup_change` follows the switch's `space_change`, a config
/// load re-declaring its lineups moves neither the trail nor the
/// event, a lineup left by hand is the next one to show, and a
/// deleted lineup leaves the trail.
@Suite("Lineup trail edges (#3821)", .serialized)
@MainActor
struct LineupTrailEdgeTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2, 3 and
    /// 6 right; 1 and 2 shown. Each lineup is (name, left, right).
    private func makeCore(
        _ lineups: [(String, String, String)]
    ) -> (KiwiCore, Bool) {
        let core = makeTestCore()
        let size = CGSize(width: 3440, height: 1440)
        let display = Display(
            id: DisplayID(7),
            name: "Wide",
            frame: CGRect(origin: .zero, size: size)
        )
        let split = ScreenSplit.whole(
            width: Int(size.width),
            height: Int(size.height)
        ).splitting(0, .sideBySide)
        core.state.workspaces.setAreaSplits(
            split.map { [display.fingerprint: $0] } ?? [:]
        )
        core.state.workspaces.upsertDisplay(display)
        let areas = core.state.workspaces.placements(of: display.id)
            .map(\.id)
        guard areas.count == 2 else { return (core, false) }
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0), (6, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        guard slots.count == 2 else { return (core, false) }
        for (name, left, right) in lineups {
            _ = core.execute(
                "define_lineup",
                args: [
                    .string(name),
                    .object([
                        slots[0]: .string(left), slots[1]: .string(right),
                    ]),
                ]
            )
        }
        return (core, true)
    }

    @Test("lineup_change follows the switch's space_change")
    func eventOrder() throws {
        let (core, ready) = makeCore([("Mail", "4", "3")])
        try #require(ready)
        var order: [KiwiNotification] = []
        core.bus.addSink { event, _ in
            if event == .spaceChange || event == .lineupChange {
                order.append(event)
            }
        }
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        #expect(order == [.spaceChange, .lineupChange])
    }

    @Test("a lineup left by hand is the next one to show")
    func nextShowsTheLineupLeft() throws {
        let (core, ready) = makeCore([("Mail", "4", "3")])
        try #require(ready)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        _ = core.execute("focus_space", args: [.string("6")])
        #expect(core.lineupHistory.current == nil)
        #expect(core.execute("focus_lineup_next").isSuccess)
        #expect(core.lineupHistory.current == "Mail")
    }

    @Test("a deleted lineup leaves the trail")
    func deleteDrops() throws {
        let (core, ready) = makeCore([
            ("Project", "1", "2"), ("Mail", "4", "3"),
        ])
        try #require(ready)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        #expect(core.lineupHistory.left == ["Project"])
        _ = core.execute("delete_lineup", args: [.string("Project")])
        #expect(core.lineupHistory.left.isEmpty)
        // The last delete, with none current, still leaves the
        // trail bare for a lineup defined again under that name.
        _ = core.execute("focus_space", args: [.string("6")])
        #expect(core.lineupHistory.left == ["Mail"])
        _ = core.execute("delete_lineup", args: [.string("Mail")])
        #expect(core.lineupHistory.left.isEmpty)
        var pure = LineupHistory()
        pure.willShow("A")
        pure.settle(current: "A", cells: [:])
        pure.settle(current: nil, cells: [:])
        pure.keep(only: ["B"])
        #expect(pure.left.isEmpty)
        #expect(pure.pick(among: ["B", "A"]) == "B")
    }

    @Test("a reload re-declaring its lineups fires nothing")
    func reloadKeepsTheTrail() throws {
        let core = makeTestCore()
        let display = Display(
            id: DisplayID(8),
            name: "One",
            frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
        )
        core.state.workspaces.upsertDisplay(display)
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.activate(SpaceID(1))
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        // Both show Space 1, so either reads current: the verb's
        // pick must survive A being declared alone first.
        try """
        KiwiDesk.define_lineup("A", { ["1/1"] = "1" })
        KiwiDesk.define_lineup("B", { ["1/1"] = "1" })
        """.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        _ = core.execute("focus_lineup", args: [.string("B")])
        try #require(core.lineupHistory.current == "B")
        let left = core.lineupHistory.left
        var events = 0
        core.bus.addSink { event, _ in
            if event == .lineupChange { events += 1 }
        }
        core.loadConfig()
        #expect(events == 0)
        #expect(core.lineupHistory.current == "B")
        #expect(core.lineupHistory.left == left)
        // A load that no longer declares B leaves it off the trail.
        try #"KiwiDesk.define_lineup("A", { ["1/1"] = "1" })"#
            .write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        #expect(core.lineupHistory.current == "A")
        #expect(!core.lineupHistory.left.contains("B"))
    }
}
