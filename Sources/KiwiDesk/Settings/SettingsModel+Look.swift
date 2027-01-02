import Foundation
import KiwiDeskCore

/// Look application for SettingsModel (#1684).
extension SettingsModel {
    /// Every palette, bundled first, from the model's copy of the
    /// user library (#805).
    var allPalettes: [ColorPalette] {
        core.bundledPalettes + userPalettes
    }

    /// Paints `look` onto the draft — its styling and its colors
    /// — one-shot, like a palette (#375): nothing the look does
    /// not name moves. A pick, so it records the look's origin.
    func applyLook(_ look: ShelfLook) {
        look.pick(into: &config.settings)
        // The saved numbers return beneath a gap that follows the
        // border on both sides, where a difference is unseen (#4608).
        config.settings.gapsGlobal = config.settings.gapsGlobal
            .keepingBeneath(diffBaseline.settings.gapsGlobal)
    }

    /// Wears a look a gallery link added as an unsaved change, its
    /// tile marked (#1740 ▸ Step 3 decisions): on Simple's Look line
    /// while Simple shows, else on the Looks page. Call after
    /// `prepareToShow`'s reload and before the window fronts
    /// (`SettingsWindowController.show(beforeFront:)`, #2863).
    func wearLinkedLook(_ look: ShelfLook) {
        refreshLooks()
        applyLook(look)
        guard !showsSimple else { return }
        land(on: SettingsAnchor(destination: .looks))
    }

    /// Paints `colors` onto the draft — the "Keep previous colors"
    /// tick's one write — and answers whether it left the draft
    /// clean, `isDirty` being recomputed on the write (#1752).
    @discardableResult
    func paintColors(_ colors: [String: String]) -> Bool {
        ColorPalette(name: "", colors: colors).apply(to: &config.settings)
        return !isDirty
    }

    /// Whether `typed` may rename the user look `old`, Core's one
    /// verdict (#2953).
    func canRenameUserLook(_ typed: String, from old: String) -> Bool {
        core.lookNameVerdict(typed, renaming: old).isAllowed
    }

    /// Renames a user look, which keeps its place in My looks (#2860),
    /// and answers why it was not renamed, or nil (#4403). A refusal
    /// re-reads nothing: the tile its popover stands on stays.
    func renameUserLook(from old: String, to typed: String) -> String? {
        let name = typed.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            _ = try core.renameLook(from: old, to: name)
        } catch {
            return LookFailures.library
        }
        refreshLooks()
        return nil
    }

    /// Deletes a user look, answering why it was not deleted, or nil.
    func deleteUserLook(_ name: String) -> String? {
        defer { refreshLooks() }
        do {
            try core.deleteLook(name)
            return nil
        } catch {
            return LookFailures.library
        }
    }

    /// Re-reads the user looks from Core's door.
    func refreshLooks() {
        userLooks = core.userLooks
    }
}
