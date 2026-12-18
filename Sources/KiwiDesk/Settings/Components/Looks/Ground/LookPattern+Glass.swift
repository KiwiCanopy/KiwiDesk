import KiwiDeskCore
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
        for (index, fold) in folds.enumerated().reversed() {
            sheet(from: fold.from, to: fold.to, gain: fold.gain)
            if eggs, index == Self.eggFold { reflection(from: fold.from) }
        }
    }

    /// The dim sheet that holds the egg.
    private static let eggFold = 2
    /// The focus colour the reflection's ink was mixed for.
    private static let glassMixedFor = "#4A9816"

    /// The egg: the app icon's window, a soft reflection in the dim
    /// sheet, before the sheets in front of it are drawn.
    private func reflection(from edge: CGFloat) {
        let ink = LookAccentTurn(from: Self.glassMixedFor, to: inks.accent)
            .color(140, 210, 120)
        let wide = u * 25.07
        let high = u * 17.91
        let frame = CGRect(
            x: edge + u * 20.15 - wide / 2,
            y: h * 0.4476 - high / 2,
            width: wide,
            height: high
        )
        context.drawLayer { layer in
            layer.opacity = 0.07
            layer.addFilter(.blur(radius: u * 0.448))
            LookEgg.panes(
                frame,
                corner: u * 2.686,
                gap: u * 1.164,
                in: layer,
                with: .color(ink)
            )
        }
    }

    /// One sheet, painted as slices that each reach under the next,
    /// so no seam shows between them.
    private func sheet(from: CGFloat, to: CGFloat, gain: Double) {
        let slices = Self.slices(for: stage)
        let starts = slices.map { from + (to - from) * CGFloat($0) * 0.98 }
        let ink = Self.glassInk(inks, gain)
        for (index, t) in slices.enumerated() {
            let next = index + 1 < starts.count ? starts[index + 1] : to
            context.fill(
                band(from: starts[index], to: min(to, next + Self.reach)),
                with: .color(ink(t))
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

    /// Where a sheet's slices start. The few of a tile are each some
    /// 20 pixels wide at full size and show as stripes. The backdrop's
    /// step by under one level of 8-bit colour, the finest a live
    /// drawing shows; a wallpaper's by under half, as it is dithered.
    /// A live stage stays under 160: SwiftUI was seen to lose the
    /// windows over the ground there (2026-12-16).
    static func slices(for stage: LookGround.Stage) -> [Double] {
        switch stage {
        case .plate, .card: tileSlices
        case .backdrop: backdropSlices
        case .wallpaper: wallpaperSlices
        }
    }

    private static let tileSlices = slices(rim: 5, body: 40)
    private static let backdropSlices = slices(rim: 15, body: 90)
    private static let wallpaperSlices = slices(rim: 40, body: 240)

    /// How far a slice reaches under the next, in points: past the
    /// softened edge on a 1x screen, where the finest slices are
    /// thinner than a pixel and the ground would show through.
    private static let reach: CGFloat = 3

    /// Even steps of light, not of width, so the fewest are enough:
    /// `pow(t, 2.4)` runs evenly from its value at 0.1 to 1.
    private static func slices(rim: Int, body: Int) -> [Double] {
        (0..<rim).map { 0.1 * Double($0) / Double(rim) }
            + (0...body).map {
                let share = Double($0) / Double(body)
                let low = pow(0.1, 2.4)
                return pow(low + (1 - low) * share, 1 / 2.4)
            }
    }

    /// How brightly a sheet shows at `t` across it: a thin lit rim,
    /// a clear body, and a wide glow building to the far edge.
    static func glassShare(_ t: Double) -> Double {
        let rim = max(0, 1 - t / 0.10) * 0.10
        return 0.32 + rim + pow(t, 2.4) * 0.64
    }

    /// A sheet's colour at `t` across it: a cool body turning to the
    /// accent where the light gathers. A dim sheet's edge never grows
    /// bright enough for all of that, where the accent would read as
    /// olive, so it stays cooler, over a tinted ground.
    static func glassInk(
        _ inks: LookGroundInks,
        _ gain: Double
    ) -> (_ t: Double) -> Color {
        let lit = min(max((gain - 0.6) / 0.25, 0), 1)
        let ground = HexColor.tinted(
            inks.base,
            toward: inks.cool,
            0.1 * (1 - lit)
        )
        // Parsed once for a sheet's hundreds of slices.
        guard let accent = HexColor.parse(inks.accent),
            let cool = HexColor.parse(inks.cool),
            let under = HexColor.parse(ground)
        else { return { _ in Color(kiwiHex: ground) } }
        return { t in
            let share = glassShare(t) * gain
            let warm = pow(t, 1.6) * max(0.35, min((gain - 0.75) / 0.1, 1))
            // Unrounded: 8-bit steps between neighbouring slices show
            // as stripes of other hues.
            return Color(kiwiMix: [
                (accent, share * warm), (cool, share * (1 - warm)),
                (under, 1 - share),
            ])
        }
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
