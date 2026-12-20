import Foundation

/// The look picker's "Wear with Wallpaper" (#3977 ▸ Ruling 2026-12-18,
/// no copy): a shipped look worn with its own drawing as the
/// wallpaper, drawn on each press and saved on no look. This amends
/// #3925's copy rule, as the tour's button does (#4115); Settings
/// still saves one.
extension KiwiCore {
    /// Whether the live settings wear shipped `look` with its own
    /// drawing, as recorded: a picture changed outside KiwiDesk since
    /// is not seen.
    public func wearsOwnWallpaper(_ look: ShelfLook) -> Bool {
        tiler.settings.lookWallpaper?.isDrawing(of: look.name) == true
            && wears(look, in: tiler.settings)
    }

    /// Shipped `look` carrying a fresh drawing of itself for every
    /// connected screen, to wear through `wearPickedLook` or set
    /// through `setTourWallpaper`; nil where none could be drawn or the
    /// task was cancelled. No saved look names the drawing, so the
    /// launch sweep spares it only while a home or a screen shows it,
    /// or for its grace after this press, which restarts it: a
    /// hash-named file is never rewritten.
    public func lookWithOwnWallpaper(_ look: ShelfLook) async -> ShelfLook? {
        guard let drawing = await drawing(ofShipped: look),
            !Task.isCancelled
        else { return nil }
        let library = wallpaperLibrary
        for name in drawing.names {
            try? FileManager.default.setAttributes(
                [.modificationDate: wallClock()],
                ofItemAtPath: library.url(of: name).path
            )
        }
        var worn = look.admitted
        worn.wallpaper = drawing
        return worn
    }
}
