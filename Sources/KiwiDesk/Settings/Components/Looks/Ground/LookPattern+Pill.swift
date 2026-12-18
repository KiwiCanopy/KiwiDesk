import SwiftUI

extension LookPatternPen {
    /// Pill: capsules floating at a slant, near ones bright and far
    /// ones faint.
    func pill() {
        for capsule in Self.pillCapsules(size) {
            var slanted = context
            slanted.translateBy(x: capsule.centre.x, y: capsule.centre.y)
            slanted.rotate(by: Self.pillSlant)
            floating(capsule.rect, strength: capsule.strength, in: slanted)
        }
        guard eggs else { return }
        let centre = Self.eggCentre(size)
        var slanted = context
        slanted.translateBy(x: centre.x, y: centre.y)
        slanted.rotate(by: Self.pillSlant)
        for rect in Self.eggRects(size) {
            floating(rect, strength: Self.eggStrength, in: slanted)
        }
    }

    /// The capsules' turn.
    static let pillSlant = Angle.degrees(-32)
    /// Where a capsule's dark copy lies, in `u`.
    static let pillShadow = CGVector(dx: -1.5, dy: 3)

    typealias PillCapsule = (centre: CGPoint, rect: CGRect, strength: Double)

    /// Every capsule on a canvas of `size`, in drawing order: its
    /// centre, and its shape in its own frame turned by -32 degrees.
    static func pillCapsules(_ size: CGSize) -> [PillCapsule] {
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
        let u = unit(size)
        let wide = u * 185
        let tall = u * 100
        let across = Int((size.width / wide).rounded(.up)) | 1
        let down = max(1, Int((size.height / tall).rounded(.up)))
        return capsules.indices.flatMap { index in
            (0..<across * down).map { tile in
                let capsule = capsules[index]
                let column = CGFloat(tile % across) - CGFloat(across / 2)
                let row = CGFloat(tile / across)
                return (
                    CGPoint(
                        x: size.width / 2 + wide * (capsule.x + column),
                        y: tall * (capsule.y + row)
                    ),
                    CGRect(
                        x: -capsule.l * u / 2,
                        y: -capsule.t * u / 2,
                        width: capsule.l * u,
                        height: capsule.t * u
                    ),
                    capsule.s
                )
            }
        }
    }

    /// The egg (owner, 2026-12-19): three small capsules, one long
    /// over two short as the app icon's panes: centre, length and
    /// thickness in `u`, in the capsules' slanted frame.
    static let eggPanes: [(x: CGFloat, y: CGFloat, l: CGFloat, t: CGFloat)] =
        [(0, -4.2, 26, 6), (-7.2, 4.2, 11.6, 6), (7.2, 4.2, 11.6, 6)]

    /// Where the egg stands, in the empty field below the bright
    /// capsule: x from the canvas' centre in `u * 185`, y in `u * 100`.
    static let eggPlace = CGPoint(x: 0.11, y: 0.67)
    /// The egg capsules' strength, a far capsule's.
    static let eggStrength = 0.36

    /// The egg's centre on a canvas of `size`.
    static func eggCentre(_ size: CGSize) -> CGPoint {
        let u = unit(size)
        return CGPoint(
            x: size.width / 2 + u * 185 * eggPlace.x,
            y: u * 100 * eggPlace.y
        )
    }

    /// The egg's capsules on a canvas of `size`, in its turned frame.
    static func eggRects(_ size: CGSize) -> [CGRect] {
        let u = unit(size)
        return eggPanes.map { pane in
            CGRect(
                x: (pane.x - pane.l / 2) * u,
                y: (pane.y - pane.t / 2) * u,
                width: pane.l * u,
                height: pane.t * u
            )
        }
    }

    private func floating(
        _ rect: CGRect,
        strength: Double,
        in context: GraphicsContext
    ) {
        let shape = Path(roundedRect: rect, cornerRadius: rect.height / 2)
        // A dark copy below lifts the capsule off the ones behind.
        context.fill(
            shape.offsetBy(
                dx: Self.pillShadow.dx * u,
                dy: Self.pillShadow.dy * u
            ),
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
