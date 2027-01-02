import KiwiDeskCore

/// The draft's rule half after a rule write (#1393): adopted as
/// clean where it landed; where it did not, put back as unsaved
/// edits over the page the Save reloads.
extension SettingsModel {
    /// Takes a rule half that landed as the draft's baseline, so
    /// only what did not land stays unsaved.
    func adoptRuleHalf() {
        suppressDirty = true
        cleanConfig.appRules = config.appRules
        cleanConfig.titledAppRules = config.titledAppRules
        cleanConfig.floatRules = config.floatRules
        cleanConfig.scrollGesture = config.scrollGesture
        // A gesture map a staged base switch moved is read against
        // that base (#3444): kept with it, as the layers are.
        if config.shortcutBase == cleanConfig.shortcutBase {
            cleanConfig.gesture = config.gesture
        } else {
            // The files have the new Space names even so (#4435).
            cleanConfig.gesture = diffBaseline.gesture
        }
        cleanConfig.spaceHistory = config.spaceHistory
        cleanConfig.modeCycle = config.modeCycle
        cleanConfig.focusWrap = config.focusWrap
        cleanConfig.tileRules = config.tileRules
        cleanConfig.floatAutomatically = config.floatAutomatically
        cleanConfig.settings.tiling = config.settings.tiling
        // Not the layers: a stored page's own shortcut diff is the
        // tiling write's, which is what failed.
        ruleReachStored = core.ruleReachSnapshot()
        draftLog.renames.landRules()
        // They stay unsaved, and so does how far each of their rows goes.
        var keys = RuleReachEdits()
        keys.reach[.key] = reachEdits.reach[.key]
        keys.removal[.key] = reachEdits.removal[.key]
        keys.releasedKeys = reachEdits.releasedKeys
        reachEdits = keys
        suppressDirty = false
        recomputeDirty()
    }

    /// Re-reads the stored tables under a draft that stays. A fresh
    /// page or a landed Save takes `ruleReachSnapshot()` instead.
    /// `held` is the draft's table where a reload already replaced it.
    func rereadRuleReach(
        leavingOut: String? = nil,
        over held: RuleReachSnapshot? = nil
    ) {
        ruleReachStored = core.ruleReachSnapshot(
            leavingOut: leavingOut,
            carrying: held ?? ruleReachStored
        )
    }

    /// The page's rule half as a refused write left it (#4071): the
    /// draft, what it was drawn over, and the page. Only the fields
    /// `copyRuleHalf` names are read from the two configs.
    struct RuleHalf {
        let config: GuiConfig
        let clean: GuiConfig
        let stored: RuleReachSnapshot?
        let reachEdits: RuleReachEdits
        let renames: RenameRecord
        let landedSpaces: [SpaceID: SpaceID]
        let page: String?
    }

    var heldRuleHalf: RuleHalf {
        RuleHalf(
            config: config,
            clean: cleanConfig,
            stored: ruleReachStored,
            reachEdits: reachEdits,
            renames: pageRenames,
            landedSpaces: draftLog.fromFiles(replayedSpaces),
            page: reachPage
        )
    }

    /// Puts a rule half back over a reloaded page with the baseline
    /// and stored table it was drawn on, so the next Save repeats the
    /// whole write. A table read anew lacks the refused profile, whose
    /// file does not decode, and that Save would leave it out and read
    /// as clean. It names its own page too, so a Save over another one
    /// refuses (`pageMoved`). The baseline is older than a file that
    /// landed before the refusal, until a Save or a reload. Its Space
    /// names are older too, which `landedSpaces` says (#4485).
    func restoreRuleHalf(_ held: RuleHalf) {
        suppressDirty = true
        ruleReachStored = held.stored
        reachPage = held.page
        Self.copyRuleHalf(from: held.clean, into: &cleanConfig)
        Self.copyRuleHalf(from: held.config, into: &config)
        reachEdits = held.reachEdits
        draftLog.renames = held.renames
        draftLog.landedSpaces = held.landedSpaces
        suppressDirty = false
        recomputeDirty()
    }

    static func copyRuleHalf(
        from source: GuiConfig,
        into target: inout GuiConfig
    ) {
        target.appRules = source.appRules
        target.titledAppRules = source.titledAppRules
        target.floatRules = source.floatRules
        target.layers = source.layers
        // Drafted beside the layers it moves (#1870): never kept
        // without them.
        target.shortcutBase = source.shortcutBase
        // `step_length` is no rule: it goes with the globals.
        let stepLength = target.scrollGesture.stepLength
        target.scrollGesture = source.scrollGesture
        target.scrollGesture.stepLength = stepLength
        target.gesture = source.gesture
        target.spaceHistory = source.spaceHistory
        target.modeCycle = source.modeCycle
        target.focusWrap = source.focusWrap
        target.tileRules = source.tileRules
        target.floatAutomatically = source.floatAutomatically
        target.settings.tiling = source.settings.tiling
    }
}
