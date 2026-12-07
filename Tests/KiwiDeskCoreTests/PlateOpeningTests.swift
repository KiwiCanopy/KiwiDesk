import CoreGraphics
import Foundation
import Testing

@testable import KiwiDeskCore

/// Where a focused plated window opens (#3808): at its own size,
/// holding its cell, on the usable frame, covering the least of
/// the live windows, then the fewest plates, then nearest its
/// cell.
@Suite("Plate opening (#3808)")
struct PlateOpeningTests {
    private let usable = CGRect(x: 0, y: 0, width: 1200, height: 800)

    @Test("It grows toward the screen edge, away from a live window")
    func growsTowardTheEdge() {
        // A left cell beside a live right half: the window grows
        // left, onto the screen edge, and covers none of it.
        let cell = CGRect(x: 100, y: 0, width: 500, height: 800)
        let live = CGRect(x: 600, y: 0, width: 600, height: 800)
        let frame = PlateOpening.frame(
            cell: cell,
            size: CGSize(width: 600, height: 800),
            usable: usable,
            live: [live],
            plates: []
        )
        #expect(frame == CGRect(x: 0, y: 0, width: 600, height: 800))
    }

    @Test("It covers a plate before a live window")
    func prefersPlates() {
        let cell = CGRect(x: 400, y: 0, width: 400, height: 800)
        let live = CGRect(x: 0, y: 0, width: 400, height: 800)
        let plate = CGRect(x: 800, y: 0, width: 400, height: 800)
        let frame = PlateOpening.frame(
            cell: cell,
            size: CGSize(width: 600, height: 800),
            usable: usable,
            live: [live],
            plates: [plate]
        )
        #expect(frame.minX == 400)
        #expect(frame.intersection(live).isEmpty)
    }

    @Test("With nothing beside it, it holds its cell on the screen")
    func holdsItsCell() {
        let cell = CGRect(x: 400, y: 200, width: 400, height: 400)
        let frame = PlateOpening.frame(
            cell: cell,
            size: CGSize(width: 600, height: 400),
            usable: usable,
            live: [],
            plates: []
        )
        #expect(frame.contains(cell))
        #expect(usable.contains(frame))
    }

    @Test("A window wider than the screen starts at its edge")
    func widerThanTheScreen() {
        let cell = CGRect(x: 600, y: 0, width: 600, height: 800)
        let frame = PlateOpening.frame(
            cell: cell,
            size: CGSize(width: 1400, height: 800),
            usable: usable,
            live: [],
            plates: []
        )
        #expect(frame.minX == usable.minX)
    }

    @Test("An opening beside the right edge stays on the screen")
    func rightEdgeHolds() {
        let frame = PlateOpening.frame(
            cell: CGRect(x: 800, y: 0, width: 400, height: 800),
            size: CGSize(width: 600, height: 800),
            usable: usable,
            live: [CGRect(x: 0, y: 0, width: 800, height: 800)],
            plates: []
        )
        #expect(usable.contains(frame))
    }
}
