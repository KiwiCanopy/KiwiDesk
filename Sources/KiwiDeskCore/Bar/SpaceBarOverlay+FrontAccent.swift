import AppKit

/// The front-app chip's active indicator (#1856): the Space Bar's
/// own outline or edge mark, at the shelf's highlight width, in
/// the front app's `resolvedFocusedHighlightColor` — the chip IS
/// the focused window, so it is always drawn.
extension SpaceBarOverlay {
    /// Lays the indicator over the chip at `rect`, clipped to its
    /// `radius` like a Space item's (`SpaceBarItemView` ▸
    /// `layoutAccent`), over the chip's border.
    func layoutFrontAccent(
        in rect: CGRect,
        radius: CGFloat,
        style: SpaceBarLook,
        horizontal: Bool
    ) {
        frontAccentClip.isHidden = false
        frontAccentClip.frame = rect
        BarAccent.paintIndicator(
            frontAccent,
            in: frontAccentClip,
            hex: style.resolvedFocusedHighlightColor,
            style: style,
            radius: radius,
            // The run's last place, as `chipEndPad` reads it.
            corners: ItemCornerMask.mask(
                shelf: style.shelf,
                first: false,
                last: true,
                outlined: style.activeIndicator.drawsOutline,
                horizontal: horizontal
            )
        )
    }
}
