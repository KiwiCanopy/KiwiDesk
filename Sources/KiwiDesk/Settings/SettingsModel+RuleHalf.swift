import KiwiDeskCore

/// The draft's rule half after a rule write (#1393): adopted as
/// clean where it landed; where it did not, dropped for the globals
/// write and put back as unsaved edits.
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
        reachEdits = RuleReachEdits()
        suppressDirty = false
        recomputeDirty()
    }

    /// The page's rule half as a failed write left it (#4071): the
    /// draft and what it was drawn over. Only the fields
    /// `copyRuleHalf` names are read from the two configs.
    struct RuleHalf {
        let config: GuiConfig
        let clean: GuiConfig
        let stored: RuleReachSnapshot?
        let reachEdits: RuleReachEdits
        let bindings: BindingEdits
    }

    /// Drops the draft's rule half, so a globals write after a
    /// failed or refused rule write carries the stored rules. The
    /// Save hands the answer to `restoreRuleHalf` once it is done,
    /// or the edits are lost (#4071). The Desktop bindings wait too:
    /// writing one can load another profile, whose page would then
    /// take these rules.
    func dropRuleHalf() -> RuleHalf {
        let held = RuleHalf(
            config: config,
            clean: cleanConfig,
            stored: ruleReachStored,
            reachEdits: reachEdits,
            bindings: bindingEdits
        )
        config.profileBindings = cleanConfig.profileBindings
        Self.copyRuleHalf(from: cleanConfig, into: &config)
        reachEdits = RuleReachEdits()
        return held
    }

    /// Puts a dropped rule half back with its baseline and stored
    /// table, so the next Save repeats the whole write. A table read
    /// anew lacks the refused profile, whose file does not decode,
    /// and that Save would leave it out and read as clean. The
    /// baseline is then older than a file that landed before the
    /// refusal, until a Save or a reload.
    func restoreRuleHalf(_ held: RuleHalf) {
        suppressDirty = true
        ruleReachStored = held.stored
        Self.copyRuleHalf(from: held.clean, into: &cleanConfig)
        Self.copyRuleHalf(from: held.config, into: &config)
        held.bindings.apply(to: &config.profileBindings)
        reachEdits = held.reachEdits
        suppressDirty = false
        recomputeDirty()
    }

    private static func copyRuleHalf(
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
        // `step_length` is no rule: it rides the globals write.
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
