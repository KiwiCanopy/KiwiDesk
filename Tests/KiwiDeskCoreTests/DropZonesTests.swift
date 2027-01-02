import CoreGraphics
import Testing

@testable import KiwiDeskCore

/// Where a window dropped on a Scrolling window goes (#4619).
@Suite("Drop zones of a Scrolling window (#4619)")
struct DropZonesTests {
    private let target = CGRect(x: 1000, y: 100, width: 500, height: 1000)

    /// The place at shares of the target, across first turned for a
    /// vertical row; `from` is the grab's share across the row and
    /// `via` the shares the pointer passed on its way.
    private func place(
        along: CGFloat,
        across: CGFloat,
        from: CGFloat,
        via: [CGFloat] = [],
        shared: Bool = false,
        vertical: Bool = false,
        zones: DropZones = DropZones()
    ) -> DropPlace {
        func point(_ along: CGFloat, _ across: CGFloat) -> CGPoint {
            let x = vertical ? across : along
            let y = vertical ? along : across
            return CGPoint(
                x: target.minX + x * target.width,
                y: target.minY + y * target.height
            )
        }
        let end = point(along, across)
        let path = [point(-1, from)] + via.map { point(0, $0) } + [end]
        return zones.place(
            at: end,
            in: target,
            rowIsHorizontal: !vertical,
            travelled: path.reduce(CGRect.null) {
                $0.union(CGRect(origin: $1, size: .zero))
            },
            sharesColumn: shared
        )
    }

    @Test("The start values are the owner's fifths")
    func startValues() {
        let zones = DropZones()
        #expect(zones.own == 0.2)
        #expect(zones.join == 0.2)
        #expect(zones.clearMove == 0.2)
    }

    @Test("A sideways drag swaps at any height", arguments: [false, true])
    func sidewaysSwaps(vertical: Bool) {
        for height in [0.01, 0.1, 0.5, 0.9, 0.99] as [CGFloat] {
            for drift in [-0.1, 0, 0.1] as [CGFloat] {
                #expect(
                    place(
                        along: 0.5,
                        across: min(max(height + drift, 0), 1),
                        from: height,
                        vertical: vertical
                    ) == .swap
                )
            }
        }
    }

    @Test("A clear move to an end joins there", arguments: [false, true])
    func clearMoveJoins(vertical: Bool) {
        func at(_ across: CGFloat, from: CGFloat) -> DropPlace {
            place(along: 0.5, across: across, from: from, vertical: vertical)
        }
        #expect(at(0.15, from: 0.5) == .joinBefore)
        #expect(at(0.85, from: 0.5) == .joinAfter)
        // Short of the zone, and a move away from the end.
        #expect(at(0.25, from: 0.9) == .swap)
        #expect(at(0.75, from: 0.1) == .swap)
        #expect(at(0.15, from: -0.5) == .swap)
        #expect(at(0.85, from: 1.5) == .swap)
    }

    /// A title bar starts at the top of a window as tall as the
    /// target, so the way up is measured from the lowest point.
    @Test("Down and back up joins before", arguments: [false, true])
    func measuredFromTheFurthestPoint(vertical: Bool) {
        func at(_ across: CGFloat, via: CGFloat) -> DropPlace {
            place(
                along: 0.5,
                across: across,
                from: 0.02,
                via: [via],
                vertical: vertical
            )
        }
        #expect(at(0.05, via: 0.3) == .joinBefore)
        #expect(at(0.05, via: 0.15) == .swap)
        // The way down still starts at the top.
        #expect(at(0.95, via: 0.98) == .joinAfter)
    }

    @Test("Only a shared window gets its own", arguments: [false, true])
    func ownColumn(vertical: Bool) {
        func at(_ along: CGFloat, _ shared: Bool) -> DropPlace {
            place(
                along: along,
                across: 0.5,
                from: 0.5,
                shared: shared,
                vertical: vertical
            )
        }
        #expect(at(0.15, true) == .ownBefore)
        #expect(at(0.85, true) == .ownAfter)
        #expect(at(0.25, true) == .swap)
        #expect(at(0.75, true) == .swap)
        #expect(at(0.15, false) == .swap)
        #expect(at(0.85, false) == .swap)
    }

    @Test("In a corner the nearer end wins")
    func corner() {
        #expect(
            place(along: 0.02, across: 0.15, from: 0.9, shared: true)
                == .ownBefore
        )
        #expect(
            place(along: 0.15, across: 0.02, from: 0.9, shared: true)
                == .joinBefore
        )
    }

    /// The zones change in one place, each on its own.
    @Test("Each size moves its own zone")
    func sizes() {
        let wide = DropZones(own: 0.4, join: 0.3, clearMove: 0)
        func at(_ along: CGFloat, _ across: CGFloat) -> DropPlace {
            place(
                along: along,
                across: across,
                from: across,
                shared: true,
                zones: wide
            )
        }
        #expect(at(0.35, 0.5) == .ownBefore)
        #expect(at(0.5, 0.25) == .joinBefore)
        #expect(at(0.5, 0.35) == .swap)
        #expect(
            DropZones(own: 0, join: 0).place(
                at: target.origin,
                in: target,
                rowIsHorizontal: true,
                travelled: CGRect(x: 0, y: 0, width: 1000, height: 1100),
                sharesColumn: true
            ) == .swap
        )
    }
}
