import SwiftUI

extension LookPatternPen {
    /// Sakura: a moon, a branch in blossom, petals on the wind.
    func sakura() {
        sky()
        moon()
        branch()
        let blossoms: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
            (30, 42, 11), (55, 25, 8), (14, 18, 12.5), (39, 13, 5.5),
            (9, 58, 8.5), (20, 80, 6),
        ]
        var dice = LookPatternDice(3)
        for blossom in blossoms {
            flower(
                at: CGPoint(x: w - blossom.x * u, y: blossom.y * u),
                radius: blossom.r * u,
                turn: dice.roll(0...72)
            )
        }
        for bud in [
            (72.0, 31.0, 6.0, -155.0), (91, 25, 4.5, -70), (7, 43, 5, 105),
        ] {
            side(
                at: CGPoint(x: w - bud.0 * u, y: bud.1 * u),
                radius: bud.2 * u,
                turn: bud.3
            )
        }
        let petals = Int(20 * max(1, w * h / (u * u * 18_000)))
        for _ in 0..<petals {
            let x = dice.roll(0...1)
            let y = 0.25 + dice.roll(0...0.75)
            // The picker's name and hints stand here.
            guard y < 0.74 || abs(x - 0.5) > 0.2 else { continue }
            petal(
                at: at(x, y),
                radius: dice.roll(2.4...5) * u,
                turn: dice.roll(0...360),
                strength: dice.roll(0.4...0.9)
            )
        }
    }

    /// Dawn, dusky above and warmest along the horizon.
    private func sky() {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: inks.dusky(0.34), location: 0),
                    .init(color: inks.dusky(0.46), location: 0.5),
                    .init(color: inks.lit(0.86), location: 1),
                ]),
                startPoint: at(0.6, 0),
                endPoint: at(0.4, 1)
            )
        )
    }

    private func moon() {
        // Below the branch where a portrait screen would cross them.
        let centre = CGPoint(
            x: min(w * 0.10, 34 * u),
            y: (w < 130 * u ? 66 : 28) * u
        )
        for (radius, share) in [(42.0, 0.16), (31.0, 0.22)] {
            context.fill(
                disc(centre, radius * u),
                with: .color(accent.opacity(share))
            )
        }
        context.fill(
            disc(centre, 22 * u),
            with: .linearGradient(
                Gradient(colors: [inks.bright(0.8), inks.bright(0.15)]),
                startPoint: CGPoint(x: centre.x, y: centre.y - 22 * u),
                endPoint: CGPoint(x: centre.x, y: centre.y + 22 * u)
            )
        )
    }

    private func branch() {
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: w - x * u, y: y * u)
        }
        var limb = Path()
        limb.move(to: p(-4, 4))
        limb.addCurve(to: p(54, 24), control1: p(14, 18), control2: p(30, 10))
        limb.addQuadCurve(to: p(90, 25), control: p(72, 36))
        var twigs = Path()
        twigs.move(to: p(12, 13))
        twigs.addCurve(to: p(20, 80), control1: p(2, 38), control2: p(8, 60))
        twigs.move(to: p(44, 19))
        twigs.addQuadCurve(to: p(28, 42), control: p(40, 34))
        let bark = Color(kiwiHex: inks.deep).opacity(0.75)
        context.stroke(
            limb,
            with: .color(bark),
            style: StrokeStyle(lineWidth: 3 * u, lineCap: .round)
        )
        context.stroke(
            twigs,
            with: .color(bark),
            style: StrokeStyle(lineWidth: 1.8 * u, lineCap: .round)
        )
    }

    private func flower(at centre: CGPoint, radius: CGFloat, turn: Double) {
        for leaf in 0..<5 {
            var turned = context
            turned.translateBy(x: centre.x, y: centre.y)
            turned.rotate(by: .degrees(turn + Double(leaf) * 72))
            turned.fill(
                Self.notched(radius),
                with: .linearGradient(
                    Gradient(colors: [inks.bright(0.2), inks.bright(0.85)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: -radius)
                )
            )
        }
        let heart = inks.lit(0.72)
        defer {
            context.fill(disc(centre, radius * 0.09), with: .color(heart))
        }
        guard radius >= Self.stamenRadius else { return }
        for stamen in 0..<10 {
            let angle = Double(stamen) * .pi / 5 + turn * .pi / 180
            let reach = radius * (stamen.isMultiple(of: 2) ? 0.42 : 0.32)
            let tip = CGPoint(
                x: centre.x + cos(angle) * reach,
                y: centre.y + sin(angle) * reach
            )
            var thread = Path()
            thread.move(to: centre)
            thread.addLine(to: tip)
            context.stroke(
                thread,
                with: .color(heart.opacity(0.8)),
                lineWidth: radius * 0.025
            )
            context.fill(disc(tip, radius * 0.045), with: .color(heart))
        }
    }

    /// The smallest blossom, in points, whose stamens read as such.
    private static let stamenRadius: CGFloat = 24

    /// A blossom seen from the side, half open, in its calyx.
    private func side(at foot: CGPoint, radius: CGFloat, turn: Double) {
        for lean in [-34.0, 34, 0] {
            var turned = context
            turned.translateBy(x: foot.x, y: foot.y)
            turned.rotate(by: .degrees(turn + lean))
            turned.fill(
                Self.notched(radius * 1.25),
                with: .linearGradient(
                    Gradient(colors: [accent, inks.bright(0.75)]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: -radius * 1.25)
                )
            )
        }
        context.fill(
            disc(foot, radius * 0.24),
            with: .color(Color(kiwiHex: inks.deep))
        )
    }

    private func petal(
        at centre: CGPoint,
        radius: CGFloat,
        turn: Double,
        strength: Double
    ) {
        var turned = context
        turned.translateBy(x: centre.x, y: centre.y)
        turned.rotate(by: .degrees(turn))
        turned.fill(
            Self.notched(radius * 1.3),
            with: .color(inks.bright(0.55).opacity(strength))
        )
    }

    /// A cherry petal pointing up from the origin: narrow at its
    /// foot, widest past the middle, a shallow notch at its tip.
    private static func notched(_ r: CGFloat) -> Path {
        Path { path in
            path.move(to: .zero)
            path.addCurve(
                to: CGPoint(x: -r * 0.12, y: -r),
                control1: CGPoint(x: -r * 0.34, y: -r * 0.28),
                control2: CGPoint(x: -r * 0.66, y: -r * 0.86)
            )
            path.addQuadCurve(
                to: CGPoint(x: r * 0.12, y: -r),
                control: CGPoint(x: 0, y: -r * 0.82)
            )
            path.addCurve(
                to: .zero,
                control1: CGPoint(x: r * 0.66, y: -r * 0.86),
                control2: CGPoint(x: r * 0.34, y: -r * 0.28)
            )
        }
    }

    private func disc(_ centre: CGPoint, _ radius: CGFloat) -> Path {
        Path(
            ellipseIn: CGRect(
                x: centre.x - radius,
                y: centre.y - radius,
                width: radius * 2,
                height: radius * 2
            )
        )
    }
}
