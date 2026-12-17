import SwiftUI

extension LookPatternPen {
    /// Kiwi 11: a glowing kiwi slice rising behind the bar, its light
    /// one long fade into the night (owner, 2026-12-17).
    func kiwi11() {
        let fruit = RisingKiwi(pen: self)
        fruit.sky()
        fruit.rays()
        fruit.flesh()
        fruit.fibres()
        fruit.core()
        fruit.seeds()
    }
}

/// The slice and its light. The channels below were mixed for
/// `mixedFor` and turn with the look's own focus colour.
struct RisingKiwi {
    static let mixedFor = "#5E9EFF"
    /// Where the slice stands and how large it is, as shares of the
    /// screen: the one place both are set.
    static let centre = CGPoint(x: 0.5, y: 0.955)
    static let radius = 0.36
    /// On a portrait screen, of the width, so both sides stay on it.
    static let widest = 0.40

    let context: GraphicsContext
    let size: CGSize
    let c: CGPoint
    let r: CGFloat
    let turn: LookAccentTurn

    init(pen: LookPatternPen) {
        context = pen.context
        size = pen.size
        c = pen.at(Self.centre.x, Self.centre.y)
        r = Self.radius(in: pen.size)
        turn = LookAccentTurn(from: Self.mixedFor, to: pen.inks.accent)
    }

    /// The picker's caption stands on the picture multiplied by a
    /// deep blue, so the white core thins through clear blue; a dark
    /// colour laid over it turned grey.
    static func captionShade(_ inks: LookGroundInks) -> LookCaptionShade {
        let turn = LookAccentTurn(from: mixedFor, to: inks.accent)
        return LookCaptionShade(
            stops: [
                .init(color: turn.color(26, 70, 122), location: 0),
                .init(color: turn.color(36, 98, 160), location: 0.5),
                .init(color: turn.color(110, 190, 250), location: 0.78),
                .init(color: turn.color(255, 255, 255), location: 1),
            ],
            blend: .multiply,
            // Past the slice it would draw a dark band in the glow.
            widest: { 2 * radius(in: $0) }
        )
    }

    /// The tone round the focused window: the light a little way off
    /// the rim.
    static func quiet(_ inks: LookGroundInks) -> String {
        let light = light(0.3)
        return LookAccentTurn(from: mixedFor, to: inks.accent)
            .hex(light.0, light.1, light.2)
    }

    static func radius(in size: CGSize) -> CGFloat {
        min(size.height * radius, size.width * widest)
    }

    /// The height the slice's radius is `radius` of; the light's
    /// distances are shares of it.
    private var unit: CGFloat { r / Self.radius }
    private var whole: Path { Path(CGRect(origin: .zero, size: size)) }

    func disc(_ share: CGFloat) -> Path {
        Path(
            ellipseIn: CGRect(
                x: c.x - r * share,
                y: c.y - r * share,
                width: 2 * r * share,
                height: 2 * r * share
            )
        )
    }

    private func radial(
        _ stops: [Gradient.Stop],
        to radius: CGFloat
    ) -> GraphicsContext.Shading {
        .radialGradient(
            Gradient(stops: stops),
            center: c,
            startRadius: 0,
            endRadius: radius
        )
    }

    func stop(
        _ location: Double,
        _ red: Double,
        _ green: Double,
        _ blue: Double,
        _ opacity: Double = 1
    ) -> Gradient.Stop {
        .init(color: turn.color(red, green, blue, opacity), location: location)
    }

    /// The light `d` away from the rim: three falloffs summed into
    /// one curve, so no edge shows between them.
    static func light(_ d: Double) -> (Double, Double, Double) {
        let hot = exp(-d / 0.030) * 0.55
        let dip = 1 - 0.16 * exp(-pow((d - 0.10) / 0.13, 2))
        let mid = exp(-d / 0.15) * dip
        let wide = exp(-pow(d / 0.37, 1.45))
        return (
            2 * wide + 22 * mid + 110 * hot,
            3 + 45 * wide + 112 * mid + 150 * hot,
            16 + 109 * wide + 126 * mid + 90 * hot
        )
    }

    func sky() {
        let reach = hypot(size.width / 2, max(c.y, size.height)) - r + 1
        let end = reach + r
        var stops = [stop(0, 150, 220, 255)]
        let count = 160
        for index in 0...count {
            // Closest together at the rim, where the curve is steep.
            let away = reach * pow(Double(index) / Double(count), 2)
            let light = Self.light(away / unit)
            stops.append(
                stop((r + away) / end, light.0, light.1, light.2)
            )
        }
        context.fill(whole, with: radial(stops, to: end))
    }

    /// Soft rays: the light brightened by a slow wave round the rim.
    func rays() {
        var dice = LookPatternDice(7)
        let waves = [(23.0, 0.5), (41, 0.3), (67, 0.2)].map {
            (turns: $0.0, share: $0.1, start: dice.roll(0...(2 * .pi)))
        }
        let cone = (0...720).map { step in
            let angle = Double(step) / 720 * 2 * .pi
            let wave = waves.reduce(0) {
                $0 + sin(angle * $1.turns + $1.start) * $1.share
            }
            return Gradient.Stop(
                color: Color(
                    .sRGB,
                    red: 1,
                    green: 1,
                    blue: 1,
                    opacity: (wave + 1) / 2
                ),
                location: Double(step) / 720
            )
        }
        var layer = context
        layer.clipToLayer {
            $0.fill(
                whole,
                with: .conicGradient(
                    Gradient(stops: cone),
                    center: c,
                    angle: .zero
                )
            )
        }
        layer.blendMode = .plusLighter
        let far = 0.5
        let stops = (0...60).map { step in
            let d = Double(step) / 60 * far
            let lit = exp(-pow((d - 0.10) / 0.13, 2)) * exp(-d / 0.15)
            return stop(
                (Self.radius + d) / (Self.radius + far),
                45,
                226,
                255,
                lit * 0.158
            )
        }
        layer.fill(whole, with: radial(stops, to: unit * (Self.radius + far)))
    }

    func flesh() {
        let stops = [
            stop(0.15, 216, 245, 255), stop(0.29, 127, 210, 255),
            stop(0.46, 31, 151, 251), stop(0.62, 14, 118, 234),
            stop(0.78, 10, 99, 216), stop(0.93, 15, 125, 240),
            stop(1, 55, 168, 255),
        ]
        context.fill(disc(1), with: radial(stops, to: r))
    }

    /// The fibres from the core outward, each three wedges deep so
    /// its sides are soft.
    func fibres() {
        var dice = LookPatternDice(19)
        var layer = context
        layer.clip(to: disc(1))
        layer.blendMode = .screen
        for index in 0..<64 {
            let angle =
                Double(index) / 64 * 2 * .pi + dice.roll(-0.02...0.02)
            let spread = dice.roll(0.010...0.028)
            let far = r * dice.roll(0.56...0.94)
            for (wide, share) in [(1.5, 0.30), (1, 0.35), (0.55, 0.35)] {
                var wedge = Path()
                wedge.move(to: point(angle, r * 0.16))
                wedge.addLine(to: point(angle - spread * wide, far))
                wedge.addLine(to: point(angle + spread * wide, far))
                wedge.closeSubpath()
                let stops = [
                    stop(0.2, 200, 242, 255, 0.95 * share),
                    stop(0.6, 90, 195, 255, 0.55 * share),
                    stop(1, 60, 160, 255, 0),
                ]
                layer.fill(wedge, with: radial(stops, to: far))
            }
        }
    }

    /// The white core, and the slice's bright rim.
    func core() {
        let share = 0.30
        let stops = [
            stop(0, 255, 255, 255), stop(0.40, 246, 253, 255),
            stop(0.60, 226, 247, 255, 0.85),
            stop(0.80, 190, 234, 255, 0.35), stop(1, 170, 226, 255, 0),
        ]
        context.fill(disc(share), with: radial(stops, to: r * share))
        context.stroke(
            disc(1),
            with: .color(turn.color(210, 242, 255)),
            lineWidth: max(0.8, r * 0.022)
        )
    }

    func point(_ angle: Double, _ away: CGFloat) -> CGPoint {
        CGPoint(x: c.x + cos(angle) * away, y: c.y + sin(angle) * away)
    }
}
