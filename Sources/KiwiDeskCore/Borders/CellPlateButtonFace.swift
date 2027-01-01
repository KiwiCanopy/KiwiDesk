import AppKit

/// How one plate button draws (#3854, owner ruling 2026-12-13):
/// an inactive window's traffic light at rest — a grey glass bead
/// with a bright rim and no symbol — and its own colour as glass,
/// symbol on, while lit. Under Reduce transparency or Increase
/// Contrast the bead is a solid fill, outlined under the latter.
@MainActor
enum CellPlateButtonFace {
    /// What the bead is drawn over: the plate's ink and the two
    /// accessibility display options.
    struct Ground: Equatable {
        /// The plate's fill wants light ink: the fill is dark.
        var lightInk: Bool
        var solid: Bool
        var outlined: Bool

        /// The live ground over a fill wanting `lightInk`, read
        /// through `LiquidGlassGate`.
        @MainActor
        static func live(lightInk: Bool) -> Ground {
            let contrast = LiquidGlassGate.increasesContrast
            return Ground(
                lightInk: lightInk,
                solid: contrast || LiquidGlassGate.reducesTransparency,
                outlined: contrast
            )
        }
    }

    /// The rim's width, near macOS's on a 14 pt button.
    static let rim: CGFloat = 0.75

    static func draw(
        _ button: CellPlateButtons.Button,
        in rect: CGRect,
        lit: Bool,
        held: Bool,
        on ground: Ground,
        rim: CGFloat = Self.rim
    ) {
        let oval = NSBezierPath(ovalIn: rect)
        let body = darkened(
            lit ? colour(button) : rest(ground),
            held
        )
        if ground.solid {
            body.setFill()
            oval.fill()
        } else {
            // Glass: lighter toward the bottom, as the system's.
            let lower = lit ? mixed(body, 0.16, .white) : body
            NSGradient(starting: body, ending: lower)?
                .draw(in: oval, angle: 90)
            drawRim(in: rect, lit: lit, on: ground, rim: rim)
        }
        if ground.outlined {
            let ring = NSBezierPath(
                ovalIn: rect.insetBy(dx: rim / 2, dy: rim / 2)
            )
            ring.lineWidth = rim
            outline(body, lit: lit, on: ground).setStroke()
            ring.stroke()
        }
        if lit { drawSymbol(button, in: rect, held: held) }
    }

    /// The bead at rest: a see-through grey over the fill, or a
    /// solid one where transparency is reduced.
    static func rest(_ ground: Ground) -> NSColor {
        switch (ground.solid, ground.lightInk) {
        case (false, true): NSColor.white.withAlphaComponent(0.2)
        case (false, false): NSColor.black.withAlphaComponent(0.03)
        case (true, true): NSColor(white: 0.42, alpha: 1)
        case (true, false): NSColor(white: 0.74, alpha: 1)
        }
    }

    /// The traffic-light colours macOS draws.
    static func colour(_ button: CellPlateButtons.Button) -> NSColor {
        switch button {
        case .close:
            NSColor(srgbRed: 1, green: 0.373, blue: 0.341, alpha: 1)
        case .minimize:
            NSColor(srgbRed: 0.996, green: 0.737, blue: 0.180, alpha: 1)
        }
    }

    /// The glass edge: bright at the top and bottom, faint at the
    /// sides on a dark fill or a lit bead; a soft shade at the
    /// sides on a light fill.
    private static func drawRim(
        in rect: CGRect,
        lit: Bool,
        on ground: Ground,
        rim: CGFloat
    ) {
        let ring = NSBezierPath(ovalIn: rect)
        ring.append(
            NSBezierPath(ovalIn: rect.insetBy(dx: rim, dy: rim))
                .reversed
        )
        ring.windingRule = .evenOdd
        let edge: NSColor
        let side: NSColor
        if lit || ground.lightInk {
            edge = .white.withAlphaComponent(lit ? 0.5 : 0.55)
            side = .white.withAlphaComponent(0)
        } else {
            edge = .black.withAlphaComponent(0.1)
            side = .black.withAlphaComponent(0.25)
        }
        // Edge colour only in the top and bottom fifth of the arc.
        let stops: [CGFloat] = [0, 0.2, 0.8, 1]
        NSGradient(
            colors: [edge, side, side, edge],
            atLocations: stops,
            colorSpace: .sRGB
        )?.draw(in: ring, angle: 90)
    }

    private static func outline(
        _ body: NSColor,
        lit: Bool,
        on ground: Ground
    ) -> NSColor {
        if lit { return mixed(body, 0.4, .black) }
        return ground.lightInk
            ? NSColor(white: 0.6, alpha: 1)
            : NSColor(white: 0.35, alpha: 1)
    }

    /// Each symbol in a deep shade of its own button's hue, as
    /// macOS draws it.
    private static func ink(_ button: CellPlateButtons.Button) -> NSColor {
        switch button {
        case .close:
            NSColor(srgbRed: 0.627, green: 0.078, blue: 0, alpha: 1)
        case .minimize:
            NSColor(srgbRed: 0.753, green: 0.333, blue: 0, alpha: 1)
        }
    }

    private static func drawSymbol(
        _ button: CellPlateButtons.Button,
        in rect: CGRect,
        held: Bool
    ) {
        let path = NSBezierPath()
        path.lineCapStyle = .round
        let c = CGPoint(x: rect.midX, y: rect.midY)
        switch button {
        case .close:
            let r: CGFloat = 2.65
            path.lineWidth = 1.7
            path.move(to: CGPoint(x: c.x - r, y: c.y - r))
            path.line(to: CGPoint(x: c.x + r, y: c.y + r))
            path.move(to: CGPoint(x: c.x - r, y: c.y + r))
            path.line(to: CGPoint(x: c.x + r, y: c.y - r))
        case .minimize:
            path.lineWidth = 2
            path.move(to: CGPoint(x: c.x - 3, y: c.y))
            path.line(to: CGPoint(x: c.x + 3, y: c.y))
        }
        darkened(ink(button), held).setStroke()
        path.stroke()
    }

    /// A held button draws darker, as a window's own does pressed.
    private static func darkened(_ colour: NSColor, _ held: Bool) -> NSColor {
        held ? mixed(colour, 0.2, .black) : colour
    }

    private static func mixed(
        _ colour: NSColor,
        _ fraction: CGFloat,
        _ other: NSColor
    ) -> NSColor {
        colour.blended(withFraction: fraction, of: other) ?? colour
    }
}
