import AppKit
import KiwiDeskCore
import SwiftUI

/// A shipped look's background drawn as a real wallpaper (#3925):
/// the ground the look picker fills a screen with, alone, at the
/// screen's own size. Core stores and sets it.
enum LookWallpaperDrawing {
    /// The pixels filled in one main-actor turn, some 55 ms of the
    /// slowest pattern: a 6K screen in one turn would hold every
    /// shortcut and retile for three seconds, while half the pixels
    /// save 11 ms a turn and take half as long again in all. A PDF
    /// page drawn off the main actor is no way out, as it drops a
    /// gradient's alpha.
    static let strip = 400_000

    /// `look`'s pattern in `settings`' colours at `canvas`'s full
    /// resolution, filled in strips of `strip` pixels with the main
    /// actor free between them; nil for a name no pattern has, or
    /// once cancelled.
    @MainActor static func draw(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas,
        strip: Int
    ) async -> CGImage? {
        guard let pattern = LookPattern(rawValue: look),
            let context = bitmap(canvas)
        else { return nil }
        let ground = LookGround(
            settings: settings,
            pattern: pattern,
            stage: .backdrop
        )
        .frame(width: canvas.points.width, height: canvas.points.height)
        let renderer = ImageRenderer(content: ground)
        let rows = max(1, strip / max(1, context.width))
        for row in stride(from: 0, to: context.height, by: rows) {
            // A yield may resume before the run loop serves a key.
            if row > 0 { try? await Task.sleep(for: .milliseconds(2)) }
            guard !Task.isCancelled else { return nil }
            renderer.render(rasterizationScale: canvas.scale) { _, draw in
                context.saveGState()
                context.clip(
                    to: CGRect(
                        x: 0,
                        y: row,
                        width: context.width,
                        height: rows
                    )
                )
                context.scaleBy(x: canvas.scale, y: canvas.scale)
                draw(context)
                context.restoreGState()
            }
        }
        return context.makeImage()
    }

    /// The `LookDrawer` the app installs.
    @MainActor static func draw(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas
    ) async -> CGImage? {
        await draw(look, settings, canvas, strip: strip)
    }

    /// A bitmap of our own, as `CLIPreview` draws into: `cgImage` may
    /// differ by a level from one render to the next, and one drawing
    /// must keep its library name. Opaque, so a wallpaper carries no
    /// alpha.
    private static func bitmap(_ canvas: ScreenCanvas) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGContext(
            data: nil,
            width: Int(canvas.pixels.width),
            height: Int(canvas.pixels.height),
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
    }
}
