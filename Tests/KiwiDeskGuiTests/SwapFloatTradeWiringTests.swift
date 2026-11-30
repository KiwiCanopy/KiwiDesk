import Foundation
import Testing

/// A float trade's raise (#2887 ▸ Ruling 7): the float tier lifted
/// once over the tiled plane after the trade's retile, so the new
/// float never sits under it. No fixture holds an AX element, so
/// the raise sequence returns before it raises anything and no
/// behaviour suite can see the call go: the wiring is the guard.
@Suite("A float trade raises the float tier (#2887)")
struct SwapFloatTradeWiringTests {
    private func body(_ function: String, in file: String) throws -> String {
        try SourceScan.functionBody(
            of: function,
            in: file,
            under: "Commands"
        )
    }

    @Test("the raise is the float tier's own door")
    func raiseTakesTheDoor() throws {
        let raise = try body(
            "raiseTradedFloat",
            in: "KiwiCore+SwapFloatTrade.swift"
        )
        #expect(raise.contains("raiseFloatsAndSticky(thenFocus:"))
    }

    /// One Space: after the retile `commitSwap` runs and the
    /// placement, so the raise lifts the window at its frame.
    @Test("a trade in one Space raises after its retile")
    func sameSpaceRaisesLast() throws {
        let commit = try body(
            "commitFloatTrade",
            in: "KiwiCore+SwapFloatTrade.swift"
        )
        let swap = commit.range(of: "commitSwap(")
        let raise = commit.range(of: "raiseTradedFloat(")
        #expect(swap != nil && raise != nil)
        if let swap, let raise {
            #expect(swap.upperBound < raise.lowerBound)
        }
    }

    /// Across Spaces a follow's landing raises through
    /// `followSwitch`; every other trade raises after `moveWindow`'s
    /// retile.
    @Test("a trade across Spaces raises unless it follows")
    func acrossRaisesUnlessFollowing() throws {
        let swap = try body(
            "swapWindows",
            in: "KiwiCore+SwapCommand.swift"
        )
        #expect(
            swap.contains(
                "if let trade, focus != .follows { raiseTradedFloat(trade) }"
            )
        )
        let move = swap.range(of: "moveWindow(")
        let raise = swap.range(of: "raiseTradedFloat(trade)")
        if let move, let raise {
            #expect(move.upperBound < raise.lowerBound)
        }
    }
}
