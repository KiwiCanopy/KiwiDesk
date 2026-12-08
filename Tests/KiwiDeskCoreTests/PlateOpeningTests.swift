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

    @Test("Between two neighbours it grows flush to the edge")
    func growsFlushBetweenNeighbours() {
        // Device, 2026-12-08: a 845 pt System Settings in a 409 pt
        // cell between Zen and a Terminal. Eating Zen's gap spared
        // 11 pt of the Terminal; the gap is Zen's, so it grows
        // flush right instead.
        let usable = CGRect(x: 16, y: 96, width: 1696, height: 1005)
        let frame = PlateOpening.frame(
            cell: CGRect(x: 872, y: 606.5, width: 409, height: 494.5),
            size: CGSize(width: 845, height: 494.5),
            usable: usable,
            live: [
                CGRect(x: 16, y: 96, width: 840, height: 1005),
                CGRect(x: 872, y: 96, width: 840, height: 494.5),
                CGRect(x: 1297, y: 606.5, width: 415, height: 494.5),
            ],
            plates: [],
            gap: CGSize(width: 16, height: 16)
        )
        #expect(frame.minX == 867)
        #expect(frame.maxX == usable.maxX)
    }

    @Test("The gap rule holds on the vertical axis")
    func growsFlushBetweenNeighboursVertically() {
        // `growsFlushBetweenNeighbours` transposed.
        let usable = CGRect(x: 96, y: 16, width: 1005, height: 1696)
        let frame = PlateOpening.frame(
            cell: CGRect(x: 606.5, y: 872, width: 494.5, height: 409),
            size: CGSize(width: 494.5, height: 845),
            usable: usable,
            live: [
                CGRect(x: 96, y: 16, width: 1005, height: 840),
                CGRect(x: 96, y: 872, width: 494.5, height: 840),
                CGRect(x: 606.5, y: 1297, width: 494.5, height: 415),
            ],
            plates: [],
            gap: CGSize(width: 16, height: 16)
        )
        #expect(frame.minY == 867)
        #expect(frame.maxY == usable.maxY)
    }

    @Test("A sub-point coverage difference is no reason to leave flush")
    func subPointCoverageTies() {
        // `growsFlushBetweenNeighbours` with Zen a thousandth of a
        // point shorter: flush covers 0.011 pt² more, which the
        // rounding ties, so the flush edge still decides.
        let usable = CGRect(x: 16, y: 96, width: 1696, height: 1005)
        let frame = PlateOpening.frame(
            cell: CGRect(x: 872, y: 606.5, width: 409, height: 494.5),
            size: CGSize(width: 845, height: 494.5),
            usable: usable,
            live: [
                CGRect(x: 16, y: 96, width: 840, height: 988.999),
                CGRect(x: 872, y: 96, width: 840, height: 494.5),
                CGRect(x: 1297, y: 606.5, width: 415, height: 494.5),
            ],
            plates: [],
            gap: CGSize(width: 16, height: 16)
        )
        #expect(frame.maxX == usable.maxX)
    }
}
