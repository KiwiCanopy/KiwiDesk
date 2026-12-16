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

    /// One sheet, painted as slices that each reach under the next,
    /// so no seam shows between them.
    private func sheet(from: CGFloat, to: CGFloat, gain: Double) {
        let slices = stage == .wallpaper ? Self.fineSlices : Self.slices
        let starts = slices.map { from + (to - from) * CGFloat($0) * 0.98 }
        for (index, t) in slices.enumerated() {
            let share = Self.glassShare(t) * gain
            let next = index + 1 < starts.count ? starts[index + 1] : to
            context.fill(
                band(from: starts[index], to: min(to, next + Self.reach)),
                with: .color(inks.lit(share))
            )
        }
        // The light fades by three tenths toward the lower right.
        let ground = Color(kiwiHex: inks.base)
        context.fill(
            band(from: from, to: to),
            with: .linearGradient(
                Gradient(colors: [ground.opacity(0), ground.opacity(0.3)]),
                startPoint: .zero,
                endPoint: at(0.75, 1)
            )
        )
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
            lineWidth: line
        )
    }

    /// Where a sheet's slices start on the Mac's own screen. Many more
    /// break that drawing: at 160 a sheet, SwiftUI lost the windows
    /// over the ground.
    private static let slices = slices(rim: 5, body: 40)

    /// Where they start in a wallpaper: at full size the few above are
    /// each some 20 pixels wide and show as stripes, while these step
    /// by under half a level of 8-bit colour.
    private static let fineSlices = slices(rim: 40, body: 240)

    /// How far a slice reaches under the next, in points: past the
    /// softened edge on a 1x screen, where the finest slices are
    /// thinner than a pixel and the ground would show through.
    private static let reach: CGFloat = 3

    /// Even steps of light, not of width, so the fewest are enough.
    private static func slices(rim: Int, body: Int) -> [Double] {
        (0..<rim).map { 0.1 * Double($0) / Double(rim) }
            + (0...body).map {
                0.1 + 0.9 * pow(Double($0) / Double(body), 1 / 2.4)
            }
    }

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
