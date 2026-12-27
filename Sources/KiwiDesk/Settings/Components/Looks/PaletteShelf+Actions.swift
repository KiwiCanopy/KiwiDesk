import AppKit
import KiwiDeskCore
import SwiftUI
import UniformTypeIdentifiers

/// Palette shelf mutation and file action handlers (#375), each
/// through Core's palette doors (#2875).
extension PaletteShelf {
    /// The one re-read after a shelf mutation (#805).
    func reload() {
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

    /// Validation evaluated on typed name string (#843), Core's
    /// one verdict (#2953).
    func canSave(_ typed: String) -> Bool {
        core.paletteNameVerdict(typed).isAllowed
    }

    /// "Overwrite" when the name is an existing user palette, else
    /// "Save" — the Finder duplicate-file idiom.
    func saveLabel(_ typed: String) -> String {
        core.paletteNameVerdict(typed) == .overwrites
            ? L("palettes.overwrite", "Overwrite")
            : L("palettes.save", "Save")
    }

    /// The caption under the field, or nil while there is
    /// nothing to say.
    func saveNotice(_ typed: String) -> String? {
        if core.paletteNameVerdict(typed) == .bundled {
            return L(
                "palettes.reserved",
                "That name is a built-in palette — choose another."
            )
        }
        let live = ColorPaletteKeys.extract(
            from: model.config.settings
        )
        let all = core.allPalettes
        if let matching = all.first(where: {
            $0.isApplied(matching: live)
        }) {
            return L(
                "palettes.already_saved",
                "These colors are already saved as “%1$@”.",
                matching.name
            )
        }
        return nil
    }

    /// Saves the draft's colors; a refusal keeps the popover open.
    func saveCurrent(_ typed: String) {
        let name = trimmed(typed)
        guard canSave(name) else { return }
        note(saveFailure(name))
        if failure == nil { saveRequest = nil }
        reload()
    }

    /// Saves under `name`, answering why it was not saved, or nil.
    func saveFailure(_ name: String) -> String? {
        PaletteFailures.reason(PaletteFailures.library) {
            try core.savePalette(
                named: name,
                from: model.config.settings
            )
        }
    }

    /// The next free "My Palette N" for the save field's default.
    func nextUserName() -> String {
        core.freePaletteName(
            base: L("palettes.default_name", "My Palette")
        )
    }

    // MARK: - Rename / delete

    /// A rename is allowed to a name Core's verdict allows (#2953).
    func canRename(_ typed: String, from oldName: String) -> Bool {
        core.paletteNameVerdict(typed, renaming: oldName).isAllowed
    }

    /// Per-tile rename binding seeded from request (#843).
    func renameBinding(
        _ name: String
    ) -> Binding<NameEditRequest?> {
        Binding(
            get: {
                renameRequest?.subject == name
                    ? renameRequest : nil
            },
            set: { if $0 == nil { renameRequest = nil } }
        )
    }

    func renamePalette(_ typed: String, from oldName: String) {
        let name = trimmed(typed)
        guard canRename(name, from: oldName) else { return }
        note(renameFailure(name, from: oldName))
        // A refusal keeps the popover open on the name typed, and
        // the tile it stands on: a re-read may drop that tile.
        guard failure == nil else { return }
        renameRequest = nil
        model.refreshLooks()
        reload()
    }

    /// Renames, answering why it was not renamed, or nil.
    func renameFailure(_ name: String, from oldName: String) -> String? {
        PaletteFailures.reason(PaletteFailures.library) {
            try core.renamePalette(from: oldName, to: name)
        }
    }

    /// Deletes a palette and directs focus to the neighbouring tile (#816).
    func deletePalette(_ name: String) {
        let neighbour = neighbourAfterDeleting(name)
        note(deleteFailure(name))
        reload()
        guard failure == nil else { return }
        returningTile = neighbour
    }

    /// Deletes, answering why it was not deleted, or nil.
    func deleteFailure(_ name: String) -> String? {
        PaletteFailures.reason(PaletteFailures.library) {
            try core.deletePalette(name)
        }
    }

    func neighbourAfterDeleting(_ name: String) -> String? {
        DeletionFocus.neighbour(
            after: name,
            in: userPalettes.map(\.name)
        )
    }

    // MARK: - Export / import

    func exportPalette(_ palette: ColorPalette) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "\(palette.name).json"
        guard panel.runModal() == .OK, let url = panel.url
        else { return }
        note(exportFailure(palette, to: url))
    }

    /// Writes the file, answering why it was not written, or nil.
    func exportFailure(_ palette: ColorPalette, to url: URL) -> String? {
        PaletteFailures.reason(PaletteFailures.export) {
            try core.exportPalette(palette, to: url)
        }
    }

    func importPalette() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        guard panel.runModal() == .OK, let url = panel.url
        else { return }
        note(importFailure(from: url))
        reload()
    }

    /// Imports the file, answering why it was not taken, or nil.
    func importFailure(from url: URL) -> String? {
        PaletteFailures.reason(PaletteFailures.library) {
            try core.importPalette(from: url)
        }
    }
}
