import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// What a float trade refuses (#2887 ▸ Ruling 2): a float
/// `make_tiled` would not tile, with that verb's answer; a sticky
/// side; and two floats, which hold no slot to hand over. The
/// fixture is `SwapFloatTradeTests`'.
@Suite("a float trade's refusals (#2887)", .serialized)
@MainActor
struct SwapFloatTradeRefusalTests {
    private func row(_ core: KiwiCore) -> [UInt32] {
        core.state.workspaces[SwapFloatTradeTests.one]?.windows
            .map(\.raw) ?? []
    }

    @Test("a float detection floats is refused as make_tiled is")
    func detectionFloatRefused() {
        let core = SwapFloatTradeTests.makeCore()
        core.eventLoop.detectedFloating[WindowID(3)] = .floats(.panel)
        let response = core.execute("swap", args: [.number(3)])
        #expect(response.error == AutoFloatReason.panel.failure)
        #expect(row(core) == [1, 2, 3])
        #expect(core.state.windows[WindowID(2)]?.isFloating == false)
    }

    @Test("an out pocket window is refused as make_tiled is")
    func pocketRefused() {
        let core = SwapFloatTradeTests.makeCore()
        core.state.markPocketWindow(WindowID(3))
        let response = core.execute("swap", args: [.number(3)])
        #expect(response.error == AutoFloatReason.pocket.failure)
        #expect(row(core) == [1, 2, 3])
    }

    @Test("a float rule tiles over its rule, as make_tiled does")
    func ruleFloatTrades() {
        let core = SwapFloatTradeTests.makeCore()
        core.eventLoop.detectedFloating[WindowID(3)] = .floats(.rule)
        #expect(core.execute("swap", args: [.number(3)]).isSuccess)
        #expect(core.state.tilesOverRule(WindowID(3)))
        #expect(core.state.windows[WindowID(3)]?.isFloating == false)
    }

    @Test("a sticky side is refused in one Space too")
    func stickyRefused() {
        let core = SwapFloatTradeTests.makeCore()
        core.state.windows.setSticky(WindowID(3), .global)
        let response = core.execute("swap", args: [.number(3)])
        #expect(response.error == "sticky window 3 cannot change Space")
        #expect(row(core) == [1, 2, 3])
    }

    @Test("two floats are refused")
    func twoFloatsRefused() {
        let core = SwapFloatTradeTests.makeCore()
        let response = core.execute(
            "swap",
            args: [.number(3), .number(6)]
        )
        #expect(response.error == "floating window 3 cannot be swapped")
        #expect(
            core.state.workspaces.space(of: WindowID(3))
                == SwapFloatTradeTests.one
        )
    }
}
