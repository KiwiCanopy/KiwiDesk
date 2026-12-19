import SwiftUI

/// The app icon's window, hidden once in each shipped look's picture
/// (owner, 2026-12-18): a left pane, and a right one split top and
/// bottom, as `assets/AppIcon.icon/Assets/window.svg` draws it. Each
/// egg is drawn by its own pattern, in that pattern's units, and
/// only while `LookPatternPen.eggs` holds.
enum LookEgg {
    /// The three panes of a window filling `frame`, with `gap`
    /// between them and the window's corners rounded by `corner`.
    static func panes(
        _ frame: CGRect,
        corner: CGFloat,
        gap: CGFloat,
        in context: GraphicsContext,
        with shading: GraphicsContext.Shading
    ) {
        let split = frame.minX + frame.width / 2
        let half = gap / 2
        var cut = Path()
        cut.addRect(
            CGRect(
                x: frame.minX,
                y: frame.minY,
                width: split - half - frame.minX,
                height: frame.height
            )
        )
        for (top, bottom) in [
            (frame.minY, frame.midY - half), (frame.midY + half, frame.maxY),
        ] {
            cut.addRect(
                CGRect(
                    x: split + half,
                    y: top,
                    width: frame.maxX - split - half,
                    height: bottom - top
                )
            )
        }
        var clipped = context
        clipped.clip(to: cut)
        clipped.fill(
            Path(roundedRect: frame, cornerRadius: corner),
            with: shading
        )
    }
}
