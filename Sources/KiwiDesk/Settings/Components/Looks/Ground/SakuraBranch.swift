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
        for (x, y, r, turn, strength, shape) in Self.falling {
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
    /// shares of the screen, its radius in `u`, its turn in degrees,
    /// its strength and its own shape.
    static let falling:
        [(CGFloat, CGFloat, CGFloat, Double, Double, SakuraPetal)] = [
            (
                0.7834, 0.9297, 3.839, 252.78, 0.885,
                .init([
                    0.875, 0.984, 0.251, 0.045, 1.051, 0.988, 0.683, 0.009,
                    -11.08, 0.990,
                ])
            ),
            (
                0.2828, 0.9247, 3.592, 149.84, 0.548,
                .init([
                    1.029, 0.893, 0.303, 0.093, 0.993, 1.029, 0.915, -0.073,
                    -5.58, 1.042,
                ])
            ),
            (
                0.5113, 0.6807, 3.736, 296.77, 0.671,
                .init([
                    0.876, 1.041, 0.093, 0.047, 1.024, 0.980, 0.755, 0.017,
                    -12.06, 1.007,
                ])
            ),
            (
                0.8271, 0.6037, 3.471, 351.60, 0.740,
                .init([
                    1.169, 0.985, 0.238, 0.052, 0.937, 0.926, 0.761, -0.100,
                    -3.11, 1.086,
                ])
            ),
            (
                0.0278, 0.8098, 4.422, 317.22, 0.889,
                .init([
                    1.162, 1.131, 0.241, -0.060, 0.963, 1.038, 0.681, -0.128,
                    -8.80, 1.087,
                ])
            ),
            (
                0.2191, 0.5878, 3.278, 92.33, 0.645,
                .init([
                    1.133, 0.947, 0.257, 0.099, 0.959, 1.047, 0.867, -0.089,
                    -4.00, 1.055,
                ])
            ),
            (
                0.9554, 0.8668, 4.531, 229.65, 0.525,
                .init([
                    1.074, 1.141, 0.052, 0.097, 1.071, 0.922, 0.681, 0.080,
                    -8.24, 1.104,
                ])
            ),
            (
                0.6578, 0.6790, 3.471, 154.59, 0.439,
                .init([
                    0.911, 1.029, 0.305, 0.035, 0.996, 0.966, 0.945, 0.132,
                    6.71, 0.945,
                ])
            ),
            (
                0.3537, 0.5116, 4.524, 353.61, 0.839,
                .init([
                    0.870, 1.111, 0.280, -0.025, 0.951, 0.946, 0.968, -0.075,
                    -7.87, 1.078,
                ])
            ),
            (
                0.1418, 0.9699, 3.604, 134.39, 0.469,
                .init([
                    0.922, 0.986, 0.192, -0.088, 1.000, 1.080, 0.777, 0.005,
                    7.65, 0.989,
                ])
            ),
            (
                0.0910, 0.6342, 4.653, 2.32, 0.651,
                .init([
                    1.153, 0.961, 0.265, -0.055, 0.996, 0.960, 0.785, -0.112,
                    -2.20, 0.960,
                ])
            ),
            (
                0.4812, 0.4591, 4.736, 29.09, 0.677,
                .init([
                    1.115, 0.899, 0.297, -0.001, 0.977, 1.021, 0.933, -0.081,
                    -2.07, 0.941,
                ])
            ),
            (
                0.3887, 0.7067, 4.003, 14.72, 0.590,
                .init([
                    0.993, 1.058, 0.212, 0.044, 1.088, 1.044, 0.936, -0.074,
                    -1.19, 0.976,
                ])
            ),
            (
                0.2114, 0.7612, 2.809, 85.68, 0.455,
                .init([
                    0.835, 1.129, 0.239, -0.106, 1.011, 0.954, 0.651, 0.093,
                    -5.24, 1.022,
                ])
            ),
        ]

    /// How far past its radius a side blossom's petals reach.
    static let sideReach: CGFloat = 1.25
    /// How far past a blossom's edge, in petal radii, a petal's foot
    /// still lies on it.
    static let overlap: CGFloat = 0.15
}
