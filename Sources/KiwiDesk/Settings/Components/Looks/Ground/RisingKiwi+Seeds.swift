import SwiftUI

/// The seeds: two uneven rows round the core.
extension RisingKiwi {
    struct Seed {
        let at: CGPoint
        let angle: Double
        let lean: Double
        let length: CGFloat
        let width: CGFloat
    }

    var seedPlaces: [Seed] {
        var dice = LookPatternDice(5)
        let count = 30
        return (0..<count).map { index in
            let step = Double(index) + 0.5 + dice.roll(-0.17...0.17)
            let angle = step / Double(count) * 2 * .pi
            let row = index.isMultiple(of: 2) ? 0.385 : 0.50
            let away = r * (row + dice.roll(-0.015...0.015))
            let length = r * dice.roll(0.060...0.072)
            let width = r * dice.roll(0.027...0.031)
            return Seed(
                at: point(angle, away),
                angle: angle,
                lean: dice.roll(-0.1...0.1),
                length: length,
                width: width
            )
        }
    }

    func seeds() {
        for seed in seedPlaces { draw(seed) }
    }

    private func draw(_ seed: Seed) {
        var shade = context
        shade.translateBy(x: seed.at.x, y: seed.at.y + r * 0.010)
        shade.rotate(by: .radians(seed.angle))
        for (scale, share) in [
            (1.42, 0.07), (1.30, 0.09), (1.18, 0.12), (1.07, 0.16),
        ] {
            shade.fill(
                KiwiSeed.path(seed.length * scale, seed.width * scale),
                with: .color(turn.color(0, 30, 90, share))
            )
        }
        var body = context
        body.translateBy(x: seed.at.x, y: seed.at.y)
        body.rotate(by: .radians(seed.angle + seed.lean))
        body.fill(
            KiwiSeed.path(seed.length, seed.width),
            with: .radialGradient(
                Gradient(stops: [
                    stop(0, 43, 79, 134), stop(0.35, 12, 33, 72),
                    stop(1, 2, 10, 28),
                ]),
                center: CGPoint(
                    x: seed.length * 0.2,
                    y: -seed.width * 0.35
                ),
                startRadius: 0,
                endRadius: seed.length
            )
        )
        body.translateBy(x: seed.length * 0.28, y: -seed.width * 0.38)
        body.rotate(by: .radians(-0.08))
        for (scale, share) in [(1.25, 0.35), (0.95, 0.75)] {
            let wide = seed.length * 0.54 * scale
            let high = seed.width * 0.32 * scale
            body.fill(
                Path(
                    ellipseIn: CGRect(
                        x: -wide / 2,
                        y: -high / 2,
                        width: wide,
                        height: high
                    )
                ),
                with: .color(turn.color(225, 244, 255, share))
            )
        }
    }
}

/// A kiwi seed lying along x, its tip toward the core.
enum KiwiSeed {
    /// The share of its length from a seed's anchor to its centroid,
    /// toward its round end.
    static let middle: CGFloat = 0.0596

    static func path(_ length: CGFloat, _ width: CGFloat) -> Path {
        func at(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: length * x, y: width * y)
        }
        var path = Path()
        path.move(to: at(-1, 0))
        path.addCurve(
            to: at(0.72, -0.55),
            control1: at(-0.3, -0.9),
            control2: at(0.35, -1.15)
        )
        path.addCurve(
            to: at(0.72, 0.55),
            control1: at(0.95, -0.2),
            control2: at(0.95, 0.2)
        )
        path.addCurve(
            to: at(-1, 0),
            control1: at(0.35, 1.15),
            control2: at(-0.3, 0.9)
        )
        path.closeSubpath()
        return path
    }
}
