import Foundation
import Testing

@testable import KiwiDeskCore

/// A drain lane is judged against its own floor alone (#3826): a
/// shown Space's float over its own tiles is in place whatever
/// another screen's tiles do, and one under them is raised.
@Suite("Z-order drain lanes (#3826)")
struct ZOrderDrainLaneTests {
    private let otherTile = WindowID(1)
    private let float = WindowID(30)
    private let ownTile = WindowID(3)

    private func run(_ order: [WindowID]) -> [WindowID] {
        let server = FakeWindowServer(order: order)
        var drain = server.restoreDrain(above: [otherTile])
        drain.lanes = [.init(order: [float], floor: [ownTile])]
        return drain.run([])
    }

    @Test("A float above its own tiles is left alone")
    func inPlaceIsLeft() {
        #expect(run([otherTile, float, ownTile]).isEmpty)
    }

    @Test("A float under its own tile is raised")
    func buriedIsRaised() {
        #expect(run([ownTile, float, otherTile]) == [float])
    }
}
