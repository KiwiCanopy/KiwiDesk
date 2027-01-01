import AppKit
import Testing

@testable import KiwiDeskCore

/// When a cell plate is stacked over its window (#4586): an app that
/// retitles all the time costs no WindowServer order, and the pass
/// after it still ends with the plate above its window. The order is
/// recorded, so no panel orders in.
@Suite("A cell plate's stacking (#4586)", .serialized)
@MainActor
struct CellPlateOrderTests {
    private let plated = WindowID(3)

    /// The plate's orders and the window's raises, in turn.
    @MainActor
    private final class Stack {
        var log: [String] = []
    }

    private func makeCore(_ stack: Stack) throws -> KiwiCore {
        let core = makeTestCore()
        core.onLog = { _ in }
        core.plateOverlay.ordersPanels = true
        core.plateOverlay.reduceMotion = { true }
        core.plateOverlay.orderPanel = { _, above in
            stack.log.append("plate over \(above)")
        }
        core.state.apply(
            .windowCreated(
                ManagedWindow(id: plated, pid: 900_500, appName: "App")
            )
        )
        try stand(core, x: 720)
        core.updateCellPlates(animated: false)
        #expect(stack.log == ["plate over 3"])
        stack.log = []
        return core
    }

    private func stand(_ core: KiwiCore, x: CGFloat) throws {
        let space = try #require(core.state.workspaces.space(of: plated))
        core.tiler.cellPlates = [
            space: [plated: CGRect(x: x, y: 425, width: 720, height: 400)]
        ]
        core.tiler.plateLedger.states[plated] = .parked
    }

    private func retitle(_ core: KiwiCore, _ title: String) {
        core.handle(.windowTitleChanged(plated, title))
        core.runBarTitleRefresh()
    }

    @Test("A new title or fill alone stacks nothing")
    func faceAloneStacksNothing() throws {
        let stack = Stack()
        let core = try makeCore(stack)
        retitle(core, "One")
        retitle(core, "Two")
        #expect(core.plateOverlay.plates[plated]?.spec.title == "Two")
        let fill = core.execute(
            "kiwishelf.set_fill_color",
            args: [.string("#335577")]
        )
        #expect(fill.isSuccess)
        #expect(core.plateOverlay.plates[plated]?.spec.fill == "#335577")
        #expect(stack.log.isEmpty)
    }

    @Test("The pass after a raise stacks the plate over its window")
    func passStacksOverARaisedWindow() throws {
        let stack = Stack()
        let core = try makeCore(stack)
        stack.log.append("window raised")
        retitle(core, "One")
        #expect(stack.log == ["window raised"])
        core.updateCellPlates(animated: false)
        #expect(stack.log == ["window raised", "plate over 3"])
        core.updateCellPlates(animated: false)
        #expect(stack.log.count == 2, "paid once")
    }

    @Test("A pass that brings the new title itself stacks the plate")
    func passWithAChangedTitleStacks() throws {
        let stack = Stack()
        let core = try makeCore(stack)
        stack.log.append("window raised")
        core.state.apply(.windowTitleChanged(plated, "One"))
        core.updateCellPlates(animated: false)
        #expect(stack.log == ["window raised", "plate over 3"])
    }

    @Test("A plate whose cell moved is stacked once")
    func movedPlateIsStacked() throws {
        let stack = Stack()
        let core = try makeCore(stack)
        try stand(core, x: 0)
        core.updateCellPlates(animated: false)
        core.updateCellPlates(animated: false)
        #expect(stack.log == ["plate over 3"])
    }
}
