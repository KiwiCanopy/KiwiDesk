import Foundation

/// The look picker's "Wear with Wallpaper" (#3977 ▸ Ruling 2026-12-18,
/// no copy): a shipped look worn with its own drawing as the
/// wallpaper, drawn on each press and saved on no look. This amends
/// #3925's copy rule, as the tour's button does (#4115); Settings
/// still saves one.
extension KiwiCore {
    /// Whether the live settings wear shipped `look` with its own
    /// drawing, as recorded; what the screens show is
    /// `showsOwnWallpaper`'s.
    func wearsOwnWallpaper(_ look: ShelfLook) -> Bool {
        tiler.settings.lookWallpaper?.isDrawing(of: look.name) == true
            && wears(look, in: tiler.settings)
    }

    /// Whether `look` is worn with its own drawing and the screens
    /// show it (#4125). Reads files: see `showsLiveWallpaper`.
    public func showsOwnWallpaper(_ look: ShelfLook) -> Bool {
        wearsOwnWallpaper(look) && showsLiveWallpaper()
    }

    /// Whether every screen showing a Desktop shows a picture of the
    /// live wallpaper (#4125). One sent a moment ago counts, since
    /// macOS reports it late (#3478); one that can't be read does not.
    /// A URL per screen and the saved looks, so ask on an event, never
    /// in a view's body.
    public func showsLiveWallpaper() -> Bool {
        guard let names = tiler.settings.lookWallpaper.map(asWorn)?.names
        else { return false }
        let landing = landingWallpapers()
        let displays = state.workspaces.allDisplays.map(\.id)
            .filter(screenShowsUserSpace)
        return !displays.isEmpty
            && displays.allSatisfy { display in
                (landing[display] ?? shownPicture(on: display))
                    .map(names.contains) ?? false
            }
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
