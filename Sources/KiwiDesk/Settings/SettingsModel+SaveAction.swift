import Foundation
import KiwiDeskCore

/// Primary Save action classification for Settings footer
/// (`PrimarySaveAction`, #516).
extension SettingsModel {
    /// Primary Save verb classification for Settings footer.
    enum PrimarySaveAction {
        /// Save writes init.lua verbatim.
        case saveLua
        /// Save writes stored profile file.
        case updateStoredProfile
        /// Save updates active profile and applies changes.
        case updateActiveProfile
        /// Save as New Profile modal trigger.
        case saveAsNewProfile
        /// A stored Starter's draft saved as a copy, since no Save
        /// writes the Starter (#3644 ▸ newcomers ruling 5).
        case copyStoredStarter
        /// Writes gui.json global settings only when permission is paused
        /// (#516).
        case saveGlobalsOnly
        /// Writes gui.json alone on the Starter when only global
        /// settings changed: they never belong to it (#3759).
        case saveGlobalsOnStarter
    }

    var primarySaveAction: PrimarySaveAction {
        if editingLua { return .saveLua }
        if editingStoredProfile {
            return editingStarter ? .copyStoredStarter : .updateStoredProfile
        }
        // Global changes while the core is not running only write
        // gui.json (#516, #2050).
        if coreHold != .running, core.isGuiManaged, globalsChanged {
            return .saveGlobalsOnly
        }
        // A Save never writes the Starter: it names a profile of the
        // user's own instead (#3644 ▸ newcomers ruling 5).
        if activeProfile != nil, !starterLoaded {
            return .updateActiveProfile
        }
        // Globals alone never fork the Starter; a mixed draft does,
        // whole (#3759).
        if starterLoaded, core.isGuiManaged, globalsChanged,
            !profileOwnedChanged
        {
            return .saveGlobalsOnStarter
        }
        return .saveAsNewProfile
    }

    /// Whether the loaded profile is the Starter, from Core's
    /// adoption state.
    var starterLoaded: Bool { core.profiles.activeIsStarterSetup }

    /// Why a stored Starter's copy waits: a checklist choice reaches
    /// past the page, which a copy cannot carry (#1393, #3644, #3785).
    static var starterCopyWaits: String {
        L(
            "footer.save_copy.starter_reach_blocked",
            "Saving makes a new profile from the Starter, and a new "
                + "profile can\u{2019}t change your other profiles. "
                + "Undo the change to them first."
        )
    }

    /// Whether the stored target is the Starter, read off the
    /// summaries `refreshProfiles` built.
    var editingStarter: Bool {
        guard let name = editingProfile else { return false }
        return isBuiltIn(name)
    }

    /// The one primary Save (#2049): the footer's slot and the
    /// close / quit question both read these, so their verb, gate
    /// and effect cannot drift apart. `FitGapsAction` names the
    /// verb off `primarySaveAction` with literal labels, which
    /// #818's interpolation guard reads.
    var primarySaveLabel: String {
        switch primarySaveAction {
        case .saveAsNewProfile, .copyStoredStarter:
            return L("footer.save_as_new_profile", "Save as New Profile…")
        case .saveLua, .updateStoredProfile, .updateActiveProfile,
            .saveGlobalsOnly, .saveGlobalsOnStarter:
            return L("footer.save", "Save")
        }
    }

    /// Whether the primary Save can run now.
    var primarySaveEnabled: Bool {
        // A newer build's file latches every structured Save up
        // front, before any of its writes (#2324 ruling 2).
        if activeSaveLatch != nil { return false }
        switch primarySaveAction {
        case .saveLua, .updateStoredProfile:
            return isDirty
        case .saveGlobalsOnly, .saveGlobalsOnStarter:
            return isDirty && core.isGuiManaged
        case .updateActiveProfile:
            // Blocked while permission is paused (#335).
            // A live change not saved is Save's to keep (#2262).
            return profileSaveBlockedReason == nil && updateEnabled
                && (isDirty || profileDirty || liveUnsaved)
        case .saveAsNewProfile:
            return profileSaveBlockedReason == nil
        case .copyStoredStarter:
            // A checklist choice reaches other profiles, which a copy
            // cannot carry (#1393).
            return isDirty && !copyWaitsOnReach
        }
    }

    /// Why the primary Save is greyed, where a reason exists.
    var primarySaveBlockedReason: String? {
        if let activeSaveLatch {
            return NewerFormatText.saveBlocked(activeSaveLatch)
        }
        switch primarySaveAction {
        case .updateActiveProfile:
            return profileSaveBlockedReason
        case .saveAsNewProfile:
            return profileSaveBlockedReason
        case .copyStoredStarter:
            return copyWaitsOnReach ? Self.starterCopyWaits : nil
        case .saveLua, .updateStoredProfile, .saveGlobalsOnly,
            .saveGlobalsOnStarter:
            return nil
        }
    }

    /// The newer-format latch over the primary Save; an `init.lua`
    /// Save writes no format-stamped file and is never latched. The
    /// profile's latch holds only a Save that writes it (#3993).
    var activeSaveLatch: NewerFormatOnDisk? {
        switch primarySaveAction {
        case .saveLua: return nil
        case .updateStoredProfile, .updateActiveProfile:
            return writeLatch ?? profileLatch
        case .saveAsNewProfile, .copyStoredStarter, .saveGlobalsOnly,
            .saveGlobalsOnStarter:
            return writeLatch
        }
    }

    /// Runs the primary Save. One that needs a name asks the
    /// footer for its naming prompt (`newProfileNamingRequested`).
    /// The last warning goes as it starts (#4383).
    func performPrimarySave() {
        profileWarning = nil
        commitFocusedField()
        // Read again here: a newer file may have landed since the
        // last refresh, and the refusal must precede every write.
        if primarySaveAction != .saveLua {
            readSaveLatches()
        }
        if let latch = activeSaveLatch {
            profileWarning = NewerFormatText.saveBlocked(latch)
            return
        }
        // Settings another Mac changed too are picked first (#2450).
        guard !reviewSyncConflicts() else { return }
        switch primarySaveAction {
        case .saveLua: saveLuaSource()
        case .updateStoredProfile: saveEditedProfile()
        case .updateActiveProfile: updateActiveProfile()
        case .saveGlobalsOnly: saveGlobals(mergingLiveSpaces: true)
        case .saveGlobalsOnStarter:
            saveGlobals(mergingLiveSpaces: false)
        case .saveAsNewProfile: newProfileNamingRequested = true
        // The footer asks a stored Starter's name as a copy (#3644).
        case .copyStoredStarter: newProfileNamingRequested = true
        }
        // Every Save re-checks the Hyper remap (#3550).
        core.recheckHyperKey()
    }
}
