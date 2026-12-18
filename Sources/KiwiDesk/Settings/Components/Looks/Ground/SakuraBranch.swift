import SwiftUI

/// Where Sakura's blossoms, side blossoms and falling petals stand,
/// in points: the one layout the drawing and its tests read.
struct SakuraBranch {
    typealias Spot = (centre: CGPoint, radius: CGFloat, turn: Double)
    typealias Petal = (spot: Spot, strength: Double, shape: SakuraPetal)

    var blossoms: [Spot] = []
    var sides: [Spot] = []
    var petals: [Petal] = []

    init(pen: LookPatternPen) {
        let (w, u) = (pen.w, pen.u)
        var dice = LookPatternDice(3)
        for (x, y, r): (CGFloat, CGFloat, CGFloat) in [
            (30, 42, 11), (55, 25, 8), (14, 18, 12.5), (39, 13, 5.5),
            (9, 58, 8.5), (20, 80, 6),
        ] {
            let turn = dice.roll(0...72)
            blossoms.append((CGPoint(x: w - x * u, y: y * u), r * u, turn))
        }
        for (x, y, r, turn): (CGFloat, CGFloat, CGFloat, Double) in [
            (72, 31, 6, -155), (91, 25, 4.5, -70), (7, 43, 5, 105),
        ] {
            sides.append((CGPoint(x: w - x * u, y: y * u), r * u, turn))
        }
        for (row, shape) in zip(Self.falling, SakuraPetal.shapes) {
            let (x, y, r, turn, strength) = row
            // The picker's name and hints stand here.
            guard y < 0.74 || abs(x - 0.5) > 0.2 else { continue }
            let centre = pen.at(x, y)
            let radius = r * u
            // A petal starting on a blossom reads as a leaf of it
            // (#3927).
            guard !lies(centre, radius) else { continue }
            petals.append(
                ((centre, radius, turn), strength, shape)
            )
        }
    }

    /// Whether a falling petal of `radius` whose foot is `centre`
    /// starts on a blossom or a side blossom, whose petals reach past
    /// its radius. Its body may still cross a blossom's rim.
    func lies(_ centre: CGPoint, _ radius: CGFloat) -> Bool {
        let reaches =
            blossoms.map { ($0.centre, $0.radius) }
            + sides.map { ($0.centre, $0.radius * Self.sideReach) }
        return reaches.contains { flower, reach in
            hypot(centre.x - flower.x, centre.y - flower.y)
                < reach + radius * Self.overlap
        }
    }

    /// The falling petals (owner, 2026-12-18): each one's place as
    /// shares of the screen, its radius in `u`, its turn in degrees
    /// and its strength.
    static let falling: [(CGFloat, CGFloat, CGFloat, Double, Double)] =
        [
            (0.7834, 0.9297, 3.839, 252.78, 0.885),
            (0.2828, 0.9247, 3.592, 149.84, 0.548),
            (0.5113, 0.6807, 3.736, 296.77, 0.671),
            (0.8271, 0.6037, 3.471, 351.60, 0.740),
            (0.0278, 0.8098, 4.422, 317.22, 0.889),
            (0.2191, 0.5878, 3.278, 92.33, 0.645),
            (0.9554, 0.8668, 4.531, 229.65, 0.525),
            (0.6578, 0.6790, 3.471, 154.59, 0.439),
            (0.3537, 0.5116, 4.524, 353.61, 0.839),
            (0.1418, 0.9699, 3.604, 134.39, 0.469),
            (0.0910, 0.6342, 4.653, 2.32, 0.651),
            (0.4812, 0.4591, 4.736, 29.09, 0.677),
            (0.3887, 0.7067, 4.003, 14.72, 0.590),
            (0.2114, 0.7612, 2.809, 85.68, 0.455),
        ]

    /// How far past its radius a side blossom's petals reach.
    static let sideReach: CGFloat = 1.25
    /// How far past a blossom's edge, in petal radii, a petal's foot
    /// still lies on it.
    static let overlap: CGFloat = 0.15
}
