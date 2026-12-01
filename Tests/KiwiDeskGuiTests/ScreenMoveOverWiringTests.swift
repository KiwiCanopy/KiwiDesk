import Foundation
import Testing

/// A row swap's move-over (#3756) reorders both rows, as the trade
/// it stands in for does, so it arms that trade's z-order restores
/// after the move's retile (#150, #193, #153). Held by spelling: no
/// fixture lays out an overflowing row across two screens.
@Suite("A row swap's move-over arms the trade's restores (#3756)")
struct ScreenMoveOverWiringTests {
    @Test("both restores arm after the move")
    func armsAfterTheMove() throws {
        let body = try SourceScan.functionBody(
            of: "moveOverScreens",
            in: "KiwiCore+ScreenMoveOver.swift",
            under: "Commands"
        )
        let move = body.range(of: "moveToScreen(")
        let arms = [
            "scheduleScrollingZOrderRestoreIfOverflowing()",
            "scheduleTrackZOrderRestoreIfOverflowing()",
        ].map { body.range(of: $0) }
        #expect(move != nil)
        for arm in arms {
            #expect(arm != nil)
            if let move, let arm {
                #expect(move.upperBound < arm.lowerBound)
            }
        }
    }
}
