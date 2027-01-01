import AppKit

/// The focus ring's drawing (#278, #358, #533, #1644): the stroke,
/// its glow bloom and its sheen, as layers under one container.
/// The ring's panel hosts it, and so does a look card's window
/// (#3777), so both draw one ring.
@MainActor
final class BorderRingLayers {
    /// Holds the ring's layers where the ring sits.
    let container = CALayer()
    let shape = CAShapeLayer()
    /// Secondary shadow layer stacked under ring for edge bloom density
    /// (#533).
    let glowBoost = CAShapeLayer()
    /// The sheen ramp over the stroke (#1644), masked to it, so
    /// the bloom below keeps the plain stroke's shadow.
    let sheen = CAGradientLayer()
    let sheenMask = CAShapeLayer()
    /// Cut the bloom's interior out of the two shadow layers, so
    /// an above-order glow never paints over its window.
    let shapeGlowMask = CAShapeLayer()
    let boostGlowMask = CAShapeLayer()
    private var drawn: Drawing?

    /// All a drawing reads. The geometry is moved to the origin, so
    /// a ring that only moves compares equal. The hex is what the glow
    /// and the sheen derive from; the resolved colour is compared too,
    /// since an unreadable hex draws the accent, which can change.
    private struct Drawing: Equatable {
        let geometry: BorderGeometry
        let hex: String
        let color: CGColor
        let scale: CGFloat
    }

    init() {
        // Boost below the ring so the stacked bloom never paints
        // over the crisp stroke.
        container.addSublayer(glowBoost)
        container.addSublayer(shape)
        container.addSublayer(sheen)
    }

    /// Draws `geometry` in `colorHex` into the container, whose
    /// bounds are the overlay frame's size; `scale` is the backing
    /// scale. The caller holds the transaction. A drawing that
    /// already stands is left alone: a moving ring asks every frame.
    func draw(
        geometry: BorderGeometry,
        colorHex: String,
        scale: CGFloat
    ) {
        let drawing = Drawing(
            geometry: geometry.atOrigin,
            hex: colorHex,
            color: NSColor(kiwiHex: colorHex).cgColor,
            scale: scale
        )
        guard drawing != drawn else { return }
        drawn = drawing
        render(drawing)
    }

    /// Writes the layers from `drawing` alone, so what it draws from
    /// is what `draw` compared.
    private func render(_ drawing: Drawing) {
        let geometry = drawing.geometry
        let bounds = geometry.overlayFrame
        shape.frame = bounds
        let inset = geometry.glowMargin + geometry.lineWidth / 2
        let rect = bounds.insetBy(dx: inset, dy: inset)
        shape.path = CGPath(
            roundedRect: rect,
            cornerWidth: geometry.cornerRadius,
            cornerHeight: geometry.cornerRadius,
            transform: nil
        )
        shape.lineWidth = geometry.lineWidth
        // Under the sheen the ramp is the stroke: a second one
        // beneath would stack a translucent colour's alpha.
        shape.strokeColor =
            geometry.sheen != 0
            ? NSColor.clear.cgColor
            : drawing.color
        shape.fillColor = NSColor.clear.cgColor
        shape.contentsScale = drawing.scale
        applyGlow(geometry: geometry, rect: rect, colorHex: drawing.hex)
        applySheen(geometry: geometry, rect: rect, colorHex: drawing.hex)
    }

    /// The cut-out each glow shadow layer is masked with, nil for
    /// a layer drawing unmasked.
    var glowMaskPaths: [CGPath?] {
        [shape, glowBoost].map {
            ($0.mask as? CAShapeLayer)?.path
        }
    }
}
