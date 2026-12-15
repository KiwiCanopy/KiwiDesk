import SwiftUI

extension LookPatternPen {
    /// Taskbar: trails of light leaving the bar's centre both ways,
    /// closest together where the bar runs.
    func taskbar() {
        sky()
        horizon()
        var dice = LookPatternDice(11)
        for index in 0..<Int(18 * max(1, h / u / 100)) {
            let depth = pow(dice.roll(0...1), 0.42)
            let y = 0.04 + 0.80 * depth
            // The picker's caption stands low in the middle.
            let start = dice.roll(y > 0.74 ? 0.22...0.36 : 0...0.30)
            let length = dice.roll(0.16...0.46) * (0.6 + 0.6 * depth)
            trail(
                y: y,
                from: 0.5 + (index.isMultiple(of: 2) ? start : -start),
                length: index.isMultiple(of: 2) ? length : -length,
                weight: dice.roll(0.5...1.3) * (0.5 + depth),
                strength: dice.roll(0.45...1),
                ink: index % 7 == 3 ? second : accent
            )
        }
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
                    inks.bright(0.2).opacity(0.6), accent.opacity(0.2), .clear,
                ]),
                center: .zero,
                startRadius: 0,
                endRadius: 1
            )
        )
    }

    private func trail(
        y: Double,
        from: Double,
        length: Double,
        weight: Double,
        strength: Double,
        ink: Color
    ) {
        let thick = max(0.6, u * 1.3 * weight)
        let tail = at(from, y)
        let head = at(from + length, y)
        let rect = CGRect(
            x: min(tail.x, head.x),
            y: tail.y - thick / 2,
            width: abs(head.x - tail.x),
            height: thick
        )
        context.fill(
            Path(roundedRect: rect, cornerRadius: thick / 2),
            with: .linearGradient(
                Gradient(colors: [.clear, ink.opacity(strength)]),
                startPoint: tail,
                endPoint: head
            )
        )
        context.fill(
            Path(
                ellipseIn: CGRect(
                    x: head.x - thick / 2,
                    y: head.y - thick / 2,
                    width: thick,
                    height: thick
                )
            ),
            with: .color(inks.bright(0.65).opacity(strength))
        )
    }
}
