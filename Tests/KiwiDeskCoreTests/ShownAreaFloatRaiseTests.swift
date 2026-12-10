import ApplicationServices
import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A switch that shows several areas lifts every shown Space's
/// float layer, not only the focused one's (#3826): a Space shown
/// in another area is un-stashed, and a stash restore cannot
/// re-order, so its float stayed under its last-raised tile.
///
/// The raise is observed through the echo ledger its stamp writes
/// (`zOrderRaiseEchoes`), as `FollowSwitchFloatRaiseTests` does: a
/// float's element is the test process's own application, which
/// raises on the main actor, so nothing moves.
@Suite("Shown areas raise their floats (#3826)", .serialized)
@MainActor
struct ShownAreaFloatRaiseTests {
    private static let pid = ProcessInfo.processInfo.processIdentifier

    /// One screen split side by side: Spaces 1 and 4 left, 2 and 3
    /// right; 1 active with tile 1, the right area showing 2. Space
    /// 3 holds tile 3 and float 30, Space 4 tile 4 and float 40.
    private func makeCore() throws -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwidesk-\(UUID().uuidString)")
        )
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
        for (space, area) in [(1, 0), (2, 1), (3, 1), (4, 0)] {
            core.state.workspaces.ensureSpace(SpaceID(space))
            core.state.workspaces.assign(SpaceID(space), to: areas[area])
        }
        core.state.workspaces.activate(SpaceID(1))
        core.state.workspaces.show(SpaceID(2), on: areas[1])
        let members: [(UInt32, Int, Bool)] = [
            (1, 1, false), (3, 3, false), (30, 3, true),
            (4, 4, false), (40, 4, true),
        ]
        for (id, space, floating) in members {
            core.state.windows.upsert(window(id, floating: floating))
            core.state.workspaces.add(WindowID(id), to: SpaceID(space))
        }
        core.state.workspaces.focus(WindowID(1), in: SpaceID(1))
        let element = AXUIElementCreateApplication(Self.pid)
        core.eventLoop.elements[Self.pid] = [
            WindowID(30): element, WindowID(40): element,
        ]
        #expect(core.zOrderRaiseEchoes[WindowID(30)] == nil)
        return core
    }

    private func window(_ id: UInt32, floating: Bool) -> ManagedWindow {
        ManagedWindow(
            id: WindowID(id),
            pid: Self.pid,
            appName: "App",
            appBundleID: "com.example.app",
            title: "Title",
            frame: CGRect(x: 100, y: 100, width: 400, height: 300),
            isFloating: floating
        )
    }

    @Test("focus_spaces raises the float of the area it did not focus")
    func focusSpacesRaisesOtherArea() throws {
        let core = try makeCore()
        let reply = core.execute(
            "focus_spaces",
            args: [.string("1"), .string("3")]
        )
        #expect(reply.isSuccess)
        #expect(core.state.workspaces.activeSpace == SpaceID(1))
        #expect(core.zOrderRaiseEchoes[WindowID(30)] != nil)
        // Space 4 shows nowhere, so its float is not lifted.
        #expect(core.zOrderRaiseEchoes[WindowID(40)] == nil)
    }

    @Test("A shown Space's float gets a pass over its own tiles")
    func passReachesShownSpaces() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        let passes = core.floatRaisePasses(excluding: WindowID(1))
        #expect(passes.map(\.ids) == [[WindowID(30)]])
        #expect(passes.map(\.floor) == [[WindowID(3)]])
        // The focused Space's own targets, which the per-focus gate
        // and the empty-switch yield read, stay its own.
        #expect(core.floatLayerTargets().isEmpty)
        #expect(core.drawnFloatTargets().isEmpty)
    }

    /// Adds `id` to `space` with an element, so a pass can raise it.
    private func add(
        _ id: UInt32,
        floating: Bool,
        to space: Int,
        in core: KiwiCore
    ) {
        core.state.windows.upsert(window(id, floating: floating))
        core.state.workspaces.add(WindowID(id), to: SpaceID(space))
        core.eventLoop.elements[Self.pid]?[WindowID(id)] =
            AXUIElementCreateApplication(Self.pid)
    }

    @Test("The active Space's floats ride the last pass")
    func activeSpaceRidesTheLastPass() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        add(11, floating: false, to: 1, in: core)
        add(10, floating: true, to: 1, in: core)
        let passes = core.floatRaisePasses(excluding: WindowID(1))
        #expect(passes.map(\.ids) == [[WindowID(30)], [WindowID(10)]])
        #expect(passes.map(\.floor) == [[WindowID(3)], [WindowID(11)]])
    }

    /// The float holding the focus rides the active pass, even where
    /// it is a sticky one drawn in another area.
    @Test("A focused float rides the active pass alone")
    func focusedFloatRidesTheActivePass() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        add(31, floating: true, to: 3, in: core)
        core.state.windows.setSticky(WindowID(31), .display)
        let passes = core.floatRaisePasses(excluding: WindowID(31))
        #expect(passes.map(\.ids) == [[WindowID(30)], [WindowID(31)]])
    }

    @Test("A shown Space's floor leaves out the key window")
    func shownFloorSparesTheKeyWindow() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        add(32, floating: false, to: 3, in: core)
        core.state.workspaces.focus(WindowID(32), in: SpaceID(3))
        let passes = core.floatRaisePasses(excluding: WindowID(1))
        #expect(passes.map(\.floor) == [[WindowID(3)]])
    }

    @Test("A pass raises its maximized float first, lowest")
    func passRaisesMaximizedFirst() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        add(31, floating: true, to: 3, in: core)
        core.state.workspaces.withSpace(SpaceID(3)) {
            $0.maximized = Maximize(window: WindowID(31))
        }
        core.state.maximizedFloatReturn[WindowID(31)] = .init(
            pid: Self.pid,
            frame: CGRect(x: 100, y: 100, width: 400, height: 300)
        )
        try #require(
            core.state.workspaces[SpaceID(3)].flatMap {
                core.state.maximizedFloat(of: $0)
            } == WindowID(31)
        )
        let passes = core.floatRaisePasses(excluding: WindowID(1))
        #expect(
            passes.map(\.ids)
                == [[WindowID(31), WindowID(30)]]
        )
    }

    @Test("The landing raise lifts another area's float")
    func landingRaisesOtherArea() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        core.raiseLandingFloats(thenFocus: WindowID(1))
        #expect(core.zOrderRaiseEchoes[WindowID(30)] != nil)
        #expect(core.zOrderRaiseEchoes[WindowID(40)] == nil)
    }

    @Test("A screen on a full-screen Space gets no pass")
    func fullScreenScreenIsSkipped() throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        core.desktopMemory.readDisplayUUID = { _ in "UUID-WIDE" }
        core.desktopMemory.liveSpaceIsUser = { _ in false }
        #expect(core.floatRaisePasses(excluding: WindowID(1)).isEmpty)
    }

    @Test("A tile's focus lifts another area's float")
    func focusRaisesOtherArea() async throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        core.raiseFloatsAbove(afterFocusing: WindowID(1))
        let task = core.deferred.task(for: .floatRaise)
        #expect(task != nil)
        await task?.value
        #expect(core.zOrderRaiseEchoes[WindowID(30)] != nil)
    }

    /// The Desktop switch's arrival moves each area onto its Space
    /// (`showAreaSpaces`, held by `AreaDesktopMemoryTests`); the
    /// settle that follows is the door that lifts their floats.
    @Test("A Desktop switch's settle lifts another area's float")
    func desktopSettleRaisesOtherArea() async throws {
        let core = try makeCore()
        let areas = core.state.workspaces.placements(of: DisplayID(7))
            .map(\.id)
        core.state.workspaces.show(SpaceID(3), on: areas[1])
        core.desktopMemory.lastDesktopSpace = nil
        core.desktopSettle(ifStill: nil)
        let task = core.deferred.task(for: .floatRaise)
        #expect(task != nil)
        await task?.value
        #expect(core.zOrderRaiseEchoes[WindowID(30)] != nil)
        #expect(core.zOrderRaiseEchoes[WindowID(40)] == nil)
    }

    @Test("With no float shown, a tile's focus schedules no raise")
    func focusWithNoShownFloatIsFree() throws {
        let core = try makeCore()
        // The right area shows Space 2, which holds no float.
        core.raiseFloatsAbove(afterFocusing: WindowID(1))
        #expect(core.deferred.task(for: .floatRaise) == nil)
    }
}
