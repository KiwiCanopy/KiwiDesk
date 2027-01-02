import CoreGraphics

/// Pure geometry of one focus-border ring (#278).
struct BorderGeometry: Equatable {
    /// Layering order in window stack determining overlap visibility (#357).
    enum Order: Sendable, Equatable {
        case above
        case below
    }

    /// Overlay window frame in AX coordinates.
    private(set) var overlayFrame: CGRect
    /// Total stroke width including overlap.
    let lineWidth: CGFloat
    /// Corner radius of stroke centerline path.
    let cornerRadius: CGFloat
    /// Outward margin for glow bloom expansion (#358); 0 when
    /// glow is off. Part of `outwardReach` since #1378: gaps
    /// fitted to the border and the float inset clear the bloom on the
    /// focused side, while a hand-set gap may still let it bleed.
    let glowMargin: CGFloat
    /// The stroke's `BorderSheen` strength (#1644), 0 for none. A
    /// paint flag, not geometry, carried here so the redraw check
    /// (`BorderRingLayers.draw`) sees it.
    var sheen: CGFloat = 0

    /// The same ring at the origin: what it draws, without where.
    var atOrigin: BorderGeometry {
        var copy = self
        copy.overlayFrame.origin = .zero
        return copy
    }

    /// Below-order cushion to close the squircle corner seam
    /// (#361). Kept to a sliver because a below-order ring lingers
    /// through a minimize genie (macOS reports the minimize only
    /// once the window lands at the Dock) and the shrinking window
    /// un-masks the overlap as a band this thick. Nudge up if a
    /// faint corner seam ever shows.
    static let hiddenOverlapCushion: CGFloat = 0.1

    /// Corner reveal depth for square ring behind rounded window (#361).
    static func squareHiddenOverlap(
        systemRadius: CGFloat
    ) -> CGFloat {
        let tuck = 1 - CGFloat(2).squareRoot() / 2
        return systemRadius * tuck + hiddenOverlapCushion
    }

    /// Above-order visible overlap cap (#311 hybrid): capped to
    /// `min(visible / 2, this)` so the ring stays predominantly
    /// outside the window; the outer edge stays at
    /// `systemRadius + visible` regardless — only the inner edge
    /// moves, so fit-gaps' reach is unchanged.
    static let aboveVisibleLapCap: CGFloat = 1

    /// Computes ring geometry for `windowFrame` in AX coordinates.
    /// `glowBlur` arrives RESOLVED (`BorderStyle.resolvedGlowBlur`
    /// — width-scaled auto or the explicit size, #533/#551), so
    /// the geometry math stays free of style resolution.
    static func compute(
        windowFrame: CGRect,
        width: CGFloat,
        cornerStyle: BorderStyle.CornerStyle,
        order: Order = .below,
        systemRadius: CGFloat = GeometryUtils
            .systemWindowCornerRadius,
        glowBlur: CGFloat = 0,
        sheen: CGFloat = 0
    ) -> BorderGeometry {
        let visible = Self.clamp(width)
        let overlap = overlap(
            for: cornerStyle,
            order: order,
            visible: visible,
            systemRadius: systemRadius
        )
        let stroke = visible + overlap
        // The rounded stroke's outer edge stays concentric with the
        // target at `systemRadius + visible`. Square has no radius.
        let radius =
            cornerStyle == .square
            ? 0 : max(0, systemRadius + visible - stroke / 2)
        let margin = max(0, glowBlur)
        let reach = outwardReach(width: width, glowBlur: glowBlur)
        return BorderGeometry(
            overlayFrame: windowFrame.insetBy(
                dx: -reach,
                dy: -reach
            ),
            lineWidth: stroke,
            cornerRadius: radius,
            glowMargin: margin,
            sheen: sheen
        )
    }

    /// How far the ring reaches *outward* past the window edge
    /// (pt): the stroke plus the glow's bloom (#1378), `glowBlur`
    /// arriving RESOLVED like `compute`'s — 0 for the unfocused
    /// ring, which has none. `border.fit_gaps` and the float inset
    /// size from this so the gap math matches what the renderer
    /// draws (`BorderGeometryTests ▸ outwardReachMatchesCompute`).
    static func outwardReach(
        width: CGFloat,
        glowBlur: CGFloat
    ) -> CGFloat {
        clamp(width) + max(0, glowBlur)
    }

    /// The stroke depth beyond the visible width. `below`-order tucks
    /// it behind the target (a generous, masked seam allowance);
    /// `above`-order laps it onto the target (a visible hairline,
    /// capped) — see the constants for the full rationale.
    private static func overlap(
        for style: BorderStyle.CornerStyle,
        order: Order,
        visible: CGFloat,
        systemRadius: CGFloat
    ) -> CGFloat {
        switch order {
        case .below:
            switch style {
            case .rounded: hiddenOverlapCushion
            case .square:
                squareHiddenOverlap(systemRadius: systemRadius)
            }
        case .above:
            min(visible / 2, aboveVisibleLapCap)
        }
    }

    private static func clamp(_ width: CGFloat) -> CGFloat {
        min(BorderStyle.maxWidth, max(BorderStyle.minWidth, width))
    }
}
