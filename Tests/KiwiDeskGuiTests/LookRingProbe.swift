import AppKit
import SwiftUI
import Testing

@testable import KiwiDesk
@testable import KiwiDeskCore

/// Reads the focus ring against the ground drawn beside it (#3927),
/// on the plate itself.
@MainActor
enum LookRingProbe {
    static let scale: CGFloat = 2

    /// The lowest WCAG contrast between the look's ring and the
    /// pixels just outside it, above and below the window: at its
    /// sides a narrow gap leaves only the next window's edge.
    static func lowestContrast(
        _ settings: TilingSettings,
        _ pattern: LookPattern?,
        _ size: LookPlate.Size
    ) throws -> Double {
        // Sheen and glow are the ring's own, not the ground's.
        var flat = settings
        flat.borderStyle.sheen = 0
        flat.borderStyle.glow = false
        let plate = LookPlate(
            settings: flat,
            spaceLabels: [],
            pattern: pattern,
            size: size
        )
        let drawn = try bitmap(plate.frame(width: size.height * 1.6))
        let paper = try frame(of: drawn)
        // Past the ring and the blended pixel at each of its edges.
        let out = Int((plate.ringWidth * scale).rounded(.up)) + 2
        let ring = paper.insetBy(dx: CGFloat(-out), dy: CGFloat(-out))
        var beside: [(Int, Int)] = []
        for x in Int(paper.minX)...Int(paper.maxX) {
            beside += [(x, Int(ring.minY)), (x, Int(ring.maxY))]
        }
        let contrasts = try beside.map { x, y in
            try #require(
                ColorVision.contrast(
                    flat.borderStyle.focusedColor,
                    hex(drawn, x, y)
                )
            )
        }
        return try #require(contrasts.min())
    }

    /// The focused window's paper, walked out from the middle.
    private static func frame(of plate: NSBitmapImageRep) throws -> CGRect {
        let inside = { isPaper(hex(plate, $0, $1)) }
        let (cx, cy) = (plate.pixelsWide / 2, plate.pixelsHigh / 2)
        try #require(inside(cx, cy), "no window in the middle")
        var (left, right, top, bottom) = (cx, cx, cy, cy)
        while inside(left - 1, cy) { left -= 1 }
        while inside(right + 1, cy) { right += 1 }
        while inside(cx, top - 1) { top -= 1 }
        while inside(cx, bottom + 1) { bottom += 1 }
        let frame = CGRect(
            x: left,
            y: top,
            width: right - left,
            height: bottom - top
        )
        try #require(frame.width > 40 && frame.height > 20)
        return frame
    }

    /// The window's paper, its placeholder lines, or an edge between
    /// the two: a pale grey short of white, which a ring may be.
    private static func isPaper(_ hex: String) -> Bool {
        guard let c = HexColor.parse(hex) else { return false }
        let parts = [c.red, c.green, c.blue]
        guard let low = parts.min(), let high = parts.max()
        else { return false }
        return low > 0.76 && high < 0.95 && high - low < 0.05
    }

    /// The pixel's own sRGB bytes: `colorAt` converts them from the
    /// bitmap's calibrated space and reads lighter.
    static func hex(
        _ image: NSBitmapImageRep,
        _ x: Int,
        _ y: Int
    ) -> String {
        guard let data = image.bitmapData,
            x >= 0, y >= 0, x < image.pixelsWide, y < image.pixelsHigh
        else { return "" }
        let at = y * image.bytesPerRow + x * image.samplesPerPixel
        return "#"
            + (0..<3).map { String(format: "%02X", data[at + $0]) }
            .joined()
    }

    /// Drawn into a bitmap of our own, as `CLIPreview` does: under
    /// load `cgImage` draws a gradient a level apart from one render
    /// to the next.
    static func bitmap(
        _ view: some View,
        scale: CGFloat = scale
    ) throws -> NSBitmapImageRep {
        let renderer = ImageRenderer(
            content: view.environment(\.colorScheme, .dark)
        )
        var image: CGImage?
        renderer.render(rasterizationScale: scale) { size, draw in
            guard
                let space = CGColorSpace(name: CGColorSpace.sRGB),
                let context = CGContext(
                    data: nil,
                    width: Int(size.width * scale),
                    height: Int(size.height * scale),
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                )
            else { return }
            context.scaleBy(x: scale, y: scale)
            draw(context)
            image = context.makeImage()
        }
        return NSBitmapImageRep(cgImage: try #require(image))
    }
}
