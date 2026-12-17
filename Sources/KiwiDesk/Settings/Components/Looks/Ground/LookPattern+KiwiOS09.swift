import SwiftUI

extension LookPatternPen {
    /// KiwiOS 09: pale discs laid over one another in daylight, each
    /// with the lit rim of a Mac OS 9 control.
    func kiwiOS09() {
        daylight()
        let centre = CGPoint(x: w + 4 * u, y: h + 14 * u)
        let span = hypot(w, h)
        for (index, share) in [0.86, 0.68, 0.51, 0.35, 0.2].enumerated() {
            disc(
                at: centre,
                radius: span * share,
                depth: Double(index) / 4
            )
        }
    }

    /// The plain ground alone, which the look picker's card keeps:
    /// blue at the top, where the light bar stands out on it.
    func daylight() {
        context.fill(
            Path(CGRect(origin: .zero, size: size)),
            with: .linearGradient(
                Gradient(colors: [accent.opacity(0.42), accent.opacity(0.12)]),
                startPoint: .zero,
                endPoint: at(0.3, 0.8)
            ),
            over: Color(kiwiHex: inks.day)
        )
    }

    /// One disc: a soft shade it casts outward, its own pale body,
    /// and a bright rim.
    private func disc(at centre: CGPoint, radius: CGFloat, depth: Double) {
        let shade = u * 9
        context.fill(
            circle(centre, radius + shade),
            with: .radialGradient(
                Gradient(colors: [
                    accent.opacity(0.26 + 0.14 * depth), accent.opacity(0),
                ]),
                center: centre,
                startRadius: radius,
                endRadius: radius + shade
            )
        )
        let body = circle(centre, radius)
        context.fill(
            body,
            with: .radialGradient(
                Gradient(stops: [
                    .init(
                        color: accent.opacity(0.14 + 0.34 * depth),
                        location: 0
                    ),
                    .init(
                        color: accent.opacity(0.02 + 0.12 * depth),
                        location: 1
                    ),
                ]),
                center: centre,
                startRadius: max(0, radius - u * 38),
                endRadius: radius
            ),
            over: Color(kiwiHex: inks.stone)
        )
        context.stroke(
            body,
            with: .color(inks.bright(1).opacity(0.9)),
            lineWidth: max(0.5, u * 0.23)
        )
    }

    private func circle(_ centre: CGPoint, _ radius: CGFloat) -> Path {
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

extension GraphicsContext {
    /// Fills `path` opaque in `ground`, then with `shading`.
    fileprivate func fill(
        _ path: Path,
        with shading: Shading,
        over ground: Color
    ) {
        fill(path, with: .color(ground))
        fill(path, with: shading)
    }
}
