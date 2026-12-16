import AppKit
import KiwiDeskCore
import SwiftUI

/// A shipped look's background drawn as a real wallpaper (#3925):
/// the ground the look picker fills a screen with, alone, at the
/// screen's own size. Core stores and sets it.
enum LookWallpaperDrawing {
    /// `look`'s pattern in `settings`' colours at `canvas`'s full
    /// resolution, nil for a name no pattern has.
    @MainActor static func draw(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas
    ) -> CGImage? {
        guard let pattern = LookPattern(rawValue: look) else { return nil }
        let ground = LookGround(
            settings: settings,
            pattern: pattern,
            stage: .backdrop
        )
        .frame(width: canvas.points.width, height: canvas.points.height)
        let renderer = ImageRenderer(content: ground)
        var image: CGImage?
        renderer.render(rasterizationScale: canvas.scale) { _, draw in
            image = drawn(draw, on: canvas)
        }
        return image
    }

    /// Into a bitmap of our own, as `CLIPreview` draws: `cgImage`
    /// may differ by a level from one render to the next, and one
    /// drawing must keep its library name. Opaque, so a wallpaper
    /// carries no alpha.
    private static func drawn(
        _ draw: (CGContext) -> Void,
        on canvas: ScreenCanvas
    ) -> CGImage? {
        guard
            let space = CGColorSpace(name: CGColorSpace.sRGB),
            let context = CGContext(
                data: nil,
                width: Int(canvas.pixels.width),
                height: Int(canvas.pixels.height),
                bitsPerComponent: 8,
                bytesPerRow: 0,
                space: space,
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
        else { return nil }
        context.scaleBy(x: canvas.scale, y: canvas.scale)
        draw(context)
        return context.makeImage()
    }
}
