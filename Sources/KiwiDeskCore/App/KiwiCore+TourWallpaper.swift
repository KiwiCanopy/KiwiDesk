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
        settings.lookWallpaper?.isDrawing(of: name) == true
            && match(settings) != .none
    }
}

extension TilingSettings {
    /// Takes `picture` where these settings wear `look`, in any
    /// colours; settings wearing another look keep theirs.
    mutating func wear(
        _ picture: LookWallpaper?,
        on look: ShelfLook,
        recoloured: Bool
    ) {
        let match = look.match(self)
        guard match == .applied || recoloured && match != .none
        else { return }
        lookWallpaper = picture
    }

    /// Whether these settings carry `picture`, or the same drawing for
    /// other screens; true where neither has one.
    func carries(_ picture: LookWallpaper?) -> Bool {
        lookWallpaper == picture
            || lookWallpaper?.sharesDrawing(with: picture) == true
    }
}

extension KiwiCore {
    /// Puts `drawn`'s picture, from `lookWithOwnWallpaper`, on the live
    /// settings and the live profile, each only where it wears the
    /// look, and repaints neither. `ready` hears true once the screens
    /// show it, or macOS has taken longer than the poll, and false at
    /// once where a screen refused it or the live look moved on.
    public func setTourWallpaper(
        _ drawn: ShelfLook,
        ready: @escaping @MainActor (Bool) -> Void
    ) {
        let look = drawn.admitted
        guard let picture = look.wallpaper,
            look.match(tiler.settings) != .none
        else { return ready(false) }
        let before = tiler.settings.lookWallpaper
        lookWallpaperSeams.outcomes = [:]
        tiler.settings.lookWallpaper = picture
        writeThroughLiveProfile(
            .lookWallpaper(picture, on: look, recoloured: true)
        )
        reassertWallpaper(ifUnchangedFrom: before)
        let outcomes = lookWallpaperSeams.outcomes.values
        // A screen in full screen is skipped, unless every one is.
        guard outcomes.contains(where: { $0 != .fullScreenSpace }),
            !outcomes.contains(.refused),
            !outcomes.contains(.notInLibrary)
        else { return ready(false) }
        awaitWallpaperShown { ready(true) }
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
            && !tiler.settings.carries(baseline.live.lookWallpaper)
    }

    /// Runs `restore`, which returns the live settings to `before`, and
    /// sets its picture again after a set still under way: until that
    /// lands macOS reports the old one, so the restore sends nothing
    /// (#3478).
    func restoringWallpaper(
        to before: TilingSettings,
        _ restore: () -> Void
    ) {
        let picture = before.lookWallpaper
        if let picture, !tiler.settings.carries(picture) {
            awaitSentWallpaper { [weak self] in
                // At once, before the restore, where no set is under
                // way; or another look was picked since.
                guard let self, tiler.settings.carries(picture) else {
                    return
                }
                setWallpaper(picture)
            }
        }
        restore()
    }
}
