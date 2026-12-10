import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `focus_lineup` shows every live cell in one switch (#3821
/// rulings 2, 3, 6, 7): an area the lineup leaves out stays, a dead
/// cell does nothing, the focus stays in its area, and the switch
/// costs one retile, one `space_change` and one visit per trail.
@Suite("focus_lineup (#3821)")
@MainActor
struct LineupFocusTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 shown left and focused, 2 shown right.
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
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0)]
        where areas.count > area {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        if areas.count > 1 {
            core.state.workspaces.show(SpaceID(2), on: areas[1])
        }
        let slots = areas.compactMap { id in
            core.state.workspaces[placement: id].flatMap {
                core.liveScreenOrder.slot(of: $0.key)?.description
            }
        }
        return (core, areas, slots)
    }

    private func define(
        _ core: KiwiCore,
        _ name: String,
        _ cells: [String: String],
        focus: String? = nil
    ) {
        var args: [JSONValue] = [
            .string(name), .object(cells.mapValues { .string($0) }),
        ]
        if let focus { args.append(.object(["focus": .string(focus)])) }
        let reply = core.execute("define_lineup", args: args)
        #expect(reply.isSuccess, "\(name)")
    }

    private func shown(_ core: KiwiCore, _ areas: [PlacementID])
        -> [SpaceID?]
    {
        areas.map { core.state.workspaces.activeSpace(on: $0) }
    }

    @Test("every live cell shows and the focus stays in its area")
    func showsEveryCell() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        define(core, "Mail", [slots[0]: "4", slots[1]: "3"])
        let reply = core.execute("focus_lineup", args: [.string("Mail")])
        #expect(reply.isSuccess)
        #expect(shown(core, areas) == [SpaceID(4), SpaceID(3)])
        #expect(core.state.workspaces.activeSpace == SpaceID(4))
    }

    @Test("an area the lineup leaves out stays, focus included")
    func leftOutAreaStays() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        define(core, "Right", [slots[1]: "3"])
        #expect(
            core.execute("focus_lineup", args: [.string("Right")])
                .isSuccess
        )
        #expect(shown(core, areas) == [SpaceID(1), SpaceID(3)])
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
    }

    @Test("a dead cell does nothing; the live ones show")
    func deadCellSkipped() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        // Space 2 lives on the right, so a left cell for it is dead.
        define(core, "Mixed", [slots[0]: "2", slots[1]: "3"])
        #expect(
            core.execute("focus_lineup", args: [.string("Mixed")])
                .isSuccess
        )
        #expect(shown(core, areas) == [SpaceID(1), SpaceID(3)])
    }

    /// The Space each `lineup_change` names as focused.
    private func focusedSpaces(_ core: KiwiCore, _ body: () -> Void)
        -> [JSONValue?]
    {
        var spaces: [JSONValue?] = []
        core.bus.addSink { event, data in
            guard event == .lineupChange, case .object(let fields) = data
            else { return }
            spaces.append(fields["space_id"])
        }
        body()
        return spaces
    }

    @Test("a lineup's focus area takes the focus")
    func focusAreaTakesTheFocus() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        let cells = [slots[0]: "4", slots[1]: "3"]
        define(core, "Mail", cells, focus: slots[1])
        let spaces = focusedSpaces(core) {
            _ = core.execute("focus_lineup", args: [.string("Mail")])
        }
        #expect(shown(core, areas) == [SpaceID(4), SpaceID(3)])
        #expect(core.state.workspaces.activeSpace == SpaceID(3))
        #expect(spaces == [.string("3")])
    }

    @Test("a dead focus cell leaves the focus in its area")
    func deadFocusCellStays() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        // Space 4 lives on the left, so the right cell is dead.
        let cells = [slots[0]: "1", slots[1]: "4"]
        core.state.workspaces.activate(SpaceID(2))
        core.state.workspaces.show(SpaceID(4), on: areas[0])
        define(core, "Dead", cells, focus: slots[1])
        let spaces = focusedSpaces(core) {
            _ = core.execute("focus_lineup", args: [.string("Dead")])
        }
        #expect(shown(core, areas) == [SpaceID(1), SpaceID(2)])
        #expect(core.state.workspaces.activeSpace == SpaceID(2))
        #expect(spaces == [.string("2")])
    }

    @Test("one retile, one space_change, one visit per trail")
    func onePass() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        define(core, "Mail", [slots[0]: "4", slots[1]: "3"])
        let trails = { core.spaceHistory.trails }
        let lengths = {
            [
                trails().entries(under: .area(areas[0])).list.count,
                trails().entries(under: .area(areas[1])).list.count,
                trails().entries(under: .allScreens).list.count,
            ]
        }
        let before = lengths()
        var changes = 0
        core.bus.addSink { event, _ in
            if event == .spaceChange { changes += 1 }
        }
        let meter = WorkMeter(now: { 0 })
        core.tiler.meter = meter
        #expect(
            core.execute("focus_lineup", args: [.string("Mail")])
                .isSuccess
        )
        #expect(changes == 1)
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(lengths() == before.map { $0 + 1 })
    }

    @Test("refusals switch nothing")
    func refusals() throws {
        let (core, areas, slots) = makeCore()
        try #require(slots.count == 2)
        define(core, "Two", ["2/1": "4"])
        define(core, "Dead", [slots[0]: "2"])
        let cases: [([JSONValue], String)] = [
            ([], "expected a lineup name"),
            ([.string("Nope")], "no lineup named Nope"),
            (
                [.string("Two")],
                "A lineup shows only with the screen count it is for: 2"
            ),
            (
                [.string("Dead")],
                "A lineup shows only cells whose Space is still in "
                    + "their area"
            ),
        ]
        for (args, error) in cases {
            let reply = core.execute("focus_lineup", args: args)
            #expect(reply.error == error)
            #expect(shown(core, areas) == [SpaceID(1), SpaceID(2)])
            #expect(core.state.workspaces.activeSpace == SpaceID(1))
        }
    }

    @Test("among fully shown lineups, the one shown last is current")
    func shownLastIsCurrent() throws {
        let (core, _, slots) = makeCore()
        try #require(slots.count == 2)
        define(core, "Both", [slots[0]: "1", slots[1]: "2"])
        define(core, "Left", [slots[0]: "1"])
        let current = { () -> JSONValue? in
            guard case .object(let state)? = core.execute("get_state").data
            else { return nil }
            return state["current_lineup"]
        }
        #expect(current() == .string("Both"))
        _ = core.execute("focus_lineup", args: [.string("Left")])
        #expect(current() == .string("Left"))
        #expect(core.lineupHistory.current == "Left")
    }
}
