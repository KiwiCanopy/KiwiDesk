import Foundation

/// Edit-without-activating (#18/#82): the non-adopting writes
/// behind the dashboard's stored-profile edit mode, and the one
/// shared edit-session transform they apply. Split from
/// `KiwiCore+Profiles.swift` (commands + building/persisting)
/// to stay under the file-size ceiling.
extension KiwiCore {
    /// Writes the edited tiling from `config` into the stored
    /// profile `name` **without adopting it** — no change to
    /// `current`/`dirty`, no touch to live state. Edit-without-
    /// activating for the dashboard's profile dropdown (#18).
    ///
    /// The live monitor set's pins are refreshed only when the
    /// profile already covers the connected monitors; a profile
    /// whose monitors aren't attached never gets them injected
    /// (its Canvas is read-only in that case, so `spacePins` is
    /// empty here anyway).
    ///
    /// `writingRules: false` leaves the app rule, float rule,
    /// scroll-gesture, gesture, Space history and layout cycle
    /// overrides as stored (`RuleReachFamilyParityTests`), for a caller whose
    /// `saveRuleReach` writes them — one encoder per field
    /// (#1393). The shortcut
    /// override is always this diff, against the base as stored
    /// now, so a caller writes the base first.
    /// `keysLeftOut` is what the profile leaves out of the shared
    /// shortcuts once they are saved (`keysLeftOut(by:)`, #4312).
    public func overwriteProfile(
        named name: String,
        with config: GuiConfig,
        writingRules: Bool,
        screenOrder: ScreenOrder? = nil,
        renamedSpaces: [SpaceID: SpaceID] = [:],
        keysLeftOut: [String: [String]]? = nil
    ) throws {
        var existing = try profiles.read(name: name)
        try refuseStarterSave(existing)  // #3644 ▸ newcomers ruling 5
        let stored = existing
        existing.carryPins(renamed: renamedSpaces)
        applyProfileEdits(
            from: config,
            onto: &existing,
            keysLeftOut: keysLeftOut
        )
        // A renumber of the connected setup it holds (#3647 ▸ lane 2).
        if let screenOrder,
            existing.set(matching: liveFingerprints) != nil,
            MonitorSet(monitors: screenOrder.fingerprints)
                .matches(liveFingerprints)
        {
            existing.upsert(
                MonitorSet(monitors: screenOrder.fingerprints),
                reordering: true
            )
        }
        if !writingRules {
            existing.appRules = stored.appRules
            existing.titledAppRules = stored.titledAppRules
            existing.floatRules = stored.floatRules
            existing.scrollGesture = stored.scrollGesture
            existing.gesture = stored.gesture
            existing.spaceHistory = stored.spaceHistory
            existing.modeCycle = stored.modeCycle
            existing.focusWrap = stored.focusWrap
            existing.tileRules = stored.tileRules
            existing.floatAutomatically = stored.floatAutomatically
            existing.settings.tiling.start = stored.settings.tiling.start
            existing.settings.tiling.offHidesBorders =
                stored.settings.tiling.offHidesBorders
            existing.settings.tiling.offHidesBars =
                stored.settings.tiling.offHidesBars
        }
        try profiles.write(existing)
        refreshConfigIssues()
    }

    /// Duplicates the stored profile `name` under a NEW free
    /// name derived from `requested`, carrying the pending
    /// edit-session changes — "Save copy as…" (#82). Same
    /// transform and non-adopting write as `overwriteProfile`,
    /// so live state, `current`/`dirty`, `gui.json`, and
    /// `init.lua` stay untouched. The copy inherits the
    /// source's screen count but none of its monitor sets — a
    /// combination belongs to one profile, so the copy starts
    /// dormant and claims one on its first load (#1530) —
    /// and its sparse keybinding and window-rule overrides
    /// re-diffed with the edits, an own value equal to the shared
    /// one kept (#4417); the count-default flag is NOT copied (two
    /// defaults per count would be ambiguous).
    /// Built on `profiles.read` — deliberately NOT
    /// `buildProfile`, which snapshots live tiling and would
    /// drop its behavior overrides. `reach` is the draft's checklist,
    /// whose ticks for this page decide which values are the copy's
    /// own (#4448). Returns the name actually
    /// used (`_1`, `_2`, … when `requested` is taken).
    @discardableResult
    public func copyProfile(
        named name: String,
        to requested: String,
        with config: GuiConfig,
        keysLeftOut: [String: [String]]? = nil,
        reach: RuleReachSnapshot? = nil
    ) throws -> String {
        var copy = try profiles.read(name: name)
        applyProfileEdits(
            from: config,
            onto: &copy,
            keysLeftOut: keysLeftOut,
            reach: reach,
            isCopy: true
        )
        return try writeCopy(&copy, requested: requested)
    }

    /// Writes `copy` as a new, dormant profile named from
    /// `requested` — the tail every copy door shares (#82, #3648).
    /// Returns the name it took.
    func writeCopy(
        _ copy: inout Profile,
        requested: String
    ) throws -> String {
        makeOwnCopy(
            &copy,
            named: profiles.freeName(
                base: requested.trimmingCharacters(
                    in: .whitespacesAndNewlines
                )
            ),
            keeping: nil
        )
        // A copy touches no global file, so a follower's copy whose
        // look the draft changed keeps that look as its own rather
        // than writing the shared one (#1752).
        copy.look = lookReference(forNew: copy.look)
        if copy.look == nil, let shared = sharedLook,
            !shared.isWorn(by: copy.settings)
        {
            copy.look = .own
        }
        try profiles.write(copy)
        return copy.name
    }

    /// The shared edit-session transform: writes the GUI
    /// model's profile-scoped fields onto `profile`. ONE
    /// definition, used by `overwriteProfile` and
    /// `copyProfile` — a second hand-mirror of this field
    /// list would drift (AGENTS.md §5).
    private func applyProfileEdits(
        from config: GuiConfig,
        onto profile: inout Profile,
        keysLeftOut: [String: [String]]? = nil,
        reach: RuleReachSnapshot? = nil,
        isCopy: Bool = false
    ) {
        let source = reach?.drafted(profile) ?? profile
        profile.settings = config.settings
        reach?.draftToggle(of: profile.name, into: &profile.settings.tiling)
        // Capture the display order from the GUI model (#75):
        // the config's `spaces` list is the profile's new
        // authoritative order.
        profile.spaces = config.spaces
        // Same dangling-reference guard as
        // `applyProfileScopedState` (#68).
        profile.fallbackSpace = config.fallbackSpace.flatMap {
            config.spaces.contains($0) ? $0 : nil
        }
        profile.lineups = config.lineups.isEmpty ? nil : config.lineups
        // Dense over the PROFILE's own spaces, which is where
        // this differs from `buildProfile`'s live ones: `spaces`
        // is profile-derived here (see `overlayProfileState`),
        // so no live-only space can leak in, and the union with
        // `spaceModes.keys` keeps a just-set mode whose space
        // has not landed in the list yet. The `.bsp` resolution
        // itself is `GuiConfig.modes(for:)`'s, one copy (#1179).
        profile.spaceModes = config.modes(
            for: Array(
                Set(config.spaces).union(config.spaceModes.keys)
            )
        )
        // Per-profile keybinding and window-rule overrides: the
        // edited modes/rules are the
        // RESOLVED sets (seeded by `overlayProfileState`);
        // store only the sparse diffs against the SAME base
        // the seed resolved onto (`baseKeyLayers()` /
        // `baseAppRules()`) — a base row the page lacks is
        // stored as removed, so a drifted base writes a lasting
        // removal (#1393). An own value equal to the base stays
        // one (`keepOwnValues`, #4417). nil when nothing is own — an
        // empty override is never persisted (O3), and
        // gui.json itself is NOT written here. A sidecar that
        // exists but fails to decode gives no trustworthy
        // base — keep the stored overrides untouched rather
        // than capturing the whole resolved sets.
        let guiOwned = isGuiManaged
        let sidecar = guiOwned ? guiConfigStore.load() : nil
        if guiOwned, guiConfigStore.exists, sidecar == nil {
            // `profile.name` is the SOURCE here even on the
            // copy path (rename happens after the transform).
            onLog(
                "profiles: gui.json unreadable — keeping the "
                    + "stored behavior "
                    + "overrides of '\(profile.name)' unchanged"
            )
        } else {
            let base = sidecar ?? guiConfigSeed()
            // The file's own marks for a caller with no draft; a copy
            // takes those the draft has not put back.
            let stored = isCopy ? nil : profile.layers?.removed
            var leaving = keysLeftOut ?? stored ?? [:]
            if isCopy, let own = profile.layers {
                // The shared shortcuts stay as they are, so a mark the
                // draft lost with its key is still one here (#4312).
                leaving.merge(
                    own.stillLeftOut(of: base.layers, on: config.layers)
                ) { $0 + $1 }
            }
            // A base layer the page lacks is a lasting left-out
            // mark, not a pass-through (#2022).
            profile.layers = KeyLayerOverride.diff(
                base: base.layers,
                edited: config.layers,
                leaving: leaving
            )
            profile.appRules = AppRuleOverride.diff(
                base: sidecar?.appRules ?? globalRuleBase.appRules,
                edited: config.appRules,
                normalizing: AppRuleOverride.bareKey
            )
            profile.titledAppRules = AppRuleOverride.diff(
                base: sidecar?.titledAppRules
                    ?? globalRuleBase.titledAppRules,
                edited: config.titledAppRules,
                normalizing: AppTitleRule.normalizedRule
            )
            profile.floatRules = RuleListOverride.diff(
                base: sidecar?.floatRules ?? globalRuleBase.floatRules,
                edited: config.floatRules,
                normalizing: AppTitleRule.normalizedRule
            )
            profile.scrollGesture = ScrollGestureOverride.diff(
                base: base.scrollGesture,
                edited: config.scrollGesture
            )
            profile.gesture = LayerGestures.diff(
                base: base.gesture,
                edited: config.gesture,
                shortcutBase: base.shortcutBase
            )
            profile.spaceHistory = .sparse(
                config.spaceHistory,
                over: base.spaceHistory
            )
            profile.modeCycle = ModeCycle.sparse(
                config.modeCycle,
                over: base.modeCycle
            )
            profile.focusWrap = .sparse(
                config.focusWrap,
                over: base.focusWrap
            )
            profile.tileRules = RuleListOverride.diff(
                base: sidecar?.tileRules ?? globalRuleBase.tileRules,
                edited: config.tileRules,
                normalizing: FloatGuess.normalizedRule
            )
            profile.floatAutomatically =
                config.floatAutomatically == base.floatAutomatically
                ? nil : config.floatAutomatically
            profile.keepOwnValues(of: source, on: config)
            // `ignoreRules` is deliberately untouched: the GUI has
            // no ignore editor, so even an inert hidden tombstone must
            // survive overwrite/copy until an external edit removes it.
        }
        // The draft numbered its pins in this profile's own order,
        // `screenOrder(for:)` (#3647).
        if profile.set(matching: liveFingerprints) != nil {
            profile.takePins(
                config.spacePins,
                through: screenOrder(for: profile)
            )
        }
        profile.unpinUnlisted()
        profile.savedAt = .now
    }
}
