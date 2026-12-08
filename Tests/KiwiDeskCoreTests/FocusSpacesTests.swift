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

    @Test("with none in the focused area, the first takes the focus")
    func firstTakesTheFocus() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        _ = run(core, [list(["3"])])
        #expect(core.state.workspaces.activeSpace == SpaceID(3))
        #expect(
            core.state.workspaces.activeSpace(on: areas[0]) == SpaceID(1)
        )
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

    @Test("the history steps once per area, in one visit")
    func oneHistoryStep() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        _ = run(core, [list(["4", "3"])])
        let trails = core.spaceHistory.trails
        let left = trails.entries(under: .area(areas[0])).list
        let right = trails.entries(under: .area(areas[1])).list
        let all = trails.entries(under: .allScreens).list
        #expect(left.last == SpaceID(4))
        #expect(right.last == SpaceID(3))
        #expect(!all.contains(SpaceID(3)))
        #expect(all.last == SpaceID(4))
    }

    @Test("refusals change nothing")
    func refusals() throws {
        let (core, areas) = makeCore()
        try #require(areas.count == 2)
        let cases: [([JSONValue], String)] = [
            ([list(["4", "9"])], "unknown space: 9"),
            (
                [list(["1", "4"])],
                "Each Space must lay out in an area of its own"
            ),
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
        }
        let ws = core.state.workspaces
        #expect(ws.activeSpace == SpaceID(1))
        #expect(ws.activeSpace(on: areas[1]) == SpaceID(2))
    }
}
