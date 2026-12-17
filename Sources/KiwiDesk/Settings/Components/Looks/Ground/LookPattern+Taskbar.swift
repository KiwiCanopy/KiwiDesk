import SwiftUI

extension LookPatternPen {
    /// Taskbar: trails of light leaving the bar's centre both ways,
    /// closest together where the bar runs, and none over another.
    func taskbar() {
        sky()
        horizon()
        for trail in trails() { draw(trail) }
    }

    func trails() -> [Trail] {
        var dice = LookPatternDice(11)
        // The left trails, then the right ones; the two never meet.
        var taken: [[Trail]] = [[], []]
        for index in 0..<Int(18 * max(1, h / u / 100)) {
            let right = index.isMultiple(of: 2)
            let depth = pow(dice.roll(0...1), 0.42)
            let y = 0.04 + 0.80 * depth
            // The picker's caption stands low in the middle.
            let start = dice.roll(y > 0.74 ? 0.22...0.36 : 0...0.30)
            let length = dice.roll(0.16...0.46) * (0.6 + 0.6 * depth)
            let weight = dice.roll(0.5...1.3) * (0.5 + depth)
            var trail = Trail(
                tail: at(0.5 + (right ? start : -start), y),
                length: (right ? length : -length) * w,
                thick: max(0.6, Self.trail(u: u) * weight),
                strength: dice.roll(0.45...1),
                ink: index % 7 == 3 ? second : accent
            )
            trail.rise(clear: taken[right ? 1 : 0])
            taken[right ? 1 : 0].append(trail)
        }
        return taken.flatMap { $0 }
    }

    /// One trail, its head lit and its tail fading out.
    struct Trail {
        var tail: CGPoint
        /// Negative leftward.
        let length: CGFloat
        let thick: CGFloat
        let strength: Double
        let ink: Color

        /// Lifts the trail until it stands clear of each one in
        /// `others` that it shares some width with, by enough that a
        /// few of them do not read as a striped block.
        mutating func rise(clear others: [Trail]) {
            // From the lowest, so one pass clears them all.
            for other in others.sorted(by: { $0.tail.y > $1.tail.y })
            where span.overlaps(other.span) {
                let need =
                    (thick + other.thick) / 2
                    + 2.5 * max(thick, other.thick)
                if abs(tail.y - other.tail.y) < need {
                    tail.y = other.tail.y - need
                }
            }
        }

        var span: ClosedRange<CGFloat> {
            min(tail.x, tail.x + length)...max(tail.x, tail.x + length)
        }
    }

    /// A trail's thickness before its weight. Like `line`, it grows
    /// slowly with the screen: a tile's share drew bars 28 points thick.
    static func trail(u: CGFloat) -> CGFloat {
        min(u * 1.3, max(1, u * 0.55))
    }

    /// Daylight blue, brightest along the bar.
    private func sky() {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [
                    inks.lit(0.42), inks.lit(0.24), inks.lit(0.52),
                ]),
                startPoint: .zero,
                endPoint: at(0.25, 1)
            )
        )
    }

    /// The glow standing on the bar.
    private func horizon() {
        var glow = context
        glow.translateBy(x: w / 2, y: h * 0.88)
        glow.scaleBy(x: w * 0.62, y: h * 0.62)
        glow.fill(
            Path(CGRect(x: -2, y: -2, width: 4, height: 4)),
            with: .radialGradient(
                Gradient(colors: [
                    accent.opacity(0.6), accent.opacity(0.2),
                    accent.opacity(0),
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: 1
            )
        )
    }

    private func draw(_ trail: Trail) {
        let head = CGPoint(x: trail.tail.x + trail.length, y: trail.tail.y)
        let rect = CGRect(
            x: trail.span.lowerBound,
            y: trail.tail.y - trail.thick / 2,
            width: abs(trail.length),
            height: trail.thick
        )
        // `.clear` is black: a fade to it smears dark on the sky.
        let lit = 1 - min(0.5, trail.thick * 2 / abs(trail.length))
        context.fill(
            Path(roundedRect: rect, cornerRadius: trail.thick / 2),
            with: .linearGradient(
                Gradient(stops: [
                    .init(color: trail.ink.opacity(0), location: 0),
                    .init(
                        color: trail.ink.opacity(trail.strength),
                        location: lit
                    ),
                    .init(
                        color: inks.bright(0.65).opacity(trail.strength),
                        location: 1
                    ),
                ]),
                startPoint: trail.tail,
                endPoint: head
            )
        )
    }
}
