import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// A close ends the hand-set sizes that divide nothing any more
/// (#4236), through the real event handler, whichever window closes.
@Suite("A close ends empty hand-set sizes (#4236)", .serialized)
@MainActor
struct EmptySizeCloseTests {
    private let one = SpaceID("1")

    private func makeCore(
        _ mode: LayoutMode,
        count: UInt32 = 2
    ) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-empty-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 2400, height: 1600)
        }
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.state.workspaces.ensureSpace(one)
        core.state.workspaces.setMode(one, mode)
        core.state.trackParams.newWindow = .ownTrack
        core.state.trackParams.newWindowPosition = .last
        for id in 1...count {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.withSpace(one) {
            $0.windows = (1...count).map { WindowID($0) }
        }
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
    }

    private func close(_ core: KiwiCore, _ id: UInt32) {
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: false))
    }

    private func resizeAll(_ core: KiwiCore) {
        core.writeBspSplit(0.6, owner: WindowID(1), sideBySide: true, for: one)
        core.writeSplitRatioH(0.6, for: one)
        core.writeMasterRatio(0.7, for: one)
        core.writeSlotSize(.fraction(0.4), for: one)
        core.writeGridWeights([1, 2], axis: "x", for: one)
    }

    @Test("the last two: either close ends all", arguments: [1, 2])
    func eitherCloseEndsAll(_ closed: UInt32) {
        for mode in LayoutMode.allCases {
            let core = makeCore(mode)
            resizeAll(core)
            core.state.workspaces.withSpace(one) {
                $0.stackWeights = [WindowID(3 - closed): 1.5]
                if mode == .track {
                    $0.trackWeights = [WindowID(3 - closed): 1.5]
                }
            }
            close(core, closed)
            #expect(core.sessionRatios(of: one) == SessionRatios())
            #expect(core.state.workspaces[one]?.stackWeights == [:])
            #expect(core.state.workspaces[one]?.trackWeights == [:])
        }
    }

    @Test("one of three closes: the other sizes stay")
    func otherSizesStay() {
        let core = makeCore(.bsp, count: 3)
        resizeAll(core)
        close(core, 3)
        let left = core.sessionRatios(of: one)
        #expect(left.bspSplits?.horizontal == [WindowID(1): 0.6])
        #expect(left.splitRatioH == 0.6)
        #expect(left.gridColumnWeights == [1, 2])
    }

    @Test("a hidden window still divides")
    func hiddenWindowHolds() {
        let core = makeCore(.bsp, count: 3)
        resizeAll(core)
        core.handle(.windowHidden(WindowID(3)))
        close(core, 2)
        #expect(
            core.sessionRatios(of: one).bspSplits?.horizontal
                == [WindowID(1): 0.6]
        )
    }

    @Test("a window floated by detection holds nothing")
    func detectedFloatHoldsNothing() {
        let core = makeCore(.bsp, count: 3)
        resizeAll(core)
        core.state.windows.setFloating(WindowID(3), true)
        close(core, 2)
        #expect(core.sessionRatios(of: one) == SessionRatios())
    }

    @Test("a hand float still divides")
    func handFloatHolds() {
        let core = makeCore(.bsp, count: 3)
        resizeAll(core)
        core.state.floatByHand(WindowID(3))
        close(core, 2)
        #expect(core.sessionRatios(of: one).splitRatioH == 0.6)
    }

    /// The swap survives window 3's close as a step; the weight that
    /// close ended must be gone from it.
    @Test("undo after the close brings no ended size back")
    func undoKeepsItEnded() throws {
        let core = makeCore(.stack, count: 3)
        core.state.workspaces.focus(WindowID(1), in: one)
        core.state.workspaces.withSpace(one) {
            $0.stackWeights = [WindowID(2): 2]
        }
        try #require(core.execute("swap", args: [.string("right")]).isSuccess)
        close(core, 3)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
        let row = core.state.workspaces[one]?.windows
        #expect(core.execute("undo_layout").isSuccess)
        #expect(core.state.workspaces[one]?.windows != row)
        #expect(core.state.workspaces[one]?.stackWeights == [:])
    }

    /// Two columns become one with no window leaving; the width comes
    /// back with the step that held it.
    @Test("moving the last window out of a column ends the width")
    func mergedColumnEndsTheWidth() throws {
        let core = makeCore(.track, count: 2)
        core.state.workspaces.withSpace(one) {
            $0.trackBreaks = [WindowID(1), WindowID(2)]
            $0.trackWeights = [WindowID(1): 1.5]
        }
        core.state.workspaces.focus(WindowID(2), in: one)
        try #require(
            core.execute("move_to_track", args: [.string("prev")]).isSuccess
        )
        try #require(
            core.state.workspaces[one]?.trackBreaks == [WindowID(1)]
        )
        #expect(core.state.workspaces[one]?.trackWeights == [:])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(
            core.state.workspaces[one]?.trackWeights == [WindowID(1): 1.5]
        )
    }
}
