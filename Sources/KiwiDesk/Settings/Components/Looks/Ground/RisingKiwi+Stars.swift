import SwiftUI

/// The egg (owner, 2026-12-18): a sprinkle of stars in the night,
/// those at the top right tracing the app icon's window.
extension RisingKiwi {
    /// Each star's place, x from the screen's middle and y from its
    /// top, in hundredths of `unit`; its size in pixels of the
    /// drawing it was placed on, `mockHeight` tall; its core's
    /// opacity. The first 23 are the sky's; the rest, the window and
    /// the stars around it, move left as one where a narrow screen
    /// would cut them.
    private static let starField: [(CGFloat, CGFloat, CGFloat, Double)] = [
        (-43.81, 14.49, 6, 0.741), (-66.39, 22.05, 3, 0.730),
        (-8.52, 34.92, 4, 0.737), (2.56, 28.05, 4, 0.838),
        (-0.17, 28.80, 5, 0.800), (-6.15, 15.73, 4, 0.810),
        (70.04, 40.14, 4, 0.738), (-26.18, 14.08, 4, 0.823),
        (-29.88, 8.66, 6, 0.625), (37.41, 19.89, 4, 0.598),
        (64.45, 35.09, 6, 0.609), (-70.56, 13.40, 5, 0.815),
        (67.60, 19.79, 6, 0.574), (-60.34, 27.68, 3, 0.581),
        (39.14, 15.44, 3, 0.704), (-58.34, 17.58, 4, 0.622),
        (65.30, 32.06, 5, 0.627), (-54.00, 14.65, 6, 0.697),
        (-56.39, 8.31, 6, 0.603), (41.75, 12.31, 3, 0.588),
        (8.23, 21.49, 5, 0.718), (-43.75, 31.16, 6, 0.734),
        (-52.17, 28.16, 4, 0.614), (39.52, 33.59, 3, 0.636),
        (58.92, 9.82, 4, 0.838), (71.77, 7.65, 4, 0.751),
        (51.70, 37.61, 3, 0.686), (29.19, 7.66, 5, 0.733),
        (47.31, 18.63, 3, 0.668), (57.94, 18.55, 4, 0.550),
        (59.19, 19.79, 6, 0.641), (58.89, 26.86, 3, 0.613),
        (57.68, 28.24, 5, 0.849), (46.99, 27.80, 6, 0.743),
        (45.38, 27.13, 3, 0.563), (45.92, 19.29, 4, 0.614),
        (52.89, 18.99, 4, 0.553), (52.60, 28.08, 6, 0.649),
        (52.16, 22.85, 4, 0.666), (59.20, 22.88, 3, 0.577),
        (54.50, 22.95, 4, 0.728), (56.85, 22.82, 4, 0.661),
        (52.35, 20.99, 6, 0.560), (52.51, 25.62, 5, 0.723),
        (49.01, 18.68, 4, 0.689), (55.93, 27.98, 5, 0.797),
        (45.75, 23.18, 4, 0.560), (55.64, 18.53, 5, 0.648),
        (49.13, 27.82, 4, 0.836),
    ]

    /// The smallest `unit`, in points, the stars are drawn at:
    /// below it a star's core is under half a point and one fill
    /// draws it without antialiasing
    /// (`LookPictureTests` ▸ `drawingFillsTheScreen`).
    static let starUnit: CGFloat = 600
    /// The height, in pixels, of the drawing the stars were placed on.
    private static let mockHeight: CGFloat = 2234

    /// How many of `starField`'s stars are the sky's own.
    private static let skyStars = 23

    /// How far left the window's stars move on a screen `width` wide
    /// at `unit`, so the rightmost sits `0.03 unit` inside its edge;
    /// zero where they already fit, as on the mocks' screen.
    static func windowShift(width: CGFloat, unit: CGFloat) -> CGFloat {
        let right = starField[skyStars...].map { $0.0 }.max() ?? 0
        return min(0, width / 2 - unit * (0.03 + right / 100))
    }

    func stars() {
        let pixel = unit / Self.mockHeight
        let shift = Self.windowShift(width: self.size.width, unit: unit)
        for (index, (x, y, size, core)) in Self.starField.enumerated() {
            let moves = index >= Self.skyStars
            star(
                at: CGPoint(
                    x: self.size.width / 2 + x * unit / 100
                        + (moves ? shift : 0),
                    y: y * unit / 100
                ),
                size: size * pixel,
                core: core
            )
        }
    }

    /// A star of `size`: a sharp core, and the glow a blur of it at
    /// nine tenths would leave, laid as a Gaussian.
    private func star(at centre: CGPoint, size: CGFloat, core: Double) {
        let edge = unit / Self.mockHeight
        let radius = size / 2 + edge / 2
        let spread = sqrt(0.81 * size * size + radius * radius / 4)
        let peak = 0.9 * radius * radius / (2 * spread * spread)
        let reach = spread * 3
        let glow = (0...8).map { step in
            let d = Double(step) / 8 * reach
            return stop(
                Double(step) / 8,
                190,
                215,
                255,
                peak * exp(-d * d / (2 * spread * spread))
            )
        }
        context.fill(
            circle(centre, reach),
            with: .radialGradient(
                Gradient(stops: glow),
                center: centre,
                startRadius: 0,
                endRadius: reach
            )
        )
        // The core is drawn a little inside the glow's radius, so a dot
        // reads at the mock's size at 1:1 (owner, 2026-12-18).
        context.fill(
            circle(centre, size / 2 + edge * 0.4),
            with: .color(turn.color(190, 215, 255, core))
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
