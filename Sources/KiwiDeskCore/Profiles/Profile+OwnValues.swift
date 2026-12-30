import Foundation

/// The own values a difference from the shared rules cannot see
/// (#4417): one equal to the shared value is still the profile's.
extension Profile {
    /// Takes every value `source` stores as its own, one equal to the
    /// shared value included: a Save as New goes on as the profile it
    /// was made from (#4509). The look, the Spaces and the tiling
    /// settings come from what is live, and the screens stay behind.
    /// `SaveAsNewOwnValueTests` asks each field which side it is on.
    mutating func takeOwnValues(of source: Profile) {
        layers = source.layers
        appRules = source.appRules
        titledAppRules = source.titledAppRules
        floatRules = source.floatRules
        ignoreRules = source.ignoreRules
        tileRules = source.tileRules
        scrollGesture = source.scrollGesture
        gesture = source.gesture
        spaceHistory = source.spaceHistory
        modeCycle = source.modeCycle
        focusWrap = source.focusWrap
        floatAutomatically = source.floatAutomatically
        lensReach = source.lensReach
    }

    /// Puts back every value `source` had as its own that `page` still
    /// holds, where the diff left it to the shared one. Shortcuts are
    /// not among them: a copy of a shared one follows it (#4299).
    mutating func keepOwnValues(of source: Profile, on page: GuiConfig) {
        appRules = Self.keeping(
            source.appRules,
            in: appRules,
            page: page.appRules,
            normalizing: AppRuleOverride.bareKey
        )
        titledAppRules = Self.keeping(
            source.titledAppRules,
            in: titledAppRules,
            page: page.titledAppRules,
            normalizing: AppTitleRule.normalizedRule
        )
        floatRules = Self.keeping(
            source.floatRules,
            in: floatRules,
            page: page.floatRules,
            normalizing: AppTitleRule.normalizedRule
        )
        tileRules = Self.keeping(
            source.tileRules,
            in: tileRules,
            page: page.tileRules,
            normalizing: FloatGuess.normalizedRule
        )
        let scroll = page.scrollGesture.fields
        let ownScroll = (source.scrollGesture?.fields ?? [:]).filter {
            scroll[$0.key] == $0.value
        }
        if !ownScroll.isEmpty {
            scrollGesture = ScrollGestureOverride(
                fields: ownScroll.merging(scrollGesture?.fields ?? [:]) { $1 }
            )
        }
        keepOwnGestures(of: source, on: page)
        if spaceHistory == nil, source.spaceHistory == page.spaceHistory {
            spaceHistory = source.spaceHistory
        }
        if modeCycle == nil, source.modeCycle == page.modeCycle {
            modeCycle = source.modeCycle
        }
        if focusWrap == nil, source.focusWrap == page.focusWrap {
            focusWrap = source.focusWrap
        }
        if floatAutomatically == nil,
            source.floatAutomatically == page.floatAutomatically
        {
            floatAutomatically = source.floatAutomatically
        }
    }

    private mutating func keepOwnGestures(
        of source: Profile,
        on page: GuiConfig
    ) {
        let held = RuleReachTable<GestureAction>.gestureSeedsUnder(
            page.gesture,
            shortcutBase: page.shortcutBase
        )
        var maps = gesture ?? LayerGestures()
        for (layer, map) in source.gesture?.maps ?? [:] {
            for (key, entry) in map.entries {
                let spelling = LayerGestureKey(layer, key).spelling
                guard let own = entry.action, held[spelling] == own,
                    maps[layer][key] == nil
                else { continue }
                maps[layer][key] = entry
            }
        }
        gesture = maps.isEmpty ? nil : maps
    }

    private static func keeping(
        _ own: AppRuleOverride?,
        in diffed: AppRuleOverride?,
        page: [String: SpaceID],
        normalizing key: AppRuleOverride.Canonical
    ) -> AppRuleOverride? {
        let held = AppRuleOverride.normalized(page, normalizing: key)
        var rules = diffed?.rules ?? [:]
        for (rule, space) in own?.normalizedRules(normalizing: key) ?? [:]
        where space != nil && held[rule] == space && rules[rule] == nil {
            rules[rule] = space
        }
        return rules.isEmpty ? nil : AppRuleOverride(rules: rules)
    }

    private static func keeping(
        _ own: RuleListOverride?,
        in diffed: RuleListOverride?,
        page: [String],
        normalizing key: (String) -> String
    ) -> RuleListOverride? {
        let held = Set(page.map(key))
        var rules = diffed?.rules ?? [:]
        for (raw, isOwn) in own?.rules ?? [:]
        where isOwn == true && held.contains(key(raw)) {
            rules[key(raw)] = true
        }
        return rules.isEmpty ? nil : RuleListOverride(rules: rules)
    }
}
