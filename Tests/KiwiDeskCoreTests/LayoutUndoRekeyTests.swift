import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Layout undo across a native-tab rekey (#3996): the stored steps
/// follow the window's new id, so the next undo finds its members
/// instead of clearing the Space's history.
@Suite("Layout undo across a native-tab rekey (#3996)", .serialized)
@MainActor
struct LayoutUndoRekeyTests {
    private let one = SpaceID("1")

    /// Windows 1–3 tiled in BSP Space 1, window 1 focused.
    private func makeCore() -> KiwiCore {
        let core = makeTestCore(
            configDirectory:
                testTemporaryDirectory
                .appendingPathComponent("kiwi-undo-rekey-\(UUID().uuidString)")
        )
        core.tiler.visibleBounds = { _ in
            CGRect(x: 0, y: 0, width: 1200, height: 800)
        }
        core.state.workspaces.ensureSpace(one)
        for id in UInt32(1)...3 {
            core.state.apply(
                .windowCreated(
                    ManagedWindow(id: WindowID(id), pid: 1, appName: "A")
                )
            )
        }
        core.state.workspaces.focus(WindowID(1), in: one)
        return core
    }

    private func order(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces[one]?.windows.map(\.raw) ?? []
    }

    @Test("swap, rekey a window, undo: the swap comes back")
    func rekeyKeepsHistory() {
        let core = makeCore()
        #expect(core.execute("swap", args: [.string("right")]).isSuccess)
        #expect(order(core) == [2, 1, 3])
        core.handle(.windowRekeyed(WindowID(1), WindowID(9)))
        #expect(order(core) == [2, 9, 3])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [9, 2, 3])
        #expect(core.execute("redo_layout").isSuccess)
        #expect(order(core) == [2, 9, 3])
    }

    @Test("a rekey inside an open act: its step still undoes")
    func rekeyInsideAnOpenAct() {
        let core = makeCore()
        core.recordingLayoutStep("act") {
            _ = core.execute("swap", args: [.string("right")])
            core.handle(.windowRekeyed(WindowID(1), WindowID(9)))
        }
        #expect(order(core) == [2, 9, 3])
        #expect(core.execute("undo_layout").isSuccess)
        #expect(order(core) == [9, 2, 3])
    }

    @Test("a rekey onto an id a step already names clears lazily")
    func rekeyOntoAMemberLeavesTheStep() {
        let side = SpaceArrangement(
            Space(id: one, mode: .bsp, windows: [WindowID(1), WindowID(2)]),
            sessionSizes: sizing
        )
        #expect(side.rekeyed(WindowID(1), to: WindowID(2)) == side)
    }

    @Test("a rekeyed arrangement moves every window-keyed field")
    func rekeyMovesEveryWindowField() {
        let old = WindowID(1)
        let new = WindowID(9)
        let other = WindowID(2)
        let label = ColumnID()
        func arrangement(_ id: WindowID) -> SpaceArrangement {
            var space = Space(
                id: one,
                mode: .track,
                windows: [id, other],
                stackWeights: [id: 2],
                trackBreaks: [id],
                handedBreaks: [id],
                trackWeights: [id: 1.5]
            )
            space.runSizes = [id: RunSize(share: 0.6, zone: 1)]
            space.sharedColumns = [id: label]
            var sizes = sizing
            var splits = BspSplitRatios()
            splits.set(0.3, of: id, sideBySide: true)
            splits.set(0.7, of: id, sideBySide: false)
            sizes.ratios.bspSplits = splits
            return SpaceArrangement(space, sessionSizes: sizes)
        }
        let rekeyed = arrangement(old).rekeyed(old, to: new)
        #expect(rekeyed == arrangement(new))
        // Every window-keyed field of the arrangement itself is
        // filled, so a new one reads empty here until the fixture
        // carries it and the equality above holds `rekeyed` to it.
        // The scan stops at `sessionSizes`, a struct: a new
        // window-keyed ratio there is `SessionRatios.bspSplits`'
        // note's.
        let keyed = Mirror(reflecting: rekeyed).children.filter {
            "\(type(of: $0.value))".contains("WindowID")
        }
        #expect(keyed.count >= 7)
        for child in keyed {
            let label = child.label ?? "?"
            #expect("\(child.value)" != "[:]", "\(label) unfilled")
            #expect("\(child.value)" != "[]", "\(label) unfilled")
        }
    }

    private let sizing = SpaceSizing(
        key: SessionSizingKey(desktop: nil, arrangement: nil),
        ratios: SessionRatios()
    )
}
