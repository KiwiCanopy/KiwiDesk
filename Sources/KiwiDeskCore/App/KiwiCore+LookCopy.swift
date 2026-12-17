import Foundation

/// A shipped look's picture goes onto a copy (#3925): the copy is
/// saved together with its picture, so a cancel, a refused file or no
/// readable screen leaves none, and the shipped look never changes.
/// The copy is worn where the shipped look is worn.
extension KiwiCore {
    /// Saves a copy of `look` carrying the picture `data` on every
    /// screen. The over-32 MB question is the caller's.
    @discardableResult
    public func copyLook(
        _ look: ShelfLook,
        choosing data: Data
    ) throws -> ShelfLook {
        try copyLook(look, carrying: .all(wallpaperLibrary.add(data)))
    }

    /// Saves a copy of `look` carrying what each screen shows now;
    /// nil where no screen's picture could be read.
    public func copyLookWithCurrentWallpaper(
        _ look: ShelfLook
    ) async throws -> (
        copy: ShelfLook?, outcomes: [Int: CurrentWallpaperOutcome]
    ) {
        let read = await readCurrentWallpaper(keeping: nil, for: look.name)
        let copy = try read.wallpaper.map { try copyLook(look, carrying: $0) }
        return (copy, read.outcomes)
    }

    /// Saves a copy of shipped look `look` carrying its own drawn
    /// background, one per screen shape; nil where it draws none or
    /// the task was cancelled. `lookWithOwnWallpaper` asks for a copy
    /// that is there first.
    func copyLookWithOwnWallpaper(
        _ look: ShelfLook
    ) async throws -> ShelfLook? {
        guard let drawing = await drawing(ofShipped: look) else { return nil }
        guard !Task.isCancelled else {
            trashUnnamedWallpapers(drawing.names)
            return nil
        }
        return try copyLook(look, carrying: drawing)
    }

    /// Saves the copy under the next free name and wears it where the
    /// live settings wear `look` itself. A refused save trashes the
    /// picture no look names.
    func copyLook(
        _ look: ShelfLook,
        carrying wallpaper: LookWallpaper
    ) throws -> ShelfLook {
        // A look deleted while the pictures were read took them along.
        guard wallpaper.names.allSatisfy(wallpaperLibrary.has) else {
            throw WallpaperLibrary.Refusal.unreadable
        }
        let worn = wears(look, in: tiler.settings)
        var copy = look
        copy.name = freeLookName(base: look.name)
        copy.wallpaper = wallpaper
        do {
            try lookLibrary.save(copy)
        } catch {
            trashUnnamedWallpapers(wallpaper.names)
            throw error
        }
        onLookLibraryChanged()
        if worn { wearPicture(wallpaper, of: copy) }
        return copy
    }
}
