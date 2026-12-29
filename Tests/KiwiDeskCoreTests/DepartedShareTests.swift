import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A window that leaves the screen but not its Space keeps the
/// share set by hand and gets it back on return (#4236), through
/// the real event handler.
@Suite("A departed window keeps its share (#4236)", .serialized)
@MainActor
struct DepartedShareTests {
    private let one = SpaceID("1")
    private let two = WindowID(2)

    enum Departure: String, CaseIterable, Sendable {
        case minimize, hide
    }

    /// Windows 1–4 tiled in Space 1, window 1 focused.
    private func makeCore(_ mode: LayoutMode) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-share-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.setMode(one, mode)
        core.state.trackParams.newWindow = .ownTrack
        core.state.trackParams.newWindowPosition = .last
        for id: UInt32 in 1...4 {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.withSpace(one) {
            $0.windows = (1...4).map { WindowID(UInt32($0)) }
        }
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
    }

    private func roundTrip(
        _ core: KiwiCore,
        _ departure: Departure
    ) throws {
        switch departure {
        case .minimize:
            core.handle(.windowDestroyed(two, wasMinimized: true))
        case .hide:
            core.handle(.windowHidden(two))
        }
        try #require(
            core.state.workspaces[one]?.windows.contains(two) == false
        )
        core.handle(.windowCreated(window(2)))
        try #require(
            core.state.workspaces[one]?.windows.contains(two) == true
        )
    }

    @Test("a Stack window's weight", arguments: Departure.allCases)
    func stackWeight(_ departure: Departure) throws {
        let core = makeCore(.stack)
        core.state.workspaces.withSpace(one) { $0.stackWeights = [two: 1.5] }
        try roundTrip(core, departure)
        #expect(core.state.workspaces[one]?.stackWeights == [two: 1.5])
    }

    @Test("a Track column's width", arguments: Departure.allCases)
    func trackWidth(_ departure: Departure) throws {
        let core = makeCore(.track)
        try #require(core.state.workspaces[one]?.trackBreaks.count == 4)
        core.state.workspaces.withSpace(one) { $0.trackWeights = [two: 1.5] }
        try roundTrip(core, departure)
        #expect(core.state.workspaces[one]?.trackWeights == [two: 1.5])
    }

    @Test("a window's share of its Track", arguments: Departure.allCases)
    func shareInTrack(_ departure: Departure) throws {
        let core = makeCore(.track)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [WindowID(1), WindowID(4)]
            $0.stackWeights = [two: 1.5]
        }
        try roundTrip(core, departure)
        #expect(core.state.workspaces[one]?.stackWeights == [two: 1.5])
    }

    /// The first of two windows owns the split, so its place and the
    /// split's ratio return together or not at all.
    @Test("a BSP split's first window", arguments: Departure.allCases)
    func bspSplit(_ departure: Departure) throws {
        let core = makeCore(.bsp)
        for id: UInt32 in [3, 4] {
            core.state.apply(
                .windowDestroyed(WindowID(id), wasMinimized: true)
            )
        }
        core.state.workspaces.withSpace(one) {
            $0.windows = [two, WindowID(1)]
        }
        core.writeBspSplit(0.6, owner: two, sideBySide: true, for: one)
        try roundTrip(core, departure)
        #expect(core.state.workspaces[one]?.windows == [two, WindowID(1)])
        #expect(
            core.sessionRatios(of: one).bspSplits?.horizontal == [two: 0.6]
        )
    }

    /// The column's head and the window holding its width leave
    /// together; the width waits on the head's record.
    @Test("a whole hidden column keeps its width", arguments: [true, false])
    func hiddenColumn(_ headFirst: Bool) throws {
        let core = makeCore(.track)
        let three = WindowID(3)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [WindowID(1), two, WindowID(4)]
            $0.trackWeights = [two: 1.5]
        }
        core.handle(.windowHidden(two))
        try #require(
            core.state.workspaces[one]?.trackWeights == [three: 1.5]
        )
        core.handle(.windowHidden(three))
        #expect(core.state.workspaces[one]?.trackWeights == [:])
        for id: UInt32 in headFirst ? [2, 3] : [3, 2] {
            core.handle(.windowCreated(window(id)))
        }
        let space = try #require(core.state.workspaces[one])
        #expect(space.trackBreaks == [WindowID(1), two, WindowID(4)])
        #expect(space.trackWeights == [two: 1.5])
    }

    @Test("a reset drops a hidden window's share")
    func resetDropsIt() {
        let core = makeCore(.stack)
        core.state.workspaces.withSpace(one) { $0.stackWeights = [two: 1.5] }
        core.handle(.windowHidden(two))
        #expect(core.execute("reset_layout_sizing").isSuccess)
        core.handle(.windowCreated(window(2)))
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }

    @Test("a layout change drops a hidden window's share")
    func layoutChangeDropsIt() {
        let core = makeCore(.stack)
        core.state.workspaces.withSpace(one) { $0.stackWeights = [two: 1.5] }
        core.handle(.windowHidden(two))
        core.setSpaceMode(one, .bsp, keepingSizes: false)
        core.setSpaceMode(one, .stack, keepingSizes: false)
        core.handle(.windowCreated(window(2)))
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }
}
