import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Layout undo across a minimize and an un-minimize (#3878),
/// through the real event handler: a minimize leaves the stored
/// steps as a close does, and an un-minimize joins them by its
/// placement as an open does (#3601).
@Suite("Layout undo across a minimize (#3878)", .serialized)
@MainActor
struct LayoutUndoMinimizeTests {
    private let one = SpaceID("1")

    /// Windows 1–3 tiled in BSP Space 1, window 1 focused, each new
    /// window placed after the focused one.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-undo-min-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        for id: UInt32 in 1...3 {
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

    private func minimize(_ core: KiwiCore, _ id: UInt32) {
        core.handle(.windowDestroyed(WindowID(id), wasMinimized: true))
    }

    /// Swaps window 1 right: 2 1 3, focus still on 1.
    private func swap(_ core: KiwiCore) {
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(order(core) == [2, 1, 3])
    }

    @Test("swap, minimize a window, undo: the swap comes back")
    func minimizeKeepsHistory() {
        let core = makeCore()
        swap(core)
        minimize(core, 3)
        #expect(order(core) == [2, 1])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 2])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1])
    }

    @Test("a minimize that empties the last step drops it")
    func minimizeDropsEmptiedStep() {
        let core = makeCore()
        swap(core)
        minimize(core, 1)
        #expect(order(core) == [2, 3])
        #expect(
            core.layoutHistory.history.candidate(.undo, of: one) == .empty
        )
    }

    @Test("an un-minimized window joins older steps by its placement")
    func unminimizeJoinsByPlacement() {
        let core = makeCore()
        swap(core)
        minimize(core, 3)
        // 3 comes back after the focused 1: 2 1 3.
        core.state.workspaces.focus(WindowID(1), in: one)
        core.handle(.windowCreated(window(3)))
        #expect(order(core) == [2, 1, 3])
        // In the swap's before it sits after 1 too, not at its old
        // place at the end.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [1, 3, 2])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 1, 3])
    }

    @Test("a minimized window's BSP split stays in the steps")
    func minimizeKeepsTheSplit() {
        let core = makeCore()
        let splits = { core.sessionRatios(of: one).bspSplits }
        core.state.apply(.windowFocused(WindowID(1)))
        core.execute("resize", args: [.string("x"), .number(200)])
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) != nil)
        // Swap 2 down with 3: 1 3 2.
        core.state.apply(.windowFocused(WindowID(2)))
        #expect(core.execute("swap", args: [.string("down")]).isSuccess)
        #expect(order(core) == [1, 3, 2])
        let kept = splits()
        minimize(core, 1)
        // The live store keeps 1's split for its return.
        #expect(splits() == kept)
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [2, 3])
        // The resize step stays: undo takes 1's split back for its
        // return, though nothing on screen moves.
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [2, 3])
        #expect(splits()?.ratio(of: WindowID(1), sideBySide: true) == nil)
    }
}
