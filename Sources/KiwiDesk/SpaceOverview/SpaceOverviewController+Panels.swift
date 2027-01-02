import AppKit
import KiwiDeskCore

/// An opening without window pictures: the wallpaper from its file,
/// and titles that stay true while it is up (#4528).
extension SpaceOverviewController {
    func askFirst() {
        guard opening?.art.mode == .panels else { return askFirstPictures() }
        readWallpapers()
        // Nothing to wait for.
        if opening?.readsWallpapers.isEmpty == true { draw() }
    }

    /// Where the file may not be opened, the ground's colour stays.
    func readWallpapers() {
        guard var opening else { return }
        let current = number
        opening.wallpaperRead += 1
        let read = opening.wallpaperRead
        opening.readsWallpapers = []
        for column in opening.model.columns {
            let display = column.display
            guard let picture = readWallpaper(display) else {
                opening.art.dropWallpaper(on: display)
                continue
            }
            opening.readsWallpapers.insert(display)
            Task { [weak self] in
                let picture = await picture.value
                guard let self, number == current,
                    self.opening?.wallpaperRead == read
                else { return }
                take(picture, on: column)
            }
        }
        self.opening = opening
    }

    private func take(
        _ picture: WindowPicture?,
        on column: SpaceOverviewColumn
    ) {
        guard var opening else { return }
        opening.readsWallpapers.remove(column.display)
        self.opening = opening
        if let picture {
            opening.art.take(
                wallpaper: picture,
                on: column.display,
                width: column.frame.width
            )
        } else {
            opening.art.dropWallpaper(on: column.display)
        }
        if opening.isDrawn { return redraw() }
        if opening.readsWallpapers.isEmpty { draw() }
    }

    /// A terminal's title changes many times a second, as does a
    /// resized window's size, and each owes a whole read of the desk,
    /// so they share one.
    static let lateWait: TimeInterval = 0.2

    /// A picture carries its window's title; a panel, a cell plate and
    /// a bar write it.
    func titleChanged() {
        guard let opening,
            opening.art.mode == .panels
                || opening.model.columns.contains(where: \.writesTitles)
        else { return }
        oweLateRead()
    }

    /// A stream takes its window's own shape (#4576).
    func windowResized() {
        guard opening?.art.mode == .pictures else { return }
        oweLateRead()
    }

    private func oweLateRead() {
        guard !owesLateRead else { return }
        owesLateRead = true
        let current = number
        after(Self.lateWait) { [weak self] in
            guard let self, number == current else { return }
            owesLateRead = false
            oweRead()
        }
    }
}
