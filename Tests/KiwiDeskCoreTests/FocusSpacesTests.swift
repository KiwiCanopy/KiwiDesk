import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// `focus_spaces` shows one Space per area in one switch (#3821
/// ruling 7): each area takes its listed Space, the focus lands
/// where it was named or where the user is, and the history steps
/// once per area rather than once per Space.
@Suite("focus_spaces (#3821)")
@MainActor
struct FocusSpacesTests {
    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 active, the right area showing 2.
    private func makeCore() -> (KiwiCore, [PlacementID]) {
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
        let homes = [(1, 0), (2, 1), (3, 1), (4, 0)]
        for (space, area) in homes where areas.count > area {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        if areas.count > 1 {
            core.state.workspaces.show(SpaceID(2), on: areas[1])
        }
        return (core, areas)
    }

    private func run(
        _ core: KiwiCore,
        _ args: [JSONValue]
    ) -> CommandResponse {
        core.execute("focus_spaces", args: args)
    }

    private func list(_ ids: [String]) -> JSONValue {
        .array(ids.map { .string($0) })
    }

    @Test("every area shows its listed Space")
    func showsEachArea() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        let reply = run(core, [list(["4", "3"])])
        #expect(reply.isSuccess)
        let ws = core.state.workspaces
        #expect(ws.activeSpace(on: areas[0]) == SpaceID(4))
        #expect(ws.activeSpace(on: areas[1]) == SpaceID(3))
    }

    @Test("without a focus, the focused area's Space takes it")
    func focusStaysInTheFocusedArea() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        _ = run(core, [list(["3", "4"])])
        #expect(core.state.workspaces.activeSpace == SpaceID(4))
    }

    @Test("a named focus takes it")
    func namedFocus() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        _ = run(core, [list(["4", "3"]), .string("3")])
        #expect(core.state.workspaces.activeSpace == SpaceID(3))
        #expect(
            core.state.workspaces.activeSpace(on: areas[0]) == SpaceID(4)
        )
    }

    @Test("with none in the focused area, the focus stays put")
    func focusStaysPut() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        #expect(run(core, [list(["3"])]).isSuccess)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
        #expect(
            core.state.workspaces.activeSpace(on: areas[1]) == SpaceID(3)
        )
    }

    @Test("Lua numbers name Spaces")
    func numbersNameSpaces() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        let reply = run(core, [.array([.number(4), .number(3)]), .number(3)])
        #expect(reply.isSuccess)
        #expect(core.state.workspaces.activeSpace == SpaceID(3))
    }

    @Test("the CLI form takes one Space per argument")
    func cliForm() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        let reply = run(core, [.string("4"), .string("3")])
        #expect(reply.isSuccess)
        #expect(
            core.state.workspaces.activeSpace(on: areas[1]) == SpaceID(3)
        )
        #expect(core.state.workspaces.activeSpace == SpaceID(4))
    }

    @Test("one retile, one space_change, one visit per trail")
    func onePass() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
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
        #expect(run(core, [list(["4", "3"])]).isSuccess)
        #expect(changes == 1)
        #expect(meter.snapshot(reset: false).counts.retiles == 1)
        #expect(lengths() == before.map { $0 + 1 })
        #expect(trails().entries(under: .area(areas[1])).list.last == "3")
        #expect(trails().entries(under: .allScreens).list.last == "4")
    }

    @Test("refusals change nothing")
    func refusals() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        // Space 5 is filed on a screen that is not connected.
        core.state.workspaces.ensureSpace(SpaceID(5))
        core.state.workspaces.assign(SpaceID(5), to: DisplayID(99))
        let cases: [([JSONValue], String)] = [
            ([list(["4", "9"])], "unknown space: 9"),
            (
                [list(["4", "5"])],
                "A Space must lay out on a connected screen: 5"
            ),
            (
                [list(["1", "4"])],
                "Each Space must lay out in an area of its own: "
                    + "1 and 4 share one"
            ),
            (
                [list(["4", "3"]), .string("3"), .string("2")],
                "expected a list of space ids and an optional focus"
            ),
            ([list(["4", "3"]), .bool(true)], "expected space id"),
            (
                [list(["4", "3"]), .string("2")],
                "The focus must be one of the listed Spaces"
            ),
            ([list([])], "expected a list of space ids"),
        ]
        for (args, error) in cases {
            let reply = run(core, args)
            #expect(!reply.isSuccess)
            #expect(reply.error == error)
            let ws = core.state.workspaces
            #expect(ws.activeSpace == SpaceID(1), "\(error)")
            #expect(ws.activeSpace(on: areas[1]) == SpaceID(2), "\(error)")
        }
    }

    /// The seam skips a Space on no connected area or for an area
    /// the pass already shows, the target's included, so the first
    /// Space per area wins and none takes the focus; the command's
    /// own refusals never reach this.
    @Test("the switch seam shows one Space per area")
    func seamSkipsTargetArea() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        core.state.workspaces.ensureSpace(SpaceID(5))
        core.state.workspaces.assign(SpaceID(5), to: DisplayID(99))
        let gone = try #require(
            core.state.workspaces.placement(of: SpaceID(5))
        )
        core.switchSpace(
            to: SpaceID(4),
            warp: false,
            alsoShowing: [SpaceID(1), SpaceID(3), SpaceID(2), SpaceID(5)]
        )
        let ws = core.state.workspaces
        #expect(ws.activeSpace == SpaceID(4))
        #expect(ws.activeSpace(on: areas[0]) == SpaceID(4))
        #expect(ws.activeSpace(on: areas[1]) == SpaceID(3))
        #expect(ws.secondaryShown[gone] == nil)
    }
}
