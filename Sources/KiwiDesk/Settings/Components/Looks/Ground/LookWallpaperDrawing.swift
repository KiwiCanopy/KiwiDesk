import AppKit
import KiwiDeskCore
import SwiftUI

/// A shipped look's background drawn as a real wallpaper (#3925):
/// the ground the look picker fills a screen with, alone, at the
/// screen's own size. Core stores and sets it.
enum LookWallpaperDrawing {
    /// The pixels filled in one main-actor turn, some 25 ms of the
    /// slowest pattern: a 6K screen in one turn would hold every
    /// shortcut and retile for a second. A PDF page drawn off the main
    /// actor is no way out, as it drops a gradient's alpha.
    static let strip = 400_000

    /// `look`'s pattern in `settings`' colours at `canvas`'s full
    /// resolution, filled in 16-bit strips of `strip` pixels with the
    /// main actor free between them and dithered to 8 bits; nil for
    /// a name no pattern has, or once cancelled.
    @MainActor static func draw(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas,
        strip: Int
    ) async -> CGImage? {
        guard let pattern = LookPattern(rawValue: look),
            let whole = bitmap(canvas, bits: 8)
        else { return nil }
        let ground = LookGround(
            settings: settings,
            pattern: pattern,
            stage: .wallpaper
        )
        .frame(width: canvas.points.width, height: canvas.points.height)
        let renderer = ImageRenderer(content: ground)
        let rows = min(whole.height, max(1, strip / max(1, whole.width)))
        for row in stride(from: 0, to: whole.height, by: rows) {
            // A yield may resume before the run loop serves a key.
            if row > 0 { try? await Task.sleep(for: .milliseconds(2)) }
            guard !Task.isCancelled else { return nil }
            guard let part = bitmap(canvas, rows: rows, bits: 16) else {
                return nil
            }
            renderer.render(rasterizationScale: canvas.scale) { _, draw in
                part.translateBy(x: 0, y: CGFloat(-row))
                part.scaleBy(x: canvas.scale, y: canvas.scale)
                draw(part)
            }
            LookWallpaperDither.copy(part, into: whole, at: row)
        }
        return whole.makeImage()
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
    /// must keep its library name. Opaque, so a wallpaper
    /// carries no alpha. `rows` high, else the whole canvas.
    static func bitmap(
        _ canvas: ScreenCanvas,
        rows: Int? = nil,
        bits: Int
    ) -> CGContext? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            return nil
        }
        return CGContext(
            data: nil,
            width: Int(canvas.pixels.width),
            height: rows ?? Int(canvas.pixels.height),
            bitsPerComponent: bits,
            bytesPerRow: 0,
            space: space,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
                | (bits == 16 ? CGBitmapInfo.byteOrder16Little.rawValue : 0)
        )
    }
}
