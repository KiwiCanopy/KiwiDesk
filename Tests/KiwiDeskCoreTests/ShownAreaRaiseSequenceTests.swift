import ApplicationServices
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// The whole float raise over two areas, driven from the core's own
/// doors to the raises a WindowServer sees (#3826): each float is
/// judged against the tiles of the Space it renders on. Split at the
/// file ceiling: `+HandBack` holds the focus the raise hands back and
/// the Desktop settle, `+EmptySwitch` the switch with no focus,
/// `+Passes` which pass a float rides and what leaving a tile owes,
/// `+Doors` a key that moved ahead of the focus command.
@Suite("Shown areas' raise sequence (#3826)", .serialized)
@MainActor
struct ShownAreaRaiseSequenceTests {
    static let pid = ProcessInfo.processInfo.processIdentifier
    static let tile = WindowID(1)
    static let laneTile = WindowID(3)
    static let laneFloat = WindowID(30)

    /// One screen split side by side. Left: Space 1 with tile 1, and
    /// Space 2, empty. Right: Space 3 with tile 3 and float 30. Both
    /// 1 and 3 are shown; `active` holds the focus on its tile.
    func makeCore(
        stacking order: [UInt32],
        active: Int = 1
    ) throws -> (KiwiCore, FakeWindowServer) {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwidesk-\(UUID().uuidString)")
        )
        let server = FakeWindowServer(order: order.map(WindowID.init))
        core.zOrderMachine = server.machine
        // A moving plane owes the raise to a rest `settle` can't see.
        core.tiler.animation.isEnabled = false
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
        try #require(areas.count == 2)
        for (space, area) in [(1, 0), (2, 0), (3, 1)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        add(1, to: 1, in: core)
        add(3, to: 3, in: core)
        add(30, floating: true, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        if active == 3 {
            core.state.workspaces.activate(SpaceID(3))
            core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        }
        core.frontmostPIDProvider = { Self.pid }
        return (core, server)
    }

    func add(
        _ id: UInt32,
        pid: pid_t = Self.pid,
        floating: Bool = false,
        sticky: StickyScope = .none,
        to space: Int,
        in core: KiwiCore
    ) {
        var window = ManagedWindow(
            id: WindowID(id),
            pid: pid,
            appName: "App",
            frame: CGRect(x: 100, y: 100, width: 400, height: 300),
            stickyScope: sticky
        )
        window.isFloating = floating
        core.state.windows.upsert(window)
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
        // Floats alone: a tile's focus raise would reach the real AX.
        guard floating else { return }
        core.eventLoop.elements[pid, default: [:]][WindowID(id)] =
            AXUIElementCreateApplication(Self.pid)
    }

    /// Waits out every drain and the float raise a drain scheduled.
    func settle(_ core: KiwiCore) async throws {
        // A fired body stays in its slot, so one awaited is done.
        var fired: Task<Void, Never>?
        for _ in 0..<400 {
            if let task = core.deferred.task(for: .floatRaise),
                task != fired
            {
                await task.value
                fired = task
            } else if core.zOrderRestoresInFlight == 0 {
                return
            }
            try await Task.sleep(for: .milliseconds(5))
        }
        Issue.record("the raise never settled")
    }

    @Test("One active tile: the other area's buried float is raised")
    func buriedLaneFloatIsRaised() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    @Test("A float above its own tile is left alone")
    func inPlaceLaneFloatIsLeft() async throws {
        let (core, server) = try makeCore(stacking: [30, 3, 1])
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        #expect(server.raised.isEmpty)
    }

    /// The tile left is the key window, so no raise clears it until
    /// the hand-back takes the key away.
    @Test("Leaving an area's only tile raises its float afterwards")
    func leavingTheOnlyTileRaisesAfterwards() async throws {
        let (core, server) = try makeCore(
            stacking: [3, 30, 1],
            active: 3
        )
        core.execute("focus_space", args: [.string("1")])
        #expect(core.state.workspaces.lastFocused == Self.tile)
        #expect(server.raised.isEmpty)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    @Test("Leaving a tile beside another one raises after the hand-back")
    func leavingOneOfTwoTilesRaisesAfterwards() async throws {
        // Over tile 33, so the lane ahead of the hand-back is in place.
        let (core, server) = try makeCore(
            stacking: [3, 30, 33, 1],
            active: 3
        )
        add(33, to: 3, in: core)
        core.state.workspaces.focus(Self.laneTile, in: SpaceID(3))
        core.execute("focus_space", args: [.string("1")])
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused == Self.tile)
    }

    @Test(
        "A screen-sticky float is judged where it renders",
        arguments: [
            ([3, 50, 1, 11], [50]), ([1, 11, 50, 3], []),
        ] as [([UInt32], [UInt32])]
    )
    func stickyIsJudgedWhereItRenders(
        order: [UInt32],
        raised: [UInt32]
    ) async throws {
        let (core, server) = try makeCore(stacking: order)
        core.state.workspaces.remove(Self.laneFloat)
        core.state.windows.remove(Self.laneFloat)
        add(11, to: 1, in: core)
        add(50, floating: true, sticky: .display, to: 3, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        #expect(server.raised == raised.map(WindowID.init))
    }

    /// Both areas' floats buried: the focused area's ends on top, and
    /// the focus is handed back behind both.
    @Test("The other area raises first, the active Space last")
    func activeSpaceRaisesLast() async throws {
        let (core, server) = try makeCore(stacking: [3, 11, 1, 30, 10])
        add(11, to: 1, in: core)
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat, WindowID(10)])
        #expect(core.state.workspaces.lastFocused == Self.tile)
    }

    @Test("A sequence superseded by its first pass sends no second")
    func supersededBetweenPasses() async throws {
        let (core, server) = try makeCore(stacking: [3, 11, 1, 30, 10])
        add(11, to: 1, in: core)
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(Self.tile, in: SpaceID(1))
        let raise = server.machine.raise
        let generation = core.zOrderRaiseGeneration
        core.zOrderMachine.raise = { id, element in
            raise(id, element)
            // The raise runs on `zOrderQueue`; only main mints.
            DispatchQueue.main.sync { _ = generation.bump() }
        }
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
    }

    /// No floor of the active Space's holds it, and it stays the
    /// focus.
    @Test("Under a focused float the other area is still lifted")
    func focusedFloatStillLiftsTheLane() async throws {
        let (core, server) = try makeCore(stacking: [10, 3, 30, 1])
        add(10, floating: true, to: 1, in: core)
        core.state.workspaces.focus(WindowID(10), in: SpaceID(1))
        core.raiseFloatsAndSticky(thenFocus: WindowID(10))
        try await settle(core)
        #expect(server.raised == [Self.laneFloat])
        #expect(core.state.workspaces.lastFocused == WindowID(10))
    }

    /// The raise's focus echo is no focus: the other area's Space
    /// keeps the tile it remembers.
    @Test("A lane raise's echo leaves its Space's focus alone")
    func echoKeepsTheOtherSpacesFocus() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        core.raiseFloatsAndSticky(thenFocus: Self.tile)
        try await settle(core)
        try #require(server.raised == [Self.laneFloat])
        core.handle(.windowFocused(Self.laneFloat))
        let workspaces = core.state.workspaces
        #expect(workspaces[SpaceID(3)]?.focused == Self.laneTile)
        #expect(workspaces.lastFocused == Self.tile)
    }

    @Test("An empty Space yields once the other area's floats are up")
    func emptySpaceYieldsAfterTheRaise() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        var raisedAtYield: [[WindowID]] = []
        core.desktopYield.focus = {
            raisedAtYield.append(server.raised)
            return nil
        }
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        #expect(raisedAtYield == [[Self.laneFloat]])
    }

    /// The echo would follow the float to its Space 250 ms later.
    @Test("On an empty Space a lane raise's echo switches nothing")
    func echoOnAnEmptySpaceFollowsNothing() async throws {
        let (core, server) = try makeCore(stacking: [3, 30, 1])
        core.execute("focus_space", args: [.string("2")])
        try await settle(core)
        try #require(server.raised == [Self.laneFloat])
        core.handle(.windowFocused(Self.laneFloat))
        #expect(core.deferred.task(for: .focusFollow) == nil)
        let workspaces = core.state.workspaces
        #expect(workspaces[SpaceID(3)]?.focused == Self.laneTile)
        #expect(workspaces.lastFocused == Self.tile)
    }
}
