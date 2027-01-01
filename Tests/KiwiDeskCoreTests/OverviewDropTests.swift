import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Dropping picked-up windows on another one (#4528).
@Suite("Overview drop (#4528)", .serialized)
@MainActor
struct OverviewDropTests {
    private static let one = SpaceID("1")
    private static let two = SpaceID("2")

    /// Space 1 (active): 1, 2, 3 focused. Space 2: 4, 5.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-drop-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 25, width: 1440, height: 875)
        }
        for raw in [UInt32(1), 2, 3] {
            core.state.apply(.windowCreated(window(raw)))
        }
        for raw in [UInt32(4), 5] {
            core.state.windows.upsert(window(raw))
            core.state.workspaces.add(id(raw), to: Self.two)
        }
        core.state.workspaces.focus(id(3), in: Self.one)
        return core
    }

    private func window(_ raw: UInt32) -> ManagedWindow {
        ManagedWindow(id: id(raw), pid: 9_002, appName: "A")
    }

    private func id(_ raw: UInt32) -> WindowID { WindowID(910_000 + raw) }

    private func row(_ core: KiwiCore, _ space: SpaceID) -> [UInt32] {
        (core.state.workspaces[space]?.windows ?? []).map {
            $0.raw - 910_000
        }
    }

    private func drop(
        _ core: KiwiCore,
        _ windows: [UInt32],
        _ side: NeighborSide,
        _ target: UInt32,
        in space: SpaceID = two,
        follow: Bool = false
    ) -> [KiwiCore.OverviewDropFailure] {
        core.overviewDrop(
            windows.map(id),
            at: .init(id(target), side),
            in: space,
            follow: follow
        )
    }

    private func landing(
        _ core: KiwiCore,
        _ window: UInt32,
        _ side: NeighborSide,
        _ target: UInt32,
        in space: SpaceID
    ) -> KiwiCore.OverviewLanding {
        core.overviewLanding(
            id(window),
            at: .init(id(target), side),
            in: space
        )
    }

    @Test(
        "several land in pick order on either side, in one undo step",
        arguments: [
            (NeighborSide.before, [UInt32(4), 3, 1, 5]),
            (.after, [4, 5, 3, 1]),
        ],
        [false, true]
    )
    func several(
        _ landing: (side: NeighborSide, row: [UInt32]),
        follow: Bool
    ) {
        let core = makeCore()
        #expect(drop(core, [3, 1], landing.side, 5, follow: follow).isEmpty)
        #expect(row(core, Self.two) == landing.row)
        #expect(row(core, Self.one) == [2])
        #expect(
            core.state.workspaces.activeSpace == (follow ? Self.two : Self.one)
        )
        if follow { #expect(core.focusedWindowID == id(3)) }
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
        #expect(row(core, Self.two) == [4, 5])
    }

    @Test("a refused window stays with its reason, the others go")
    func refused() {
        let core = makeCore()
        var full = window(1)
        full.isFullscreen = true
        core.state.windows.upsert(full)
        let failures = drop(core, [1, 2], .after, 4)
        #expect(failures.map(\.window) == [id(1)])
        guard case .fullScreenKeepsSpace = failures.first?.reason else {
            Issue.record("\(failures)")
            return
        }
        #expect(row(core, Self.one) == [1, 3])
        #expect(row(core, Self.two) == [4, 2, 5])
    }

    /// The Space the target is in is no refusal for a reorder.
    @Test("within one Space it reorders, and one that stands there stays")
    func reorders() {
        let core = makeCore()
        #expect(landing(core, 3, .before, 1, in: Self.one) == .beside)
        #expect(landing(core, 2, .after, 1, in: Self.one) == .stays)
        #expect(drop(core, [3], .before, 1, in: Self.one).isEmpty)
        #expect(row(core, Self.one) == [3, 1, 2])
        #expect(landing(core, 3, .before, 1, in: Self.one) == .stays)
    }

    @Test("the target among them stays, sticky or not")
    func targetAmongThem() {
        let core = makeCore()
        var sticky = window(3)
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        #expect(drop(core, [3, 1], .after, 3, in: Self.one).isEmpty)
        #expect(row(core, Self.one) == [2, 3, 1])
    }

    @Test("a float moves into the Space, and has no place in its own")
    func floats() {
        let core = makeCore()
        var float = window(1)
        float.isFloating = true
        core.state.windows.upsert(float)
        #expect(landing(core, 1, .after, 2, in: Self.one) == .stays)
        #expect(landing(core, 1, .before, 5, in: Self.two) == .inSpace)
        #expect(landing(core, 2, .before, 5, in: Self.two) == .beside)
        #expect(drop(core, [1, 2], .before, 5).isEmpty)
        #expect(Set(row(core, Self.two)) == [1, 2, 4, 5])
        #expect(
            row(core, Self.two).filter { $0 != 1 } == [4, 2, 5]
        )
    }

    /// Floats among the tiles are left behind nowhere, and the tiles
    /// keep their order around them (#4528).
    @Test(
        "a mixed set goes as a whole, the tiles next to the target",
        arguments: [
            [UInt32(1), 3, 2], [3, 1, 2], [3, 2, 1],
        ],
        [false, true]
    )
    func mixed(_ picked: [UInt32], follow: Bool) throws {
        let core = makeCore()
        let place = CGRect(x: 320, y: 240, width: 500, height: 400)
        float(core, 1, at: place)
        #expect(drop(core, picked, .before, 5, follow: follow).isEmpty)
        #expect(row(core, Self.two).filter { $0 != 1 } == [4, 3, 2, 5])
        #expect(row(core, Self.two).contains(1))
        #expect(row(core, Self.one).isEmpty)
        let float = try #require(core.state.windows[id(1)])
        #expect(float.isFloating)
        #expect(float.frame == place)
        if follow { #expect(core.focusedWindowID == id(picked[0])) }
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
        #expect(row(core, Self.two) == [4, 5])
        #expect(core.state.windows[id(1)]?.isFloating == true)
    }

    @Test("floats alone go into the Space as they are")
    func floatsOnly() {
        let core = makeCore()
        let places = [
            UInt32(1): CGRect(x: 100, y: 90, width: 300, height: 200),
            2: CGRect(x: 600, y: 300, width: 400, height: 300),
        ]
        for (raw, place) in places { float(core, raw, at: place) }
        #expect(drop(core, [2, 1], .after, 4).isEmpty)
        #expect(Set(row(core, Self.two)) == [1, 2, 4, 5])
        #expect(row(core, Self.two).filter { $0 > 3 } == [4, 5])
        for (raw, place) in places {
            #expect(core.state.windows[id(raw)]?.frame == place)
            #expect(core.state.windows[id(raw)]?.isFloating == true)
        }
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
    }

    @Test("within their own Space the floats stay, the tiles reorder")
    func mixedAtHome() {
        let core = makeCore()
        let place = CGRect(x: 320, y: 240, width: 500, height: 400)
        float(core, 1, at: place)
        #expect(drop(core, [1, 3], .before, 2, in: Self.one).isEmpty)
        #expect(row(core, Self.one).filter { $0 != 1 } == [3, 2])
        #expect(core.state.windows[id(1)]?.frame == place)
    }

    @Test("a Space without tiling takes them all in")
    func withoutTiling() {
        let core = makeCore()
        #expect(
            core.execute(
                "set_mode",
                args: [.string(Self.two.raw), .string("floating")]
            ).isSuccess
        )
        let place = CGRect(x: 320, y: 240, width: 500, height: 400)
        float(core, 1, at: place)
        #expect(landing(core, 2, .before, 5, in: Self.two) == .inSpace)
        #expect(drop(core, [2, 1, 3], .before, 5).isEmpty)
        #expect(Set(row(core, Self.two)) == [1, 2, 3, 4, 5])
        #expect(core.state.windows[id(1)]?.frame == place)
        #expect(core.state.windows[id(2)]?.isFloating == false)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
    }

    private func float(_ core: KiwiCore, _ raw: UInt32, at place: CGRect) {
        var float = window(raw)
        float.isFloating = true
        float.frame = place
        core.state.windows.upsert(float)
    }

    /// Carried while its app closed it.
    @Test("a window gone meanwhile is filed nowhere")
    func gone() {
        let core = makeCore()
        core.state.apply(.windowDestroyed(id(1), wasMinimized: false))
        #expect(landing(core, 1, .after, 5, in: Self.two) == .gone)
        #expect(
            drop(core, [1, 2], .after, 5)
                == [.init(window: id(1), reason: nil)]
        )
        #expect(row(core, Self.two) == [4, 5, 2])
    }

    @Test("a target gone meanwhile still lets them into its Space")
    func targetGone() {
        let core = makeCore()
        core.state.apply(.windowDestroyed(id(5), wasMinimized: false))
        #expect(landing(core, 1, .after, 5, in: Self.two) == .inSpace)
        #expect(drop(core, [1, 2], .after, 5, follow: true).isEmpty)
        #expect(row(core, Self.two) == [4, 1, 2])
        #expect(core.focusedWindowID == id(1))
    }

    /// Window 4 is drawn in Space 1 and filed in Space 2.
    @Test("beside a visitor they go into the Space it is drawn in")
    func visitor() {
        let core = makeCore()
        var sticky = window(4)
        sticky.stickyScope = .global
        core.state.windows.upsert(sticky)
        #expect(landing(core, 5, .after, 4, in: Self.one) == .inSpace)
        #expect(drop(core, [5], .after, 4, in: Self.one).isEmpty)
        #expect(Set(row(core, Self.one)) == [1, 2, 3, 5])
        #expect(row(core, Self.two) == [4])
    }

    /// The picture is older than the move that took 5 away.
    @Test("beside a window that left they go into the Space shown")
    func targetLeft() {
        let core = makeCore()
        #expect(landing(core, 4, .after, 5, in: Self.one) == .inSpace)
        #expect(drop(core, [4], .after, 5, in: Self.one).isEmpty)
        #expect(Set(row(core, Self.one)) == [1, 2, 3, 4])
        #expect(row(core, Self.two) == [5])
    }

    @Test("from several Spaces it is one undo step as well")
    func origins() {
        let core = makeCore()
        let three = SpaceID("3")
        core.state.windows.upsert(window(6))
        core.state.workspaces.add(id(6), to: three)
        #expect(drop(core, [1, 4], .after, 6, in: three).isEmpty)
        #expect(row(core, three) == [6, 1, 4])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
        #expect(row(core, Self.two) == [4, 5])
        #expect(row(core, three) == [6])
    }

    @Test("without a slot they go into the Space together, in order")
    func intoSpace() {
        let core = makeCore()
        #expect(
            core.overviewDrop(
                [id(3), id(1)],
                at: nil,
                in: Self.two,
                follow: false
            )
            .isEmpty
        )
        #expect(row(core, Self.two) == [4, 5, 3, 1])
        #expect(core.overviewLanding(id(2), at: nil, in: Self.one) == .stays)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(row(core, Self.one) == [1, 2, 3])
    }

    @Test("a swap trades the places, and the shown Space stays")
    func swaps() {
        let core = makeCore()
        #expect(core.focusedWindowID == id(3))
        #expect(core.overviewSwapRefusal(id(1), id(5)) == nil)
        #expect(core.overviewSwap(id(1), id(5)))
        #expect(row(core, Self.one) == [5, 2, 3])
        #expect(row(core, Self.two) == [4, 1])
        #expect(core.state.workspaces.activeSpace == Self.one)
        // What comes into the active Space takes its focus (#1518).
        #expect(core.focusedWindowID == id(5))
        #expect(core.overviewSwapRefusal(id(1), id(1)) == .yours)
    }
}
