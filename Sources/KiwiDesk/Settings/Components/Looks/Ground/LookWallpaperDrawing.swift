import AppKit
import KiwiDeskCore
import SwiftUI

/// A shipped look's background drawn as a real wallpaper (#3925):
/// the ground the look picker fills a screen with, alone, at the
/// screen's own size. Core makes the picture, stores and sets it.
enum LookWallpaperDrawing {
    /// `look`'s pattern in `settings`' colours at `canvas`'s size, as
    /// one PDF page, nil for a name no pattern has. A page, as only
    /// the recording needs the main actor: filling a 6K bitmap here
    /// would hold every shortcut and retile for seconds.
    @MainActor static func draw(
        _ look: String,
        _ settings: TilingSettings,
        _ canvas: ScreenCanvas
    ) -> Data? {
        guard let pattern = LookPattern(rawValue: look) else { return nil }
        let ground = LookGround(
            settings: settings,
            pattern: pattern,
            stage: .backdrop
        )
        .frame(width: canvas.points.width, height: canvas.points.height)
        let page = NSMutableData()
        var drew = false
        ImageRenderer(content: ground).render { size, draw in
            var box = CGRect(origin: .zero, size: size)
            guard let consumer = CGDataConsumer(data: page),
                let context = CGContext(
                    consumer: consumer,
                    mediaBox: &box,
                    nil
                )
            else { return }
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
            context.closePDF()
            drew = true
        }
        return drew ? page as Data : nil
    }
}
