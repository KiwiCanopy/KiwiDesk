import SwiftUI

extension LookPatternPen {
    /// Pill: capsules floating at a slant, near ones bright and far
    /// ones faint.
    func pill() {
        // Centre, length and thickness in hundredths of the height,
        // x from the canvas' centre as a share of its width.
        typealias Capsule = (
            x: CGFloat, y: CGFloat, l: CGFloat, t: CGFloat, s: Double
        )
        let capsules: [Capsule] = [
            (-0.20, 0.06, 90, 17, 0.28), (0.16, 0.95, 100, 20, 0.28),
            (0.02, 0.30, 70, 9, 0.24), (0.46, 0.62, 80, 13, 0.32),
            (-0.47, 0.72, 78, 14, 0.36), (0.27, 0.18, 96, 24, 0.62),
            (-0.40, 0.28, 84, 26, 0.80), (-0.24, 0.90, 74, 20, 0.50),
            (0.45, 0.30, 46, 12, 0.36), (0.41, 0.92, 60, 23, 0.70),
            (-0.10, 0.62, 40, 8, 0.3),
        ]
        // The set is drawn for one wide screen and repeats past it.
        let wide = u * 185
        let tall = u * 100
        let across = Int((w / wide).rounded(.up)) | 1
        let down = max(1, Int((h / tall).rounded(.up)))
        for index in capsules.indices.flatMap({ index in
            (0..<across * down).map { (index, $0) }
        }) {
            let capsule = capsules[index.0]
            let column = CGFloat(index.1 % across) - CGFloat(across / 2)
            let row = CGFloat(index.1 / across)
            var slanted = context
            slanted.translateBy(
                x: w / 2 + wide * (capsule.x + column),
                y: tall * (capsule.y + row)
            )
            slanted.rotate(by: .degrees(-32))
            floating(
                CGRect(
                    x: -capsule.l * u / 2,
                    y: -capsule.t * u / 2,
                    width: capsule.l * u,
                    height: capsule.t * u
                ),
                strength: capsule.s,
                in: slanted
            )
            if eggs, index.0 == Self.eggCapsule, column == 0, row == 0 {
                windowPanes(in: slanted)
            }
        }
    }

    /// The bright capsule at the top left, which holds the egg.
    private static let eggCapsule = 6
    /// The focus colour the panes' ink was mixed for.
    private static let pillMixedFor = "#64D2FF"

    /// The egg: thin lines in the capsule's head draw the app icon's
    /// three panes, in the capsule's own turned frame.
    private func windowPanes(in slanted: GraphicsContext) {
        let ink = LookAccentTurn(from: Self.pillMixedFor, to: inks.accent)
            .color(200, 232, 248, 0.5)
        var panes = Path()
        for x: CGFloat in [4.86, 20.98] {
            panes.move(to: CGPoint(x: x * u, y: -9.29 * u))
            panes.addLine(to: CGPoint(x: x * u, y: 12.55 * u))
        }
        panes.move(to: CGPoint(x: 20.98 * u, y: 1.63 * u))
        panes.addLine(to: CGPoint(x: 40.85 * u, y: 1.63 * u))
        slanted.stroke(panes, with: .color(ink), lineWidth: u * 0.157)
    }

    private func floating(
        _ rect: CGRect,
        strength: Double,
        in context: GraphicsContext
    ) {
        let shape = Path(roundedRect: rect, cornerRadius: rect.height / 2)
        // A dark copy below lifts the capsule off the ones behind.
        context.fill(
            shape.offsetBy(dx: -u * 1.5, dy: u * 3),
            with: .color(Color(kiwiHex: inks.deep).opacity(0.5))
        )
        context.fill(
            shape,
            with: .linearGradient(
                Gradient(colors: [
                    inks.lit(strength * 0.12),
                    inks.lit(strength),
                ]),
                startPoint: CGPoint(x: rect.minX, y: 0),
                endPoint: CGPoint(x: rect.maxX, y: 0)
            )
        )
        context.stroke(
            shape,
            with: .linearGradient(
                Gradient(colors: [
                    inks.bright(0.5).opacity(0.25 + strength * 0.7),
                    accent.opacity(0.08),
                ]),
                startPoint: CGPoint(x: rect.midX, y: rect.minY),
                endPoint: CGPoint(x: rect.midX, y: rect.maxY)
            ),
            lineWidth: line
        )
    }
}
