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

    @Test("the raise takes the focus's raise doors")
    func raiseTakesTheDoor() throws {
        let raise = try body(
            "raiseTradedFloat",
            in: "KiwiCore+SwapFloatTrade.swift"
        )
        // The focus's own raise doors, which owe the raise while
        // tiles move, so a restore draining later cannot bury the
        // new float (#2284).
        #expect(
            raise.filter { !$0.isWhitespace }.contains(
                "if!raiseFloatsForFocusedFloat(){"
                    + "raiseFloatsAbove(afterFocusing:focus)}"
            )
        )
    }

    /// One Space: after the retile `commitSwap` runs, with the
    /// restore it arms, and the placement.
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
        // After `moveWindow` and the restores it arms.
        let arm = swap.range(of: "scheduleTrackZOrderRestoreIfOverflowing(")
        let raise = swap.range(of: "raiseTradedFloat(trade)")
        #expect(arm != nil && raise != nil)
        if let arm, let raise {
            #expect(arm.upperBound < raise.lowerBound)
        }
    }

    /// A follow names both windows in its switch's pass (#2887 ▸
    /// Ruling 6), as a plain move names them in its own.
    @Test("a follow names both windows in the switch's pass")
    func followNamesBoth() throws {
        let move = try body(
            "moveWindow",
            in: "KiwiCore+MoveWindow.swift"
        ).filter { !$0.isWhitespace }
        #expect(
            move.contains(
                "followSwitch(to:target,focusing:window,stateChange:changed,"
                    + "showing:lineup)"
            )
        )
        #expect(move.contains("retile(animated:true,stateChange:changed)"))
        let follow = try SourceScan.functionBody(
            of: "followSwitch",
            in: "KiwiCore+DisplayFocus.swift",
            under: "Commands"
        ).filter { !$0.isWhitespace }
        #expect(follow.contains("stateChange:stateChange"))
    }
}
