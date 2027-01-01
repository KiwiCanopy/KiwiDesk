import Foundation
import KiwiDeskCore

/// Stored-profile save actions and override affordances
/// (#18, #55 phase 7, #64).
extension SettingsModel {
    /// Duplicates edited stored profile as a new copy target (#82).
    func saveEditedProfileCopy(named requested: String) {
        guard let source = editingProfile else { return }
        let trimmed = requested.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !trimmed.isEmpty else { return }
        profileWarning = nil
        do {
            let page = writtenPage(of: source)
            let created = try core.copyProfile(
                named: source,
                to: trimmed,
                with: page.config,
                keysLeftOut: page.leftOut,
                reach: encodedReach
            )
            target = .storedProfile(created)
            reload()
        } catch {
            profileWarning = L(
                "profiles.copy_failed",
                "Copying failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("profile copy failed: \(error)")
        }
    }

    /// The stored page `name` and the shared chords it leaves out, both
    /// in the files' spelling, which match a chord by its text (#4396).
    private func writtenPage(of name: String)
        -> (config: GuiConfig, leftOut: [String: [String]]?)
    {
        var page = config
        page.layers = encodedReach?.pageLayers(of: name) ?? config.layers
        return (page, encodedReach?.keysLeftOut(by: name))
    }

    /// Overwrites stored profile with staged configuration (#18).
    func saveEditedProfile() {
        droppingHiddenKeys(writeEditedProfile)
    }

    private func writeEditedProfile(_ keysLanded: inout Bool) {
        guard let name = editingProfile else { return }
        if let latched = writeLatchReason ?? profileLatchReason(name) {
            profileWarning = latched
            return
        }
        // The rule half first: a failed write keeps the draft
        // whole rather than committing the tiling alone.
        // Its own shortcut override is the diff `overwriteProfile`
        // takes below, against the base written here.
        // The look checklist first (#1752): its writes precede the
        // rule half's gui.json write.
        guard saveLookReach() else { return }
        // Read before the rule half is saved, which resets the table.
        let page = writtenPage(of: name)
        let rules = saveRuleReach()
        // The stored table stays too: a fresh read lacks the refused
        // profile, and the next Save would leave it out (#4071).
        guard rules != .failed else { return }
        do {
            // With a checklist the rule families are the table's,
            // already written above — one encoder per field.
            try core.overwriteProfile(
                named: name,
                with: page.config,
                writingRules: ruleReachStored == nil,
                screenOrder: screenNumbering.draft,
                renamedSpaces: spaceRenamesToCarry,
                keysLeftOut: page.leftOut
            )
        } catch {
            profileWarning = ProfileFailure.savingFailed(
                NewerFormatText.detail(error)
            )
            core.onLog("profile edit save failed: \(error)")
            // A rule half that landed is the draft's clean state;
            // one that wrote nothing stays unsaved with the rest.
            if rules == .landed { adoptRuleHalf() }
            return
        }
        keysLanded = true
        let bindings = persistBindingsIfEdited()
        core.withUserMotion {
            core.commitSharedLook(ofProfile: name)
            core.reapplyIfInEffect(name)
        }
        reload()
        if let bindings { restoreBindings(bindings) }
    }

    /// The one global leaf a stored-profile draft keeps live —
    /// the Desktop binding table — leaves it by its own write,
    /// per ENTRY onto the store's map (#1392): the user owns the
    /// rows they touched, Core owns the rest (#1147). Answers the
    /// edits a failed write left unsaved (#4077).
    private func persistBindingsIfEdited() -> BindingEdits? {
        let edits = bindingEdits
        guard !edits.isEmpty else { return nil }
        do {
            try persistBindingEdits()
            return nil
        } catch {
            profileWarning = Self.saveFailure(error)
            core.onLog("desktop bindings save failed: \(error)")
            return edits
        }
    }

    /// A failed Save's sentence: Core names a binding refusal and the
    /// GUI narrates it (#96); any other error is reported as is.
    static func saveFailure(_ error: Error) -> String {
        guard let refusal = error as? SidecarError else {
            return L(
                "settings.globals_save_failed",
                "Saving settings failed: %1$@",
                NewerFormatText.detail(error)
            )
        }
        return sidecarRefusal(refusal)
    }

    private static func sidecarRefusal(_ error: SidecarError) -> String {
        switch error {
        case .missing:
            return L(
                "settings.bindings_save.no_sidecar",
                "Desktop bindings were not saved: gui.json does "
                    + "not exist yet."
            )
        case .unreadable:
            return L(
                "settings.bindings_save.unreadable",
                "Desktop bindings were not saved: gui.json could "
                    + "not be read."
            )
        }
    }
}
