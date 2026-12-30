import Foundation

/// The window-rule half of the structured apply (#55, #109):
/// the global bases and their resolve through the active
/// profile's sparse overrides.
extension KiwiCore {
    // MARK: - Rules

    /// Adopts the sidecar's Desktop bindings and Desktop memory,
    /// over what the managed block in `init.lua` set.
    func applyStructuredRules(from config: GuiConfig) {
        desktopBindings = config.profileBindings
        promotePendingBindings()
        // #1230: what each Desktop was showing, so a restart does
        // not re-scatter them.
        adoptPersistedDesktopSpaces(
            config.desktopSpaces,
            areas: config.desktopAreaSpaces
        )
    }

    func captureGlobalWindowRuleBase(from config: GuiConfig) {
        captureGlobalWindowRuleBase(
            appRules: config.appRules,
            titledAppRules: config.titledAppRules,
            floatRules: config.floatRules,
            ignoreRules: config.ignoreRules,
            tileRules: config.tileRules,
            floatAutomatically: config.floatAutomatically
        )
    }

    func captureGlobalWindowRuleBase(
        appRules: [String: SpaceID],
        titledAppRules: [String: SpaceID],
        floatRules: [String],
        ignoreRules: [String],
        tileRules: [String],
        floatAutomatically: Bool
    ) {
        globalRuleBase.appRules = AppRuleOverride.normalized(
            appRules,
            normalizing: AppRuleOverride.bareKey
        )
        globalRuleBase.titledAppRules = AppRuleOverride.normalized(
            titledAppRules,
            normalizing: AppTitleRule.normalizedRule
        )
        globalRuleBase.floatRules = FloatRules(floatRules).rawRules
        globalRuleBase.ignoreRules = IgnoreRules(ignoreRules).rawRules
        globalRuleBase.tileRules =
            FloatGuess(tileRules: tileRules)
            .tileRules
        globalRuleBase.floatAutomatically = floatAutomatically
    }

    /// Re-resolves the window rules and the shortcuts from the
    /// stored base and the active profile's file, touching nothing
    /// else — the tail of a rule write that changed no other
    /// setting (#1393). Shortcuts re-register only when `keys`,
    /// in the running layer rather than the default one.
    func refreshStructuredOverrides(keys changed: Bool) {
        guard isGuiManaged, let config = loadStructuredConfig() else {
            return
        }
        let profile = activeProfileOverrides()
        applyBehaviorOverrides(base: config, profile: profile)
        guard changed else { return }
        reregisterStoredKeys(config, profile: profile)
    }

    /// Re-registers the shortcuts from the saved files alone, in
    /// the running layer, touching no other family — the rule
    /// refresh's tail and an outside shortcut write (#1685).
    func reregisterStoredKeys(
        _ config: GuiConfig? = nil,
        profile: Profile? = nil,
        running layer: String? = nil
    ) {
        guard isGuiManaged,
            let config = config ?? loadStructuredConfig(),
            let lua = keys.lua
        else { return }
        applyStructuredKeybindings(
            layers: config.layers,
            profile: profile ?? activeProfileOverrides(),
            lua: lua,
            preferredLayer: layer ?? keys.currentLayer
        )
    }

    /// Every behaviour-override family but the shortcuts, resolved
    /// over `base` — the sidecar's, or nil to keep what `init.lua`'s
    /// verbs left — with `profile`'s sparse overrides on top. A new
    /// family applies here, never at a call site
    /// (`RuleReachFamilyParityTests`); the shortcuts stay with each
    /// caller, which owns the VM and the layer to land on.
    func applyBehaviorOverrides(base: GuiConfig?, profile: Profile?) {
        if let base { captureGlobalWindowRuleBase(from: base) }
        setResolvedWindowRules(WindowRuleOverrides(profile))
        mouse.gestures.dropped = nil
        applyGestures(
            base: base?.gesture,
            shortcutBase: base?.shortcutBase,
            profile: profile?.gesture,
            scrollBase: base?.scrollGesture,
            scrollProfile: profile?.scrollGesture
        )
        applySpaceHistory(
            base: base?.spaceHistory,
            profile: profile?.spaceHistory
        )
        applyModeCycle(base: base?.modeCycle, profile: profile?.modeCycle)
        applyFocusWrap(base: base?.focusWrap, profile: profile?.focusWrap)
    }

    /// Puts every family on its base once the live profile is gone
    /// with none after it, or its own values would outlive it and
    /// hide a shared write (#4424).
    func dropOwnValues() {
        applyBehaviorOverrides(base: nil, profile: nil)
        tiler.settings.tiling.offHidesBorders = nil
        tiler.settings.tiling.offHidesBars = nil
        repaintTilingOffStandDowns()
    }

    /// The one resolve of the window-rule families — a config load,
    /// a profile apply and a rule write; a verb writing one base
    /// re-resolves only its own family (`setFloatAutomatically`).
    func setResolvedWindowRules(_ profile: WindowRuleOverrides) {
        setResolvedAppRules(
            base: globalRuleBase.appRules,
            override: profile.appRules
        )
        setResolvedTitledAppRules(
            base: globalRuleBase.titledAppRules,
            override: profile.titledAppRules
        )
        let resolvedFloat =
            profile.floatRules?.resolved(
                onto: globalRuleBase.floatRules,
                normalizing: AppTitleRule.normalizedRule
            ) ?? globalRuleBase.floatRules
        let resolvedIgnore =
            profile.ignoreRules?.resolved(
                onto: globalRuleBase.ignoreRules,
                normalizing: IgnoreRules.normalizedRule
            ) ?? globalRuleBase.ignoreRules
        let resolvedTile =
            profile.tileRules?.resolved(
                onto: globalRuleBase.tileRules,
                normalizing: FloatGuess.normalizedRule
            ) ?? globalRuleBase.tileRules
        globalRuleBase.liveFloatAutomatically = profile.floatAutomatically
        installFloatRules(
            FloatRules(
                resolvedFloat,
                guess: globalRuleBase.guess(tileRules: resolvedTile)
            )
        )
        eventLoop.ignoreRules = IgnoreRules(resolvedIgnore)
        if mayReconcileWindowRulesNow {
            eventLoop.reconcileAll()
        }
    }

    /// Whether a window-rule write may re-check every app from
    /// this call site, or must leave that to a pass that already
    /// will.
    ///
    /// `reconcileAll` is unchunked and unbudgeted on purpose —
    /// the per-app budget is raised for a queued STEP and never
    /// for a pass, so an OS- or config-driven reconcile is never
    /// cut short (accessibility-boot-scan.md). That makes it the wrong
    /// thing to run twice, and boot ran it twice (#836); the three
    /// flags below are each a caller saying "not from here".
    ///
    /// - `defersWindowRuleReconcile` — `loadConfig` writes the
    ///   rules several times over and runs one pass itself
    ///   afterwards.
    /// - `defersRuleSweepToSwitchPass` — a bound Desktop switch's
    ///   apply (`applyBindingDeferringRuleSweep`, #2347): the
    ///   switch's own batched sweep is requested right after the
    ///   handler, which `DesktopSwitchRuleSweepSeamTests` holds.
    ///   Its cost is the one below until that batch's fold lands,
    ///   at most `SwitchReconcile.bound` later: the apply's pass
    ///   and the handler's run under the outgoing profile's
    ///   verdicts, and the fold re-places.
    /// - `defersWindowRuleReconcileToSweep` — boot. It is a flag
    ///   raised in `start()` and lowered beside the sweep's arm,
    ///   NOT a read of `BootPhase`: the phase is a readiness
    ///   signal for the menu and the tour, under the opposite
    ///   pressure (narration wants `.ready` as early as honest,
    ///   this wants it no earlier than the tail), so keying on it
    ///   would let a later "brighten the mark once the first
    ///   arrangement lands" change silently re-open the defect.
    ///   What heals it is TWO
    ///   passes, not one. The startup sweep mirrors
    ///   `reconcileAll`'s two loops per app chunked and budgeted
    ///   (`EventLoop.beginSweep`), and `drainDeferredBootApps`
    ///   covers what the sweep cannot: `perform` skips an app on
    ///   `bootScan.unresponsiveApps` outright, which is exactly
    ///   the AX-unresponsive helper #836 measured. Naming only
    ///   the sweep would leave that app's re-check promised by
    ///   nothing. `StartupSweepTests` and `StartupSweepWiringTests`
    ///   pin the sweep and its arming; `BootPhaseTests` drives the
    ///   drain.
    ///
    /// **What the deferral costs.** Not only late discovery — the
    /// skipped pass also re-CLASSIFIES windows already tracked,
    /// since `recheckFloat` stores a float verdict per window at
    /// reconcile time rather than reading the rules at retile. So
    /// where a boot-time profile load genuinely changes a rule
    /// family, `finishBoot`'s retile and session restore run
    /// under the previous verdicts and the desk re-settles when
    /// the healing pass lands, after the mark says ready. Late
    /// discovery is the milder half but not free either: `adopt`
    /// files an unseen snapshot window through `remember(_:in:)`,
    /// which returns it to its SPACE and not to its slot — and
    /// the array order is the layout order, which is what
    /// `restore` exists for.
    ///
    /// And `reconcileAll` is not only rule work at all: it also
    /// runs `syncObservation` per running app and a full
    /// `reconcile` per observed pid, so this defers window
    /// discovery, the destroy sweep and `repairRegistration()`
    /// for a refused-observer app (#675) along with the rules.
    /// All three are backstopped — the sweep and the drain cover
    /// the first two, `healSweep` the third — which is why the
    /// deferral is bounded to where a pass is about to run anyway
    /// — boot, a config load's tail, a Desktop switch's fold — and
    /// is NOT extended to a steady-state apply where nothing is
    /// queued behind it. Everything visible from
    /// this is the residue `docs/accepted-limitations.md` carries
    /// a row for.
    ///
    /// An earlier draft skipped the pass whenever the resolved
    /// rules were UNCHANGED. It is gone, and it is worth saying
    /// why so it is not re-proposed: at boot it changed nothing
    /// (the deferral already skips, rules changed or not), and
    /// everywhere else it silently dropped the three non-rule
    /// halves above from every no-op profile apply — a
    /// steady-state change with none of #836's evidence behind
    /// it.
    ///
    /// Deliberately NOT widened to "any open pass". The startup
    /// sweep publishes no displays, so a monitor change arriving
    /// during one is a change the user just made, with no later
    /// pass behind it to heal a skip.
    var mayReconcileWindowRulesNow: Bool {
        !defersWindowRuleReconcile
            && !defersWindowRuleReconcileToSweep
            && !defersRuleSweepToSwitchPass
    }

    /// The one write of the resolved app-rule tier — shared by
    /// the full apply and the profile re-apply, mirroring how
    /// both keybinding entry points funnel through
    /// `applyStructuredKeybindings`.
    func setResolvedAppRules(
        base: [String: SpaceID],
        override: AppRuleOverride?
    ) {
        state.appRules = ConfigResolver.resolvedAppRules(
            base: base,
            profile: override
        )
    }

    /// Resolves `state.titledAppRules` over the base (#3341).
    func setResolvedTitledAppRules(
        base: [String: SpaceID],
        override: AppRuleOverride?
    ) {
        state.titledAppRules = TitledSpaceRules(
            ConfigResolver.resolvedTitledAppRules(
                base: base,
                profile: override
            )
        )
    }
}

/// A profile's sparse overrides of the window-rule families, read
/// together so a resolve cannot leave one behind.
struct WindowRuleOverrides {
    var appRules: AppRuleOverride?
    var titledAppRules: AppRuleOverride?
    var floatRules: RuleListOverride?
    var ignoreRules: RuleListOverride?
    /// `tile_rules` and `float_automatically` (#2173).
    var tileRules: RuleListOverride?
    var floatAutomatically: Bool?
}

extension WindowRuleOverrides {
    /// `profile`'s overrides; none for no profile.
    init(_ profile: Profile?) {
        self.init(
            appRules: profile?.appRules,
            titledAppRules: profile?.titledAppRules,
            floatRules: profile?.floatRules,
            ignoreRules: profile?.ignoreRules,
            tileRules: profile?.tileRules,
            floatAutomatically: profile?.floatAutomatically
        )
    }
}
