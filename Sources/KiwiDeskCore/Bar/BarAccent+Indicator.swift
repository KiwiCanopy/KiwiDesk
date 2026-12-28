import AppKit

/// The Space Bar's active indicator on a surface that is no Space
/// item: the front-app chip (#1856) and the lineup cell (#4230).
extension BarAccent {
    /// Draws `accent` in `hex` as the shape and width `style`
    /// names, inside `clip`, which already holds the surface's
    /// frame and is rounded here to its `radius` and `corners`.
    @MainActor
    static func paintIndicator(
        _ accent: SheenRimView,
        in clip: NSView,
        hex: String,
        style: SpaceBarLook,
        radius: CGFloat,
        corners: CACornerMask
    ) {
        clip.layer?.masksToBounds = true
        clip.layer?.cornerRadius = radius
        clip.layer?.maskedCorners = corners
        let outline = style.activeIndicator.drawsOutline
        accent.paint = sheen(
            hex,
            outline: outline ? style.resolvedHighlightWidth : nil,
            strength: style.sheen,
            drawn: true
        )
        let ink = flatInk(hex, sheen: style.sheen)
        guard let layer = accent.layer else { return }
        if outline {
            let ring = self.outline(
                in: clip.bounds,
                radius: radius,
                shelf: style.shelf
            )
            accent.frame = ring.frame
            layer.backgroundColor = nil
            layer.borderColor = ink
            layer.borderWidth = style.resolvedHighlightWidth
            layer.cornerRadius = ring.radius
        } else {
            accent.frame = edgeMarkFrame(
                in: clip.bounds,
                edge: style.edge,
                thickness: style.edgeMarkThickness
            )
            layer.borderWidth = 0
            layer.cornerRadius = 0
            layer.backgroundColor = ink
        }
    }
}
