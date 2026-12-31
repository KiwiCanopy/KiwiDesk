import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// The fingers' travel and speed over one touch (#4515).
@Suite("Scroll finger travel (#4515)")
struct ScrollFingerTravelTests {
    @Test("The row waits for the slop, then takes it whole")
    func slop() {
        var travel = ScrollFingerTravel()
        #expect(travel.feed(CGVector(dx: -2, dy: 0), at: 0) == nil)
        #expect(travel.feed(CGVector(dx: -2, dy: 1), at: 0.01) == -4)
        // The first movement names the axis for the whole touch.
        #expect(travel.feed(CGVector(dx: -1, dy: 9), at: 0.02) == -1)
    }

    @Test("Speed is the last 50 ms, none after a rest")
    func speed() {
        var travel = ScrollFingerTravel()
        for step in 0...10 {
            _ = travel.feed(
                CGVector(dx: 10, dy: 0),
                at: Double(step) * 0.01
            )
        }
        #expect(abs(travel.speed(at: 0.1) - 1000) < 1)
        #expect(travel.speed(at: 0.2) == 0)
        #expect(ScrollFingerTravel().speed(at: 0) == 0)
    }
}
