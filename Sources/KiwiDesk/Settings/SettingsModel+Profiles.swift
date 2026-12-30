import Foundation
import KiwiDeskCore
import SwiftUI

/// Profile save, load, and preset operations for dashboard model (#36, #53).
extension SettingsModel {
    /// Explains why profile saving is blocked when accessibility is disabled
    /// (#335, #516).
    var profileSaveBlockedReason: String? {
        switch coreHold {
        case .running:
            return nil
        case .permissionMissing:
            return L(
                "profiles.save_blocked_paused",
                "Window management is paused because KiwiDesk needs "
                    + "your permission, so no screens are detected. "
                    + "Give it first — a profile saved now would "
                    + "capture no screens and never resolve."
            )
        case .notStarted:
            // The core has not run, so no screen is known (#2050).
            return L(
                "profiles.save_blocked_idle",
                "KiwiDesk isn't tiling yet, so no screens are "
                    + "detected. Start tiling first — a profile "
                    + "saved now would capture no screens and "
                    + "never resolve."
            )
        }
    }

    /// Whether the active profile can take a Save: at any screen
    /// count, which a Save adds (#3644).
    var updateEnabled: Bool {
        guard let name = activeProfile else { return false }
        return profiles.summaries.contains { $0.name == name }
    }

    /// Persists edited tiling into the active profile; refreshes its setup.
    func updateActiveProfile() {
        guard let name = activeProfile else { return }
        droppingHiddenKeys { persist(named: name, keysLanded: &$0) }
    }

    /// Creates new profile with unique name capturing the live screen setup.
    func saveAsNewProfile(named name: String) {
        guard let free = core.profiles.newProfileName(typed: name) else {
            return
        }
        profileWarning = nil
        var landed = false
        persist(named: free, keysLanded: &landed)
    }

    /// A Settings Save is a DRAFT COMMIT (#1179): it writes the
    /// draft's modes to the file, never live's, then applies only
    /// the modes the draft edited. Re-applying the whole profile
    /// would destroy a standing quick-menu layout, and capturing
    /// live would save it. The capture-live path is `save_profile`,
    /// and Keep keeps layouts alone (#1790).
    ///
    /// "Edited" is `SettingsDraftDiff`'s answer, the same seam
    /// the pill count and the unsaved popover read — never a
    /// comparison re-derived beside this apply.
    ///
    /// Sets `keysLanded` once the rule half is in the files.
    @discardableResult
    private func persist(
        named name: String,
        keysLanded: inout Bool
    ) -> Bool {
        // One draft, one identity: never split a Save between the
        // page it was drawn for and a profile loaded under it.
        if let moved = staleDraftReason ?? profileLatchReason(name) {
            profileWarning = moved
            return false
        }
        core.mergeLiveSpaces(
            into: &config,
            seededWith: seedSpaces
        )
        let edited = SettingsDraftDiff.between(
            config: config,
            cleanConfig: cleanConfig,
            luaSource: luaSource,
            cleanLuaSource: cleanLuaSource
        ).editedSpaceModes
        // The checklist first (#1752), ahead of the draft reaching
        // the live screen: a profile it unticks keeps the look from
        // BEFORE this Save's edits, its re-resolve cannot paint the
        // old shared look over the draft's, and its writes precede
        // every gui.json write of the Save.
        // A failed checklist write stops the Save, as the stored
        // door's does: the ticks stay staged with its warning.
        // Saved as new off the Starter, the page's own rules and its
        // staged look switch go with the user's profile, never back
        // into the Starter (#3644).
        let starter = starterLoaded ? core.profiles.currentName : nil
        let starterLook = starter.flatMap {
            lookReachEdits.removeValue(forKey: $0)
        }
        guard saveLookReach() else {
            if let starter { lookReachEdits[starter] = starterLook }
            return false
        }
        // Only the draft's settings edits, over live as it is now
        // (#2262).
        var committing = config
        committing.settings = config.settings.rebased(
            from: cleanConfig.settings,
            onto: core.tiler.settings
        )
        committing.lineups = committedLineups
        committing.settings.tiling = keepingLiveTilingToggle(
            committing.settings.tiling
        )
        var saved = true
        do {
            try core.withUserMotion {
                _ = try core.commitDraft(
                    committing,
                    toProfile: name,
                    applyingModesFor: edited,
                    screenOrder: screenNumbering.draft,
                    renamedSpaces: spaceRenamesToCarry,
                    liveRenames: spaceRenamesLive
                )
            }
        } catch {
            core.onLog("profile save failed: \(error)")
            profileWarning =
                ProfileFailure.saveMessage(error, in: core.profiles)
            // Only a failed claim let the profile itself land.
            guard error is ProfileClaimFailed else {
                // The draft is neither stored nor live, so it stays
                // unsaved (#4072).
                if let starter { lookReachEdits[starter] = starterLook }
                return false
            }
        }
        if saved, let starter {
            rereadRuleReach(leavingOut: starter)
            reachPage = name
            suppressDirty = true
            reachEdits = reachEdits.handing(starter, to: name)
            suppressDirty = false
            if let starterLook {
                lookReachEdits[name] = starterLook
                saved = saveLookReach()
            }
        }
        let (draft, renames) = (config, draftLog.entries)
        let isCopy = reachPage != nil && name != reachPage
        let renamed = isCopy ? takeRenamesBack() : nil
        // Profile files first: the gui.json write below reloads
        // the config, which re-reads the loaded profile's rules.
        // A refusal stops the Save before that reload, which can load
        // the Desktop's bound profile under these edits (#4071).
        guard saved, saveRuleReach() != .failed,
            giveRenamed(renamed, to: name)
        else {
            suppressDirty = true
            config = draft
            draftLog.entries = renames
            suppressDirty = false
            let globals = heldGlobals
            let rules = heldRuleHalf
            // A reload drops a look switch that did not land either.
            let look = lookReachEdits
            reload()
            restoreGlobals(globals)
            restoreRuleHalf(rules)
            lookReachEdits = look
            return false
        }
        keysLanded = true
        // What the globals write refused stays unsaved too (#4077).
        let unsaved = persistGlobalsIfNeeded(editing: edited)
        reload()
        if let unsaved { restoreGlobals(unsaved) }
        return unsaved == nil
    }

    /// Persists global configuration when non-profile settings changed
    /// (#36); answers the edits a failed write left unsaved.
    private func persistGlobalsIfNeeded(
        editing edited: Set<SpaceID>
    ) -> UnsavedGlobals? {
        guard globalsChanged else { return nil }
        let held = heldGlobals
        do {
            try savingBindingEdits {
                try core.withUserMotion {
                    try core.saveGuiConfig(
                        sidecarConfig,
                        keepingLiveModesExcept: edited
                    )
                }
            }
            return nil
        } catch {
            profileWarning = Self.saveFailure(error)
            core.onLog("settings save failed: \(error)")
            return held
        }
    }

    func loadProfile(named name: String) {
        profileWarning = nil
        do {
            try core.withUserMotion { _ = try core.loadProfile(named: name) }
        } catch {
            core.onLog("profile load failed: \(error)")
            profileWarning =
                ProfileFailure.load(error, in: core.profiles).message
            // Only a failed claim let the profile itself load; after
            // any other error the draft stays (#4089).
            guard error is ProfileClaimFailed else {
                return refreshProfiles()
            }
        }
        reload()
    }

    func deleteProfile(named name: String) {
        profileWarning = nil
        do {
            try core.withUserMotion { try core.deleteProfile(named: name) }
        } catch {
            core.onLog("profile delete failed: \(error)")
            profileWarning = ProfileFailure.delete(error).message
            return refreshProfiles()
        }
        reload()
    }

    /// Makes `name` this Mac's default for `count` screens, or
    /// leaves the count with none for nil; a refusal warns. Every
    /// Settings control naming a count comes here (#4088).
    func setDefaultProfile(_ name: String?, count: Int) {
        profileWarning = nil
        do {
            try core.setDefaultProfile(name, count: count)
        } catch {
            profileWarning = L(
                "profiles.default_failed",
                "Changing the default profile failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("default profile save failed: \(error)")
        }
        refreshProfiles()
    }

    /// Renames profile file, references, and active edit target.
    func renameProfile(from old: String, to new: String) {
        let name = new.trimmed
        guard name != old, !name.isEmpty else { return }
        profileWarning = nil
        do {
            try core.renameProfile(from: old, to: name)
        } catch {
            profileWarning = L(
                "profiles.rename_failed",
                "Renaming failed: %1$@",
                NewerFormatText.detail(error)
            )
            core.onLog("profile rename failed: \(error)")
            return
        }
        if target == .storedProfile(old) {
            target = .storedProfile(name)
        }
        reload()
    }
}

/// Saved profile summary for profile list and resolution (#36, #789, #678).
struct ProfileSummary: Identifiable {
    let name: String
    /// What a Desktop binding names (#2324).
    let profileID: ProfileID
    /// The screen counts it knows (#3644).
    let counts: Set<Int>
    let sets: [[String]]
    /// Holds no screen combination (#1530).
    var isDormant = false
    /// The counts it is this Mac's default for (#3648, #3644); a
    /// dormant one may be.
    let defaultCounts: Set<Int>
    let matchesLive: Bool
    let matchesConnectedCount: Bool
    let spaceCount: Int
    let shortcutOverrideCount: Int
    /// The built-in Starter, which no user save writes (#3644).
    let isBuiltIn: Bool
    /// The one Starter file the Profiles page and KiwiHub show
    /// for every Starter file (`ProfileManager.starterRow`).
    var isStarterRow = false
    var id: String { name }

    /// Whether it is this Mac's default for some count; a reader of
    /// one count asks `defaultCounts` (#4091).
    var isDefaultForAnyCount: Bool { !defaultCounts.isEmpty }

    /// Whether it knows `count` screens: its counts are
    /// `Profile.screenCounts`, which names 0 for a profile that knows
    /// no screens.
    func knows(count: Int) -> Bool { counts.contains(count) }

    /// The one count a caption or an order naming a single number
    /// takes: `connected` where the profile knows it, else its
    /// lowest. Every GUI reader collapsing `counts` goes through it.
    func shownCount(connected: Int) -> Int {
        knows(count: connected) ? connected : lowestCount
    }

    /// Its lowest count, the order key where no count is connected.
    var lowestCount: Int { counts.min() ?? 0 }
}

/// Unparseable profile with failure cause (#246).
struct BrokenProfile: Identifiable, Equatable {
    let name: String
    let cause: ProfileBrokenCause
    var id: String { name }
}

/// Resolution verdict and screen count for profile loading card (#678).
struct ProfileResolution: Equatable {
    let verdict: ProfileVerdict
    let screens: Int
}
