import AppKit
import KiwiDeskCore
import SwiftUI
import UniformTypeIdentifiers

/// Look shelf actions (#1684). Every library write goes through
/// Core's one door (`KiwiCore+Looks`); this file narrates.
extension LooksShelf {
    var core: KiwiCore { model.core }

    func reload() {
        model.refreshLooks()
        model.refreshPalettes()
    }

    func trimmed(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Keeps why an action did nothing, or nil, and speaks it: at
    /// the write, so a retry refused the same way speaks again.
    func note(_ reason: String?) {
        failure = reason
        guard let reason else { return }
        AccessibilityNotification.Announcement(reason).post()
    }

    // MARK: - Save current

    /// Core's one verdict on the typed name (#2953).
    func canSave(_ typed: String) -> Bool {
        core.lookNameVerdict(typed).isAllowed
    }

    func saveLabel(_ typed: String) -> String {
        core.lookNameVerdict(typed) == .overwrites
            ? L("looks.overwrite", "Overwrite")
            : L("looks.save", "Save")
    }

    /// Why a typed name cannot be saved, said before the save.
    func saveNotice(_ typed: String) -> String? {
        guard core.lookNameVerdict(typed) == .bundled else { return nil }
        return L(
            "looks.reserved",
            "That name is a built-in look — choose another."
        )
    }

    /// Saves the draft's look; a refusal keeps the popover open.
    func saveCurrent(_ typed: String) {
        let name = trimmed(typed)
        guard canSave(name) else { return }
        do {
            try core.saveLook(named: name, from: model.config.settings)
            note(nil)
            saveRequest = nil
        } catch {
            note(LookFailures.library)
        }
        reload()
    }

    func nextUserName() -> String {
        core.freeLookName(base: defaultName)
    }

    private var defaultName: String {
        L("looks.default_name", "My Look")
    }

    // MARK: - Rename / delete

    func canRename(_ typed: String, from oldName: String) -> Bool {
        model.canRenameUserLook(typed, from: oldName)
    }

    func renameBinding(_ name: String) -> Binding<NameEditRequest?> {
        Binding(
            get: { renameRequest?.subject == name ? renameRequest : nil },
            set: { if $0 == nil { renameRequest = nil } }
        )
    }

    func renameLook(_ typed: String, from oldName: String) {
        guard canRename(typed, from: oldName) else { return }
        note(model.renameUserLook(from: oldName, to: typed))
        // A refusal keeps the popover open on the name typed.
        guard failure == nil else { return }
        renameRequest = nil
        reload()
    }

    /// Deletes a look and returns focus to its neighbour (#816).
    func deleteLook(_ name: String) {
        let neighbour = DeletionFocus.neighbour(
            after: name,
            in: model.userLooks.map(\.name)
        )
        note(model.deleteUserLook(name))
        reload()
        guard failure == nil else { return }
        returningTile = neighbour
    }

    // MARK: - Export / import

    /// Writes the look, which owns its colors (#1752), so the file
    /// stands alone on another Mac.
    func exportLook(_ look: ShelfLook) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "\(look.name).json"
        // Unchecked by default: a wallpaper is often a personal
        // photo (#3478 ▸ Export).
        let include = look.wallpaper.map { _ in
            NSButton(
                checkboxWithTitle: L(
                    "looks.export.include_wallpaper",
                    "Include wallpaper (%1$@)",
                    look.name
                ),
                target: nil,
                action: nil
            )
        }
        include?.state = .off
        panel.accessoryView = include
        guard panel.runModal() == .OK, let url = panel.url else { return }
        note(
            exportFailure(
                look,
                to: url,
                includingWallpaper: include?.state == .on
            )
        )
    }

    /// Writes the file, answering why it was not written, or nil.
    func exportFailure(
        _ look: ShelfLook,
        to url: URL,
        includingWallpaper: Bool
    ) -> String? {
        do {
            try core.exportLook(
                look,
                to: url,
                includingWallpaper: includingWallpaper
            )
            return nil
        } catch {
            return LookFailures.export
        }
    }

    func importLook() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        var withWallpaper = true
        if core.lookFileCarriesWallpaper(at: url) {
            guard let answer = askImportWallpaper() else { return }
            withWallpaper = answer
        }
        do {
            try core.importLook(
                from: url,
                fallbackName: defaultName,
                withWallpaper: withWallpaper
            )
            note(nil)
        } catch LookStore.StoreError.invalidFile {
            note(
                L(
                    "looks.import_failed",
                    "That file isn't a KiwiDesk look."
                )
            )
        } catch LookStore.StoreError.newerLookFile {
            note(
                L(
                    "looks.import_newer",
                    "This look was made by a newer KiwiDesk. "
                        + "Update KiwiDesk to import it."
                )
            )
        } catch {
            note(LookFailures.library)
        }
        reload()
    }

    /// Whether to bring a look file's wallpaper in; nil cancels.
    /// With is the default, since the sender opted in (#3478).
    private func askImportWallpaper() -> Bool? {
        let alert = NSAlert()
        alert.messageText = L(
            "looks.import.wallpaper.title",
            "This look comes with a wallpaper"
        )
        alert.informativeText = L(
            "looks.import.wallpaper.body",
            "Applying the look sets its wallpaper on each screen's "
                + "current Desktop."
        )
        alert.addButton(
            withTitle: L(
                "looks.import.with_wallpaper",
                "Import with Wallpaper"
            )
        )
        alert.addButton(
            withTitle: L(
                "looks.import.without_wallpaper",
                "Import without Wallpaper"
            )
        )
        alert.addButton(withTitle: L("looks.import.cancel", "Cancel"))
        switch alert.runModal() {
        case .alertFirstButtonReturn: return true
        case .alertSecondButtonReturn: return false
        default: return nil
        }
    }
}
