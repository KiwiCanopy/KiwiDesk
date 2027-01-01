import Foundation

/// The own values a difference from the shared rules cannot see
/// (#4417): one equal to the shared value is still the profile's.
extension Profile {
    /// Takes every value `source` stores as its own, one equal to the
    /// shared value included, and drops the rest; nil has none. A save
    /// under any name but the loaded profile's goes on as that profile
    /// (#4509, #4519). The look, the Spaces and the tiling settings
    /// come from what is live, and the screens stay behind.
    /// `SaveAsNewOwnValueTests` asks each field which side it is on.
    mutating func takeOwnValues(of source: Profile?) {
        for value in OwnValue.all { value.take(&self, source) }
    }

    /// The kinds of own value `self` stores and `after` does not hold
    /// as they were, by the names a reply uses, sorted. A look of its
    /// own is one, though the save and not `takeOwnValues` writes it
    /// (#4520).
    func ownValuesReplaced(in after: Profile) -> [String] {
        var names = OwnValue.all.filter { $0.isReplaced(self, after) }
            .map(\.name)
        let sameLook =
            after.look == look
            && LookBody(of: after.settings) == LookBody(of: settings)
        if look == .own, !sameLook { names.append("look") }
        return names.sorted()
    }

    /// Keeps every value `source` had as its own the profile's, as
    /// `page` holds it now: the diff leaves one equal to the shared
    /// value out, edited to it or not (#4448). Shortcuts are not among
    /// them: a copy of a shared one follows it (#4299).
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
        let ownScroll = page.scrollGesture.fields.filter {
            source.scrollGesture?.fields[$0.key] != nil
        }
        if !ownScroll.isEmpty {
            scrollGesture = ScrollGestureOverride(
                fields: ownScroll.merging(scrollGesture?.fields ?? [:]) { $1 }
            )
        }
        keepOwnGestures(of: source, on: page)
        if source.spaceHistory != nil { spaceHistory = page.spaceHistory }
        if source.modeCycle != nil { modeCycle = page.modeCycle }
        if source.focusWrap != nil { focusWrap = page.focusWrap }
        if source.floatAutomatically != nil {
            floatAutomatically = page.floatAutomatically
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
            for key in map.entries.keys where maps[layer][key] == nil {
                let spelling = LayerGestureKey(layer, key).spelling
                maps[layer][key] = held[spelling].map(GestureEntry.bound)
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
        for rule in (own?.normalizedRules(normalizing: key) ?? [:]).keys {
            if let space = held[rule] { rules[rule] = space }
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
        let stored = (own?.rules ?? [:]).filter { $0.value != false }
        for (raw, isOwn) in stored
        where isOwn == true && held.contains(key(raw)) {
            rules[key(raw)] = true
        }
        // An app whose own rules now equal the shared ones differs in
        // none, so its rules are named (#4448).
        let owned = Set(stored.keys.map { AppTitleRule.app(of: key($0)) })
        let said = Set(rules.keys.map(AppTitleRule.app))
        for rule in held {
            let app = AppTitleRule.app(of: rule)
            if owned.contains(app), !said.contains(app) { rules[rule] = true }
        }
        return rules.isEmpty ? nil : RuleListOverride(rules: rules)
    }
}
