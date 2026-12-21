import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The trail cases the first round left unread (#3821 rulings 12,
/// 13, 18): a step with no lineup current, an entry that can no
/// longer show, each settle door alone, the trail's bound, a delete
/// of the current lineup and the Lua arguments of `lineup_change`.
@Suite("Lineup trail gaps (#3821)", .serialized)
@MainActor
struct LineupTrailGapTests {
    /// One screen split side by side: Spaces 1, 4 and 5 left, 2, 3
    /// and 6 right; 1 and 2 shown. Project 1·2, Mail 4·3, Files 5·6.
    private func makeCore() -> (KiwiCore, [PlacementID], [String]) {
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
        guard areas.count == 2 else { return (core, [], []) }
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0), (5, 0), (6, 1)] {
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
        guard slots.count == 2 else { return (core, [], []) }
        for (name, left, right) in [
            ("Project", "1", "2"), ("Mail", "4", "3"), ("Files", "5", "6"),
        ] {
            define(core, name, slots, left, right)
        }
        return (core, areas, slots)
    }

    private func define(
        _ core: KiwiCore,
        _ name: String,
        _ slots: [String],
        _ left: String,
        _ right: String
    ) {
        _ = core.execute(
            "define_lineup",
            args: [
                .string(name),
                .object([slots[0]: .string(left), slots[1]: .string(right)]),
            ]
        )
    }

    private func run(_ core: KiwiCore, _ command: String) -> String? {
        let reply = core.execute(command)
        return reply.isSuccess ? core.lineupHistory.current : reply.error
    }

    @Test("with none current, next steps from the lineup last left")
    func nextFromTheLineupLeft() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        _ = core.execute("focus_space", args: [.string("6")])
        #expect(core.lineupHistory.left == ["Mail", "Project"])
        #expect(run(core, "focus_lineup_next") == "Files")
    }

    @Test("a restore takes the lineup off the trail it came from")
    func restoreLeavesTheTrail() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        _ = core.execute("focus_space", args: [.string("6")])
        #expect(run(core, "focus_lineup_last") == "Mail")
        #expect(core.lineupHistory.left == ["Project"])
        #expect(run(core, "focus_lineup_last") == "Project")
    }

    @Test("last skips a lineup left that can no longer show")
    func lastSkipsTheDead() throws {
        let (core, areas, slots) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        _ = core.execute("focus_lineup", args: [.string("Files")])
        // Mail's cells now name Spaces of the other area: none live.
        define(core, "Mail", slots, "3", "4")
        #expect(run(core, "focus_lineup_last") == "Project")
    }

    @Test("next skips an offered lineup with no live cell")
    func nextSkipsTheDead() throws {
        let (core, areas, slots) = makeCore()
        try #require(areas.count == 2)
        define(core, "Mail", slots, "3", "4")
        #expect(run(core, "focus_lineup_next") == "Files")
    }

    @Test("a verb settles a break no retile has read yet")
    func verbSettlesFirst() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        core.state.workspaces.show(SpaceID(6), on: areas[1])
        #expect(run(core, "focus_lineup_last") == "Mail")
    }

    @Test("next settles a break no retile has read yet")
    func nextSettlesFirst() throws {
        let (core, areas, slots) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        define(core, "Files", slots, "6", "5")
        define(core, "Project", slots, "2", "1")
        core.state.workspaces.show(SpaceID(6), on: areas[1])
        // Only Mail can show. Settled, it is the lineup left and the
        // step lands on it after a full circle; unsettled, it is
        // current and no other lineup can show.
        #expect(run(core, "focus_lineup_next") == "Mail")
    }

    @Test("a switch inside a hold leaves the hold on")
    func holdNests() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        core.holdingLineupSettle {
            _ = core.execute("focus_space", args: [.string("4")])
            #expect(core.spaceHistory.lineupSettleHeld)
        }
        #expect(!core.spaceHistory.lineupSettleHeld)
    }

    @Test("a retile alone and a space_change alone each settle")
    func eachDoorSettles() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        _ = core.execute("focus_lineup", args: [.string("Mail")])
        core.state.workspaces.show(SpaceID(6), on: areas[1])
        core.retile()
        #expect(core.lineupHistory.current == nil)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        core.emitSpaceChange()
        #expect(core.lineupHistory.current == "Mail")
    }

    @Test("deleting the current lineup fires null")
    func deleteCurrentFiresNull() throws {
        let (core, areas, _) = makeCore()
        try #require(areas.count == 2)
        #expect(core.lineupHistory.current == "Project")
        var names: [JSONValue?] = []
        core.bus.addSink { event, data in
            guard event == .lineupChange, case .object(let o) = data
            else { return }
            names.append(o["name"])
        }
        // Project last: its delete leaves no lineup at all.
        for name in ["Mail", "Files", "Project"] {
            _ = core.execute("delete_lineup", args: [.string(name)])
        }
        #expect(core.lineupHistory.current == nil)
        #expect(names == [.null])
    }

    @Test("the trail keeps its bound, and a pick needs a full show")
    func pureBoundAndPick() {
        var trail = LineupHistory()
        for index in 0..<(LineupHistory.capacity + 10) {
            trail.settle(current: "L\(index)", cells: [:])
        }
        #expect(trail.left.count == LineupHistory.capacity)
        #expect(!trail.left.contains("L0"))
        trail.willShow("B")
        #expect(trail.pick(among: ["A"]) == "A")
    }

    @Test("a Lua handler reads the name, the cells and the Space")
    func luaArguments() throws {
        let core = makeTestCore()
        core.state.workspaces.upsertDisplay(
            Display(
                id: DisplayID(8),
                name: "One",
                frame: CGRect(x: 0, y: 0, width: 1920, height: 1080)
            )
        )
        core.state.workspaces.ensureSpace(SpaceID(1))
        core.state.workspaces.activate(SpaceID(1))
        try FileManager.default.createDirectory(
            at: core.configDirectory,
            withIntermediateDirectories: true
        )
        try """
        KiwiDesk.define_lineup("A", { ["1/1"] = "1" })
        KiwiDesk.define_lineup("B", { ["1/1"] = "1" })
        KiwiDesk.on("lineup_change", function(name, cells, space)
            KiwiDesk.define_lineup(
                "got:" .. tostring(name) .. ":"
                    .. tostring(cells["1/1"]) .. ":" .. space,
                { ["1/1"] = "1" })
        end)
        """.write(to: core.configURL, atomically: true, encoding: .utf8)
        core.loadConfig()
        _ = core.execute("focus_lineup", args: [.string("B")])
        let names = core.lineups.effective.map(\.name)
        #expect(names.contains("got:B:1:1"))
    }
}
