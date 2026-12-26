import CoreGraphics
import Foundation

/// Where the popup hangs (#4305): centred under the icon, kept on
/// the icon's screen.
enum UpdatePopupFrame {
    static let width: CGFloat = 360
    static let maxHeight: CGFloat = 560
    static let gap: CGFloat = 4
    static let margin: CGFloat = 8

    /// `screen` is the full frame of the icon's screen. The popup
    /// gives up height, never its place, on a short screen.
    static func frame(
        under anchor: NSRect,
        height: CGFloat,
        screen: NSRect
    ) -> NSRect {
        let top = min(anchor.minY, screen.maxY) - gap
        let room = top - screen.minY - margin
        let height = min(height.rounded(.up), maxHeight, max(room, 0))
        let left = screen.minX + margin
        let right = screen.maxX - margin - width
        let x = max(min(anchor.midX - width / 2, right), left)
        return NSRect(
            x: x.rounded(),
            y: top - height,
            width: width,
            height: height
        )
    }

    /// The screen an icon is on, nil when it lies on none: hidden
    /// by a menu bar tool, or pushed off the bar.
    static func screen(of anchor: NSRect, among screens: [NSRect])
        -> NSRect?
    {
        guard anchor.width > 0, anchor.height > 0 else { return nil }
        let center = NSPoint(x: anchor.midX, y: anchor.midY)
        return screens.first { NSMouseInRect(center, $0, false) }
    }
}
