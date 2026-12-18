import SwiftUI

/// Where Sakura's blossoms, side blossoms and falling petals stand,
/// in points: the one layout the drawing and its tests read.
struct SakuraBranch {
    typealias Spot = (centre: CGPoint, radius: CGFloat, turn: Double)
    typealias Petal = (spot: Spot, strength: Double)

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
        let count = Int(20 * max(1, pen.w * pen.h / (u * u * 18_000)))
        for _ in 0..<count {
            let x = dice.roll(0...1)
            let y = 0.25 + dice.roll(0...0.75)
            // The picker's name and hints stand here.
            guard y < 0.74 || abs(x - 0.5) > 0.2 else { continue }
            let radius = dice.roll(2.4...5) * u
            let turn = dice.roll(0...360)
            let strength = dice.roll(0.4...0.9)
            let centre = pen.at(x, y)
            // A petal starting on a blossom reads as a leaf of it
            // (#3927).
            guard !lies(centre, radius) else { continue }
            petals.append(((centre, radius, turn), strength))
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

    /// How far past its radius a side blossom's petals reach.
    static let sideReach: CGFloat = 1.25
    /// How far past a blossom's edge, in petal radii, a petal's foot
    /// still lies on it.
    static let overlap: CGFloat = 0.15
}
