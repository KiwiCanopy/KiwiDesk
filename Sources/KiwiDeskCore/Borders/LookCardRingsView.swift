import AppKit

/// A look card's focus rings (#3777): the live ring's own layers
/// (`BorderRingLayers`) around each of the card's windows, chosen
/// by the live rule (`KiwiCore.borderSpecs`).
@MainActor
public final class LookCardRingsView: LookCardChromeView {
    private(set) var rings: [BorderRingLayers] = []

    /// Draws one ring around `spec`'s window as it asks. The card
    /// draws every ring over the windows, so each takes the
    /// above-order geometry, whose stroke laps no deeper than 1 pt
    /// over its window: a behind-order ring's hidden overlap would
    /// show.
    func add(_ spec: BorderManager.Spec) {
        let geometry = BorderGeometry.compute(
            windowFrame: spec.frame,
            width: spec.width,
            cornerStyle: spec.cornerStyle,
            order: .above,
            glowBlur: spec.glowBlur,
            sheen: spec.sheen
        )
        let ring = BorderRingLayers()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        ring.container.frame = local(geometry.overlayFrame)
        // The view is flipped; the ring's paths are drawn y-up.
        ring.container.isGeometryFlipped = true
        ring.draw(
            geometry: geometry,
            colorHex: spec.colorHex,
            // Built before it joins a window; the card shrinks it.
            scale: 2
        )
        CATransaction.commit()
        layer?.addSublayer(ring.container)
        rings.append(ring)
    }
}
