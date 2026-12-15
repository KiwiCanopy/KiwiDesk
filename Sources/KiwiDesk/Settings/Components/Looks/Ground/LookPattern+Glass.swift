import SwiftUI

extension LookPatternPen {
    /// Glass: folded sheets of glass, clear in the middle and bright
    /// where their edges catch the light.
    func glass() {
        // Widths and gains in turn, until the canvas is covered; a
        // sheet's width follows the height, never the canvas' width.
        let sheets: [(width: CGFloat, gain: Double)] = [
            (52, 0.85), (38, 1), (50, 0.6), (34, 0.95), (48, 0.75),
        ]
        var folds: [(from: CGFloat, to: CGFloat, gain: Double)] = []
        var x: CGFloat = -0.5 * 52 * u
        while x < w + sway {
            let sheet = sheets[folds.count % sheets.count]
            folds.append((x, x + sheet.width * u, sheet.gain))
            x += sheet.width * u
        }
        for fold in folds.reversed() {
            sheet(from: fold.from, to: fold.to, gain: fold.gain)
        }
    }

    /// One sheet, painted as slices that each run to its far edge,
    /// so no seam shows between them.
    private func sheet(from: CGFloat, to: CGFloat, gain: Double) {
        for t in Self.slices {
            let start = from + (to - from) * CGFloat(t) * 0.98
            let share = Self.glassShare(t) * gain
            context.fill(
                band(from: start, to: to),
                with: .linearGradient(
                    Gradient(colors: [
                        inks.lit(share),
                        inks.lit(share * 0.7),
                    ]),
                    startPoint: .zero,
                    endPoint: at(0.75, 1)
                )
            )
        }
        context.stroke(
            edge(at: to),
            with: .linearGradient(
                Gradient(colors: [
                    inks.bright(0.6).opacity(0.95),
                    inks.bright(0.3).opacity(0.35),
                ]),
                startPoint: .zero,
                endPoint: at(0.8, 1)
            ),
            lineWidth: max(0.6, u * 0.7)
        )
    }

    /// Where a sheet's slices start: even steps of light, not of
    /// width, so few are enough for no step to show as a stripe. Many
    /// more break the drawing: at 160 a sheet, SwiftUI lost the
    /// windows over the ground.
    private static let slices: [Double] =
        [0, 0.02, 0.04, 0.06, 0.08]
        + (0...40).map { 0.1 + 0.9 * pow(Double($0) / 40, 1 / 2.4) }

    /// How brightly a sheet shows at `t` across it: a thin lit rim,
    /// a clear body, and a wide glow building to the far edge.
    static func glassShare(_ t: Double) -> Double {
        let rim = max(0, 1 - t / 0.10) * 0.10
        return 0.32 + rim + pow(t, 2.4) * 0.64
    }

    /// How far a fold swings either side of its place.
    private var sway: CGFloat { u * 18 }

    private func edge(at x: CGFloat) -> Path {
        Path { path in
            path.move(to: CGPoint(x: x + sway, y: -h * 0.05))
            path.addCurve(
                to: CGPoint(x: x - sway, y: h * 1.05),
                control1: CGPoint(x: x - sway * 0.6, y: h * 0.34),
                control2: CGPoint(x: x + sway * 1.6, y: h * 0.62)
            )
        }
    }

    private func band(from: CGFloat, to: CGFloat) -> Path {
        var path = edge(at: from)
        path.addLine(to: CGPoint(x: to - sway, y: h * 1.05))
        path.addCurve(
            to: CGPoint(x: to + sway, y: -h * 0.05),
            control1: CGPoint(x: to + sway * 1.6, y: h * 0.62),
            control2: CGPoint(x: to - sway * 0.6, y: h * 0.34)
        )
        path.closeSubpath()
        return path
    }
}
