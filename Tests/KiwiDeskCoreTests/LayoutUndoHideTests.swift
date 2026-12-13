import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Layout undo across a hide and its return (#3882), through the
/// real event handler: a hide leaves the stored steps as a minimize
/// does (#3878), and the return joins each step at its rank counted
/// among that step's windows, at the end past it.
@Suite("Layout undo across a hide (#3882)", .serialized)
@MainActor
struct LayoutUndoHideTests {
    private let one = SpaceID("1")

    /// Windows 1–`count` tiled in BSP Space 1, window 1 focused.
    private func makeCore(count: UInt32 = 3) -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-undo-hide-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        for id in 1...count {
            core.state.apply(.windowCreated(window(id)))
        }
        core.state.workspaces.focus(WindowID(1), in: one)
        return core
    }

    private func window(_ id: UInt32) -> ManagedWindow {
        ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
    }

    private func order(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces[one]?.windows.map(\.raw) ?? []
    }

    private func hide(_ core: KiwiCore, _ id: UInt32) {
        core.handle(.windowHidden(WindowID(id)))
    }

    private func unhide(_ core: KiwiCore, _ id: UInt32) {
        core.handle(.windowCreated(window(id)))
    }

    /// A close the compositor confirms: hosted nowhere.
    private func close(_ core: KiwiCore, _ id: UInt32) {
        core.desktopMemory.readWindowSpace = { _ in .gone }
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: false))
    }

    /// Swaps the focused window right.
    private func swapRight(_ core: KiwiCore) {
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
    }

    @Test("swap, hide a window, undo: the swap comes back")
    func hideKeepsHistory() {
        let core = makeCore()
        swapRight(core)
        #expect(order(core) == [2, 1, 3])
        hide(core, 3)
        #expect(order(core) == [2, 1])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1])
    }

    @Test("a returning window joins older steps at its rank")
    func unhideJoinsByRank() {
        let core = makeCore(count: 4)
        core.state.workspaces.focus(WindowID(3), in: one)
        swapRight(core)
        #expect(order(core) == [1, 2, 4, 3])
        hide(core, 2)
        #expect(order(core) == [1, 4, 3])
        unhide(core, 2)
        #expect(order(core) == [1, 2, 4, 3])
        // By rank in the swap's before, not by the spawn placement
        // after the focused 3.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3, 4])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [1, 2, 4, 3])
    }

    @Test("a rank past a step's end joins that step at the end")
    func rankPastTheEndGoesLast() {
        let core = makeCore(count: 4)
        swapRight(core)
        #expect(order(core) == [2, 1, 3, 4])
        hide(core, 4)
        close(core, 3)
        #expect(order(core) == [2, 1])
        unhide(core, 4)
        #expect(order(core) == [2, 1, 4])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 4])
    }

    @Test("Hide Others: every window leaves, every return rejoins")
    func hideOthersKeepsHistory() {
        let core = makeCore(count: 4)
        swapRight(core)
        hide(core, 3)
        hide(core, 4)
        #expect(order(core) == [2, 1])
        // Undone and redone while hidden, so no step can read the
        // returns as the arrangement it left.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
        #expect(core.execute("redo_layout").isSuccess)
        unhide(core, 3)
        unhide(core, 4)
        #expect(order(core) == [2, 1, 3, 4])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3, 4])
    }

    @Test("a window closed while hidden leaves the history intact")
    func closedWhileHidden() {
        let core = makeCore()
        swapRight(core)
        hide(core, 3)
        close(core, 3)
        #expect(order(core) == [2, 1])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
    }

    @Test("an open while hidden: the top step still meets live")
    func openWhileHidden() {
        let core = makeCore()
        swapRight(core)
        hide(core, 3)
        core.state.workspaces.focus(WindowID(1), in: one)
        unhide(core, 4)
        #expect(order(core) == [2, 1, 4])
        // 4 has no rank, so live passes it over: 3 goes last.
        unhide(core, 3)
        #expect(order(core) == [2, 1, 4, 3])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 4, 3, 2])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1, 4, 3])
    }

    /// `makeCore(count:)` in a Scrolling row, where a swap moves
    /// one slot, with the mode switch's step cleared.
    private func makeRow(count: UInt32) -> KiwiCore {
        let core = makeCore(count: count)
        core.execute("set_mode", args: [.string("1"), .string("scrolling")])
        core.layoutHistory.history = LayoutUndoStacks()
        return core
    }

    @Test("a swap while hidden: the top step takes the live slot")
    func swapWhileHidden() {
        let core = makeRow(count: 4)
        swapRight(core)
        #expect(order(core) == [2, 1, 3, 4])
        hide(core, 3)
        // Past the quiet gap, so the second swap is its own step.
        let later = core.wallClock().addingTimeInterval(5)
        core.wallClock = { later }
        core.state.workspaces.focus(WindowID(4), in: one)
        #expect(core.execute("swap", args: [.string("left")]).isSuccess)
        #expect(order(core) == [2, 4, 1])
        // Rank 2 goes before 4, ranked 3: index 1, not 2.
        unhide(core, 3)
        #expect(order(core) == [2, 3, 4, 1])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [2, 1, 3, 4])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2, 3, 4])
    }

    @Test("returns out of rank order keep the history")
    func returnsOutOfOrder() {
        let core = makeRow(count: 4)
        core.state.workspaces.focus(WindowID(4), in: one)
        #expect(core.execute("swap", args: [.string("left")]).isSuccess)
        #expect(order(core) == [1, 2, 4, 3])
        hide(core, 1)
        hide(core, 2)
        // 2, rank 1, goes before 4, ranked 2: index 0, not 1.
        unhide(core, 2)
        #expect(order(core) == [2, 4, 3])
        unhide(core, 1)
        #expect(order(core) == [1, 2, 4, 3])
        // The older side, 3 4 with both gone, takes 2 at rank 1,
        // then 1 at rank 0.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 3, 2, 4])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [1, 2, 4, 3])
    }

    @Test("every departure but a Desktop's vanish leaves the steps")
    func onlyAVanishStays() {
        #expect(WindowGoneReason.closed.leavesStoredSteps)
        #expect(WindowGoneReason.minimized.leavesStoredSteps)
        #expect(WindowGoneReason.hidden.leavesStoredSteps)
        #expect(!WindowGoneReason.vanished.leavesStoredSteps)
    }

    @Test("a hidden window's BSP split stays in the steps")
    func hideKeepsTheSplit() {
        let core = makeCore()
        let splits = { core.sessionRatios(of: one).bspSplits }
        core.state.apply(.windowFocused(WindowID(1)))
        core.execute("resize", args: [.string("x"), .number(200)])
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) != nil)
        core.state.apply(.windowFocused(WindowID(2)))
        #expect(core.execute("swap", args: [.string("down")]).isSuccess)
        #expect(order(core) == [1, 3, 2])
        let kept = splits()
        hide(core, 1)
        #expect(splits() == kept)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [2, 3])
        // The resize step stays and takes 1's split back.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) == nil)
    }
}
