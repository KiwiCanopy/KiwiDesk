import KiwiDeskCore
import SwiftUI

/// A shipped look's wallpaper items (#3925): each saves a copy that
/// carries the picture through Core's doors (`KiwiCore+LookCopy`),
/// then opens the copy's rename. A failure is noted on the shipped
/// tile, since no copy exists to carry it.
extension LooksShelf {
    /// The new copy whose rename opens once its tile is in view.
    var copyRename: NameEditRequest? {
        get { model.lookCopies.rename }
        nonmutating set { model.lookCopies.rename = newValue }
    }

    /// Why a wallpaper action stored nothing, off its tile (#3699).
    var wallpaperNotice: WallpaperNotice? {
        get { model.lookCopies.notice }
        nonmutating set { model.lookCopies.notice = newValue }
    }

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
                noteWallpaper(Self.copyFailure(error), on: look.name)
            }
            reload()
        }
    }

    /// Wears the copy that carries the background KiwiDesk draws for the
    /// look, or saves one, by the look picker's rule (#3977).
    func copyWithOwnWallpaper(_ look: ShelfLook) {
        guard model.lookCopies.drawing.insert(look.name).inserted else {
            return
        }
        Task { @MainActor in
            defer { model.lookCopies.drawing.remove(look.name) }
            do {
                let found = try await core.lookWithOwnWallpaper(look)
                noteWallpaper(
                    found == nil ? Self.drawingFailure : nil,
                    on: look.name
                )
                if let found {
                    if found.isNew {
                        showCopy(found.look, of: look)
                    } else {
                        model.applyLook(found.look)
                        model.lookCopies.worn = found.look.name
                    }
                }
            } catch {
                noteWallpaper(Self.copyFailure(error), on: look.name)
            }
            reload()
        }
    }

    /// What a failed copy says: a picture that could not be read, or a
    /// library that could not be written.
    static func copyFailure(_ error: any Error) -> String {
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
    /// A drawing ends seconds after its click, so a popover opened
    /// meanwhile keeps the user's typing and the copy its name; the
    /// request's note then goes on the copy's tile. A copy renamed or
    /// deleted before the page came back has no tile to open on.
    func openCopyRename(_ proxy: ScrollViewProxy) async {
        guard let request = copyRename else { return }
        guard renameRequest == nil, saveRequest == nil, shareRequest == nil
        else {
            copyRename = nil
            wallpaperNotice =
                request.note.map {
                    WallpaperNotice(look: request.seed, text: $0)
                } ?? wallpaperNotice
            return
        }
        guard model.userLooks.contains(where: { $0.name == request.seed })
        else { return copyRename = nil }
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

    static var drawingFailure: String {
        L(
            "looks.wallpaper.own_failed",
            "KiwiDesk couldn't draw this look's wallpaper."
        )
    }
}
