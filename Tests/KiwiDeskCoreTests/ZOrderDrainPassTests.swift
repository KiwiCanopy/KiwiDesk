import Foundation
import Testing

@testable import KiwiDeskCore

/// Each pass of a drain is judged against its own floor alone
/// (#3826), the passes run in the order given, and one budget and
/// one staleness check span them.
@Suite("Z-order drain passes (#3826)")
struct ZOrderDrainPassTests {
    private let tile = WindowID(1)
    private let float = WindowID(10)
    private let otherTile = WindowID(3)
    private let otherFloat = WindowID(30)

    /// The other area's pass, then the active Space's.
    private var passes: [ZOrderDrain.Pass] {
        [
            .init(order: [otherFloat], floor: [otherTile], front: nil),
            .init(order: [float], floor: [tile], front: nil),
        ]
    }

    @Test("A float above its own tiles is left alone")
    func inPlaceIsLeft() {
        let server = FakeWindowServer(
            order: [tile, float, otherFloat, otherTile]
        )
        #expect(server.restoreDrain(passes).run() == [float])
    }

    @Test("A float under its own tile is raised, whatever it clears")
    func buriedIsRaised() {
        let server = FakeWindowServer(
            order: [float, otherTile, otherFloat, tile]
        )
        #expect(server.restoreDrain(passes).run() == [otherFloat])
    }

    @Test("Passes raise in the order given, the last on top")
    func passesRaiseInOrder() {
        let server = FakeWindowServer(
            order: [tile, otherTile, float, otherFloat]
        )
        #expect(server.restoreDrain(passes).run() == [otherFloat, float])
        #expect(server.stacking().first == float)
    }

    @Test("A drain superseded between passes stops there")
    func supersededBetweenPasses() {
        let server = FakeWindowServer(
            order: [tile, otherTile, float, otherFloat]
        )
        server.currentUntilRaises = 1
        #expect(server.restoreDrain(passes).run() == [otherFloat])
        #expect(server.raised == [otherFloat])
    }

    /// A read with no answer raises blind, so it is the pass's own
    /// check that stops the second one.
    @Test("A superseded drain with no stacking to read stops there")
    func supersededOnAnEmptyRead() {
        let server = FakeWindowServer(order: [])
        server.currentUntilRaises = 1
        #expect(server.restoreDrain(passes).run() == [otherFloat])
    }

    /// Two wedged passes spend one budget, not one each.
    @Test("The passes share one budget")
    func passesShareTheBudget() {
        let floats = (30..<36).map { WindowID(UInt32($0)) }
        let others = (40..<46).map { WindowID(UInt32($0)) }
        let server = FakeWindowServer(
            order: [tile, otherTile] + floats + others
        )
        server.defaultLatency = .infinity
        _ = server.restoreDrain([
            .init(order: floats, floor: [tile], front: nil),
            .init(order: others, floor: [otherTile], front: nil),
        ]).run()
        #expect(
            server.clock <= ZOrderDrain.Policy.restore.budget
                + ZOrderDrain.pollInterval
        )
    }

    @Test("A float two passes name is raised once")
    func repeatIsDropped() {
        let server = FakeWindowServer(order: [tile, otherTile, float])
        server.defaultLatency = .infinity
        let drain = server.restoreDrain([
            .init(order: [float], floor: [otherTile], front: nil),
            .init(order: [float], floor: [tile], front: nil),
        ])
        #expect(drain.run() == [float])
    }
}
