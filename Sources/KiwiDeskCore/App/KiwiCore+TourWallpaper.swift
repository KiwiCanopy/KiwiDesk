import Foundation

/// The welcome tour's Set Look's Wallpaper (#4115): the picked look's
/// own drawing on the settings that already wear the look, and
/// nothing else of it. What its Revert does to the picture is here
/// too.
extension ShelfLook {
    /// Whether `settings` carry this look's own drawing, as recorded,
    /// in whatever colours: a palette over the look leaves the picture
    /// as it was drawn.
    public func carriesOwnDrawing(in settings: TilingSettings) -> Bool {
        guard case .drawn(let drawn, _)? = settings.lookWallpaper,
            drawn == name
        else { return false }
        return match(settings) != .none
    }
}

extension KiwiCore {
    /// Puts `drawn`'s picture, from `lookWithOwnWallpaper`, on the live
    /// settings and the live profile. The file half writes only where
    /// the look is worn there too, in any colours (`wearPicture` needs
    /// the look's own). `ready` hears whether every screen shows it;
    /// nothing is written and it hears false where the live settings
    /// no longer wear the look.
    public func setTourWallpaper(
        _ drawn: ShelfLook,
        ready: @escaping @MainActor (Bool) -> Void
    ) {
        let look = drawn.admitted
        guard let wallpaper = look.wallpaper,
            look.match(tiler.settings) != .none
        else { return ready(false) }
        let before = tiler.settings.lookWallpaper
        tiler.settings.lookWallpaper = wallpaper
        writeThroughLiveProfile(
            .settings {
                guard look.match($0) != .none else { return }
                $0.lookWallpaper = wallpaper
            }
        )
        reassertWallpaper(ifUnchangedFrom: before)
        awaitWallpaperShown { [weak self] in
            guard let self else { return }
            ready(wallpaperShown(asWorn(wallpaper)))
        }
    }

    /// Whether a Revert to `baseline`, or to now where no step wrote
    /// yet, brings a picture back. Read when asked: sync can deliver
    /// the file while the tour is open.
    public func revertReturnsWallpaper(_ baseline: TourBaseline?) -> Bool {
        let before = baseline?.live ?? tiler.settings
        return before.lookWallpaper.map { !awaitsSync($0) } ?? false
    }

    /// Whether the live picture replaced one a Revert to `baseline`
    /// brings back: what a press alone gives Revert to undo.
    public func hasReplacedWallpaper(of baseline: TourBaseline) -> Bool {
        revertReturnsWallpaper(baseline)
            && !wearsPicture(of: baseline.live)
    }

    /// Runs `restore`, which returns the live settings to `before`,
    /// and sets `before`'s picture once more after a set still under
    /// way: macOS reports the old picture until that one lands
    /// (#3478), so the restore's own set would find nothing to do and
    /// the tour's picture would stay. The wait starts first, since it
    /// follows the picture live when it is asked.
    func restoringWallpaper(
        to before: TilingSettings,
        _ restore: () -> Void
    ) {
        if let picture = before.lookWallpaper, !wearsPicture(of: before) {
            awaitWallpaperShown { [weak self] in
                // At once, before the restore, where no set is under
                // way; or another look was picked since.
                guard let self, wearsPicture(of: before) else { return }
                setWallpaper(picture)
            }
        }
        restore()
    }

    /// Whether the live settings carry `settings`' picture, or the same
    /// drawing with a screen more.
    private func wearsPicture(of settings: TilingSettings) -> Bool {
        let live = tiler.settings.lookWallpaper
        return live == settings.lookWallpaper
            || live?.sharesDrawing(with: settings.lookWallpaper) == true
    }
}
