import Foundation

/// The two reset escape hatches (#634): forget the saved window
/// arrangement (tier 1) and Reset All Settings (tier 2).
extension KiwiCore {
    /// Tier 1: forget every saved window arrangement — both
    /// snapshot files, a wake snapshot held for replay, the
    /// in-memory remembered window→space map and the per-Desktop
    /// focus memory (#1207) — without touching any setting. The
    /// files regenerate from live state (the crash marker on the
    /// next autosave, the session file at the next clean quit),
    /// which is the point: current state, never a stale capture.
    public func discardSavedArrangement() {
        crash.discardSavedSnapshots()
        sleepWake.dropHeldSnapshot()
        dropRestoreDebt()  // #2626
        // The match first, through its door, so a restore line ends.
        closeCrossSession()
        state.forgetRememberedSpaces()
        forgetDesktopFocus()
        forgetStackFlips()  // #2771
        // #1230: both of this lane's records are saved
        // arrangements. The Desktop→Space map became DURABLE in
        // the same lane (`GuiConfig.desktopSpaces`), so without
        // it here "discard the saved arrangement" left the one
        // record that survives a restart standing, and the next
        // seed wrote it straight back.
        state.profilePartitioning.forgetRecords()
        forgetDesktopSpaceMemory()
        // The Desktop→Space map is the one record here that
        // outlives the process (#1230), so the discard has to
        // reach `machine.json` (#2324) — otherwise a quit right after
        // "Discard Saved Window Arrangement" re-adopts it at the
        // next boot. The other records' files are deleted
        // eagerly above for the same reason.
        persistDesktopSpaceMemory()
        onLog("saved window arrangement discarded")
    }

    /// Tier 2: back to a first-launch state for app-generated
    /// config. Trashes `gui.json` and the profiles folder (Move
    /// to Trash, so recovery stays one drag away), discards the
    /// arrangement snapshots, factory-resets the live overlay,
    /// and reloads — `loadConfig` then re-seeds the starter
    /// defaults exactly as on first launch. Deliberately
    /// untouched: `init.lua` (user-authored code — for a
    /// Lua-owned config the reload leaves its settings
    /// authoritative, as everywhere else), `palettes.json`
    /// (user-curated content), and every UserDefaults
    /// preference (language, onboarding, icon recents).
    ///
    /// The live prune BEFORE the reload matters: the first-run
    /// seed captures *live* state (`guiConfigSeed`), so
    /// deleting the files alone would write the old space list
    /// and old settings straight back into the fresh sidecar.
    ///
    /// `trash` has no default on purpose — the compiler forces
    /// every caller to choose (tests inject a hard delete; the
    /// Reset button passes `KiwiCore.moveToTrash`, the verb
    /// `sync.trash`). A defaulted
    /// parameter let a bare test call fill the real Trash with
    /// zero red; do not re-add one. A failed trash falls back
    /// to a hard
    /// delete — a surviving `gui.json` would flip the reload
    /// back onto the old sidecar and turn the confirmed wipe
    /// into a silent no-op, which is strictly worse than
    /// skipping the Trash courtesy. Returns whether both
    /// config files (`gui.json`, the profiles folder) are
    /// actually gone — the snapshot files ride
    /// `discardSavedArrangement` and are not part of the
    /// verdict; `false` (both attempts failed on the user's
    /// own config dir — effectively unreachable) leaves the
    /// log line as the trail.
    /// The production Move-to-Trash policy, held as the one
    /// named constant so the choice stays in Core while the
    /// parameter stays default-free.
    public static let moveToTrash: (URL) throws -> Void = {
        url in
        try FileManager.default.trashItem(
            at: url,
            resultingItemURL: nil
        )
    }

    @discardableResult
    public func resetAllSettings(
        trash: (URL) throws -> Void
    ) -> Bool {
        // A reset is this Mac's: following would empty the folder
        // every other Mac reads, so it stops, and the agreement
        // goes too, so following again offers Compare and Copy
        // rather than copying the reset out (#2324). The switch is
        // stored off here, so every door's reset stops it (#4186).
        followSyncFolder(nil)
        sync.storeFollows(false)
        // The palettes and looks are deliberately NOT in this list — this
        // action's whole name rests on their surviving it, which
        // is why it is "Reset All Settings" rather than a total
        // reset. `restoreSetup` passes a different set to the
        // same policy.
        let cleared = discardArtifacts(
            [
                .guiConfig, .profiles, .machineConfig, .desktopBindings,
                .syncLedger,
            ],
            reason: "reset",
            trash: trash
        )
        discardSavedArrangement()
        profiles.resetAdoption()
        spacePins = [:]
        lineups = LineupStore()
        healedSpaces = [:]
        forgetHeldSpaces()
        clearSessionScreenOrder()
        tiler.settings = TilingSettings()
        resetAppWide()
        resetSharedLook()
        // Live spaces down to the first-launch set before the
        // reload's seed reads them; windows are forwarded, so
        // nothing is stranded in a pruned space. The target
        // depends on who owns settings: a GUI-managed config's
        // first launch seeds the starter setup, but a
        // Lua-owned one (`configDeclaresManagedSettings`) never
        // gets a starter setup — its first launch is the single
        // default space plus whatever the Lua declares on the
        // reload below, so grafting starter spaces here would
        // produce a state no first launch ever shows.
        let luaOwned = configDeclaresManagedSettings
        let fresh =
            luaOwned
            ? [StateCoordinator.placeholderID]
            : starterSpaces()
        // The Lua-owned seed is a first launch's placeholder, so
        // the reload rules on it the same way (#1526).
        state.placeholderSpace =
            luaOwned ? StateCoordinator.placeholderID : nil
        for space in fresh {
            state.workspaces.ensureSpace(space)
        }
        state.workspaces.reorder(matching: fresh)
        pruneSpaces(keeping: Set(fresh), orderedBy: fresh)
        // The first-launch path proper: seeds gui.json, the
        // starter shortcuts, and the Starter profile (no
        // sidecar, no profiles left).
        loadConfig()
        resolveSpaceDisplays()
        retile(pass: .apply)
        emitSpaceChange()
        // #1145: default settings restore `desktop_reach` ON —
        // carry after the topology above settles.
        refreshStickyReach()
        onLog(
            cleared
                ? "all settings reset to defaults"
                : Self.resetLeftConfigMessage
        )
        return cleared
    }

    /// What a reset whose config files survived did, for the log
    /// and `reset_all_settings`' refusal alike (#4186).
    nonisolated static let resetLeftConfigMessage =
        "a config file could not be removed, so the old settings "
        + "were reloaded; sync following was stopped"
}
