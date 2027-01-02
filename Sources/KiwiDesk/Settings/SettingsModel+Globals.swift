import Foundation
import KiwiDeskCore

/// Global settings persistence for `gui.json` (#516).
extension SettingsModel {
    /// Copies the `gui.json`-owned global fields — the ONE field
    /// list, and every consumer ("did a global change?", "adopt as
    /// clean") goes through it: two hand-kept copies drift
    /// silently into a save that never clears the footer, or a
    /// footer that never offers the save.
    static func copyGlobals(
        from source: GuiConfig,
        into target: inout GuiConfig
    ) {
        target.format = source.format
        target.layers = source.layers
        target.scrollGesture = source.scrollGesture
        target.gesture = source.gesture
        target.spaceHistory = source.spaceHistory
        target.modeCycle = source.modeCycle
        target.focusWrap = source.focusWrap
        target.appRules = source.appRules
        target.titledAppRules = source.titledAppRules
        target.floatRules = source.floatRules
        target.ignoreRules = source.ignoreRules
        target.tileRules = source.tileRules
        target.shortcutBase = source.shortcutBase
        target.floatAutomatically = source.floatAutomatically
        target.profileBindings = source.profileBindings
        target.spaces = source.spaces
    }

    var globalsChanged: Bool {
        guard let saved = savedSidecar else { return true }
        var probe = saved
        Self.copyGlobals(from: config, into: &probe)
        return probe != saved
    }

    /// Whether the draft changed anything outside the `gui.json`
    /// globals: a config value the clean globals laid over the
    /// draft leave apart, a staged write that always lands in a
    /// profile (`stagedProfileWrites`), or a rule-reach write Core
    /// says rewrites a profile's file, the loaded Starter's
    /// included (#3759). A new rule whose reach writes no profile's
    /// file lands in `gui.json` alone (#3785).
    var profileOwnedChanged: Bool {
        var probe = config
        Self.copyGlobals(from: cleanConfig, into: &probe)
        return probe != cleanConfig || luaSource != cleanLuaSource
            || stagedProfileWrites > 0
            || pendingReach?.writesAnyProfile(keysLeftTo: editingProfile)
                == true
    }

    /// Writes `gui.json`'s globals and lands the staged checklist
    /// and look-switch writes, never a profile's values (#516) —
    /// no global field has a monitor dependency, so the #335 gate
    /// that blocks profile saves while AX is off must not reach
    /// it. Its own narrow method: `persist(named:)` drags in
    /// warnings naming a profile this save never touched. The
    /// Starter's caller passes `mergingLiveSpaces: false` (a live
    /// Space is Keep's to declare there) and relies on
    /// `profileOwnedChanged` to leave no staged profile-file write
    /// (#3759, #3785).
    func saveGlobals(mergingLiveSpaces: Bool) {
        // Self-guarding on the CANONICAL predicate: a write that
        // can seize config ownership must not depend on its
        // callers remembering to check (§5 — refine the one
        // `isGuiManaged` predicate, never mirror it).
        if let moved = staleDraftReason {
            profileWarning = moved
            return
        }
        guard core.isGuiManaged else { return }
        // The spaces freshness net runs here too — but only when
        // live is trustworthy: on an AX-off cold boot it would
        // append StateCoordinator's boot default and the saved
        // list silently grows a spurious "1" on every save
        // (caught by a probe: the save wrote ["work","mail","1"]).
        if mergingLiveSpaces,
            core.state.workspaces.allSpaces.map(\.id) != [SpaceID(1)]
        {
            core.mergeLiveSpaces(
                into: &config,
                seededWith: seedSpaces
            )
            seedSpaces = config.spaces
        }
        saveLookReach()
        // A refused rule write stops the Save, as on every door: the
        // whole draft stays unsaved (#4071).
        guard saveRuleReach() != .failed else { return }
        do {
            try savingBindingEdits {
                if core.lua == nil {
                    // Cold paused boot: core.start() never ran, so a
                    // reload here would be the session's FIRST — it
                    // would execute init.lua, register hotkeys and
                    // retile while the dashboard says "paused". Write
                    // the store directly; start() picks the file up
                    // when permission arrives.
                    try core.guiConfigStore.save(sidecarConfig)
                } else {
                    try core.withUserMotion {
                        // Edits no mode: every live one stays.
                        try core.saveGuiConfig(
                            sidecarConfig,
                            keepingLiveModesExcept: []
                        )
                    }
                }
            }
        } catch {
            profileWarning = Self.saveFailure(error)
            core.onLog("globals save failed: \(error)")
            return
        }
        // The checklist's writes landed; its baseline moves too.
        ruleReachStored = core.ruleReachSnapshot()
        reachEdits = RuleReachEdits()
        adoptGlobalsBaseline()
    }

    /// Marks global fields clean without wiping unpersisted tiling edits.
    private func adoptGlobalsBaseline() {
        // The baseline's tiling start has the files' old names (#4485),
        // and no global copy moves it.
        cleanConfig.settings.tiling =
            draftLog.underLandedNames(cleanConfig).settings.tiling
        draftLog.renames.landFiles()
        Self.copyGlobals(from: config, into: &cleanConfig)
        var sidecar = savedSidecar ?? config
        Self.copyGlobals(from: config, into: &sidecar)
        savedSidecar = sidecar
        recomputeDirty()
        refreshProfiles()
    }
}
