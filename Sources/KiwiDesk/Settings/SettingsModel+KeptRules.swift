import KiwiDeskCore

extension SettingsModel {
    /// Lays `page`'s values as the files hold them now over `config`
    /// wherever they differ from `old`, the draft's last read: every
    /// family a keep can write (`RuleReachGuiParityTests` ▸
    /// `keptRulesNameEveryFamily`), each under the name `renames` says
    /// `config` has for its Space or lineup (#4477).
    static func takeKeptRules(
        _ stored: RuleReachSnapshot,
        page: String,
        over old: GuiConfig,
        renames: inout RenameRecord,
        into config: inout GuiConfig
    ) {
        takeKeptLists(
            stored,
            page: page,
            over: old,
            renames: &renames,
            into: &config
        )
        takeKeptGestures(
            stored,
            page: page,
            over: old,
            renames: &renames,
            into: &config
        )
        let auto =
            stored.floatAutomatically.resolved(
                RuleReachTable<Bool>.floatAutomaticallyKey,
                for: page
            ) ?? stored.floatAutomatically.floatAutomaticallyBase
        if auto != old.floatAutomatically {
            config.floatAutomatically = auto
        }
        let wrap =
            stored.focusWrap.resolved(
                RuleReachTable<FocusWrap>.focusWrapKey,
                for: page
            ) ?? stored.focusWrap.focusWrapBase
        if wrap != old.focusWrap { config.focusWrap = wrap }
        let cycle =
            stored.modeCycle.resolved(
                RuleReachTable<[LayoutMode]>.modeCycleKey,
                for: page
            ) ?? stored.modeCycle.modeCycleBase
        if cycle != old.modeCycle { config.modeCycle = cycle }
        let history =
            stored.spaceHistory.resolved(
                RuleReachTable<SpaceHistoryKind>.spaceHistoryKey,
                for: page
            ) ?? stored.spaceHistory.spaceHistoryBase
        if history != old.spaceHistory { config.spaceHistory = history }
    }

    private static func takeKeptLists(
        _ stored: RuleReachSnapshot,
        page: String,
        over old: GuiConfig,
        renames: inout RenameRecord,
        into config: inout GuiConfig
    ) {
        let apps = stored.appRules.resolved(for: page)
        for app in Set(old.appRules.keys).union(apps.keys)
        where old.appRules[app] != apps[app] {
            config.appRules[app] = renames.take(
                apps[app],
                at: .init(.appRule, AppRuleOverride.bareKey(app))
            )
        }
        let titled = stored.titledAppRules.resolved(for: page)
        for rule in Set(old.titledAppRules.keys).union(titled.keys)
        where old.titledAppRules[rule] != titled[rule] {
            config.titledAppRules[rule] = renames.take(
                titled[rule],
                at: .init(.titledRule, AppTitleRule.normalizedRule(rule))
            )
        }
        config.floatRules = moved(
            config.floatRules,
            from: old.floatRules,
            to: stored.floatRules.resolved(for: page).values.flatMap { $0 },
            by: AppTitleRule.normalizedRule
        )
        config.tileRules = moved(
            config.tileRules,
            from: old.tileRules,
            to: stored.tileRules.resolved(for: page).values.flatMap { $0 },
            by: FloatGuess.normalizedRule
        )
    }

    /// `rules` with what left between `old` and `new` taken out and
    /// what came in added, compared as `normalized` spells them.
    private static func moved(
        _ rules: [String],
        from old: [String],
        to new: [String],
        by normalized: (String) -> String
    ) -> [String] {
        let was = Set(old.map(normalized))
        let now = Set(new.map(normalized))
        let gone = was.subtracting(now)
        let kept = rules.filter { !gone.contains(normalized($0)) }
        return kept
            + now.subtracting(was).subtracting(kept.map(normalized)).sorted()
    }

    private static func takeKeptGestures(
        _ stored: RuleReachSnapshot,
        page: String,
        over old: GuiConfig,
        renames: inout RenameRecord,
        into config: inout GuiConfig
    ) {
        let was = old.scrollGesture.fields
        let fields = stored.scrollGestures.resolved(for: page)
        config.scrollGesture = config.scrollGesture.writing(
            fields.filter { was[$0.key] != $0.value }
        )
        let length = stored.storedScrollBase.stepLength
        if length != old.scrollGesture.stepLength {
            config.scrollGesture.stepLength = length
        }
        let maps = RuleReachTable<GestureAction>.gestureMap(
            over: stored.gestures.resolved(for: page),
            shortcutBase: stored.gestureShortcutBase
        )
        for layer in Set(maps.layers).union(old.gesture.layers) {
            let keys = Set(maps[layer].entries.keys)
                .union(old.gesture[layer].entries.keys)
            for key in keys where maps[layer][key] != old.gesture[layer][key] {
                config.gesture[layer][key] = renames.take(
                    maps[layer][key],
                    at: LayerGestureKey(layer, key)
                )
            }
        }
    }
}
