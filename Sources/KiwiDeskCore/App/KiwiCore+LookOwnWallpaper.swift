import Foundation

/// The look picker's "Wear with Wallpaper" (#3977 ▸ Ruling 2026-12-18,
/// no copy): a shipped look worn with its own drawing as the
/// wallpaper, drawn on each press and saved on no look. This amends
/// #3925's copy rule for that button alone; Settings still saves one.
extension KiwiCore {
    /// Whether the live settings wear shipped `look` with its own
    /// drawing, as recorded: a picture changed outside KiwiDesk since
    /// is not seen.
    public func wearsOwnWallpaper(_ look: ShelfLook) -> Bool {
        guard case .drawn(let name, _)? = tiler.settings.lookWallpaper,
            name == look.name
        else { return false }
        return wears(look, in: tiler.settings)
    }

    /// Shipped `look` carrying a fresh drawing of itself for every
    /// connected screen, to wear through `wearPickedLook`; nil where
    /// none could be drawn or the task was cancelled, which keeps no
    /// picture. The caller wears it in the same main-actor turn, so no
    /// cancel can land between this check and the wear.
    public func lookWithOwnWallpaper(_ look: ShelfLook) async -> ShelfLook? {
        guard let drawing = await drawing(ofShipped: look) else { return nil }
        guard !Task.isCancelled else {
            trashUnnamedWallpapers(drawing.names)
            return nil
        }
        var worn = look.admitted
        worn.wallpaper = drawing
        return worn
    }

    /// After a wear, the drawing `before` wore, where another picture now
    /// shows in its place: a shipped look's drawing is drawn again on
    /// demand, so one no home names is not kept (#3977). A wear that
    /// sets no picture leaves it, since it still shows on the desk.
    func trashReplacedDrawing(_ before: LookWallpaper?) {
        guard let before, case .drawn = before,
            let now = tiler.settings.lookWallpaper, now != before
        else { return }
        trashUnnamedWallpapers(before.names)
    }
}
