import KiwiDeskCore
import SwiftUI

/// A shipped look's wallpaper items (#3925): each saves a copy that
/// carries the picture through Core's doors (`KiwiCore+LookCopy`),
/// then opens the copy's rename. A failure is noted on the shipped
/// tile, since no copy exists to carry it.
extension LooksShelf {
    /// Stores what each screen shows now on a copy.
    func copyWithCurrentWallpaper(_ look: ShelfLook) {
        Task { @MainActor in
            do {
                let (copy, outcomes) =
                    try await core.copyLookWithCurrentWallpaper(look)
                let note = Self.narrate(
                    outcomes,
                    look: copy?.name ?? look.name,
                    onCopy: true
                )
                noteWallpaper(copy == nil ? note : nil, on: look.name)
                if let copy { showCopy(copy, of: look, note: note) }
            } catch {
                noteWallpaper(copyFailure(error), on: look.name)
            }
            reload()
        }
    }

    /// Stores the background KiwiDesk draws for the look on a copy.
    func copyWithOwnWallpaper(_ look: ShelfLook) {
        guard drawing.insert(look.name).inserted else { return }
        Task { @MainActor in
            defer { drawing.remove(look.name) }
            do {
                let copy = try await core.copyLookWithOwnWallpaper(look)
                noteWallpaper(
                    copy == nil ? drawingFailure : nil,
                    on: look.name
                )
                if let copy { showCopy(copy, of: look) }
            } catch {
                noteWallpaper(copyFailure(error), on: look.name)
            }
            reload()
        }
    }

    /// What a failed copy says: a picture that could not be read, or a
    /// library that could not be written.
    func copyFailure(_ error: any Error) -> String {
        error is WallpaperLibrary.Refusal
            ? unreadableWallpaper : libraryFailure
    }

    /// Picks `copy` in the draft where the shipped look is picked
    /// there — Core has worn it already where that is live — and opens
    /// its rename, with what the copy could not take as its note.
    func showCopy(
        _ copy: ShelfLook,
        of look: ShelfLook,
        note: String? = nil
    ) {
        reload()
        if core.wears(look, in: model.config.settings) {
            model.applyLook(copy)
        }
        if let note { AccessibilityNotification.Announcement(note).post() }
        copyRename = NameEditRequest(
            seed: copy.name,
            subject: copy.name,
            note: note
        )
    }

    /// Scrolls to the new copy's tile, then opens its rename: a tile
    /// outside the window is not built, and no popover opens on it.
    func openCopyRename(_ proxy: ScrollViewProxy) async {
        guard let request = copyRename else { return }
        proxy.scrollTo(request.seed, anchor: .center)
        try? await Task.sleep(for: .milliseconds(50))
        guard !Task.isCancelled else { return }
        renameRequest = request
        copyRename = nil
    }

    func copyMessage(for look: ShelfLook) -> String {
        L(
            "looks.wallpaper.copy_message",
            "Choose the wallpaper for a copy of “%1$@”. KiwiDesk saves "
                + "the copy in %2$@; the look itself stays as it is.",
            look.name,
            L("looks.mine", "My looks")
        ) + " " + wallpaperReach
    }

    static func copyFullScreenLine(screen: Int, look: String) -> String {
        L(
            "looks.wallpaper.copy.full_screen",
            "Screen %1$d shows a full-screen app, so “%2$@” has no "
                + "wallpaper for it.",
            screen,
            look
        )
    }

    private var drawingFailure: String {
        L(
            "looks.wallpaper.own_failed",
            "KiwiDesk couldn't draw this look's wallpaper."
        )
    }
}
