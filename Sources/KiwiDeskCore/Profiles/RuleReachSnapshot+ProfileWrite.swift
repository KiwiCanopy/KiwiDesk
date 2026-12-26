import Foundation

/// Which of a profile's families a `saveRuleReach` of the snapshot
/// rewrites — the one per-profile verdict the save's loop and the
/// Settings Starter Save (#3759) both read.
struct RuleReachProfileTouch {
    var app = false
    var titled = false
    var key = false
    var scroll = false
    var gesture = false
    var history = false
    var cycle = false
    var wrap = false
    var automatic = false
    var tiling = false
    var lens = false
    var floatOverride: RuleListOverride?
    var floatOriginal: RuleListOverride?
    var tileOverride: RuleListOverride?
    var tileOriginal: RuleListOverride?

    /// Whether the save rewrites the profile's file at all.
    var any: Bool {
        app || titled || key || scroll || gesture || history || cycle
            || wrap || automatic || tiling || lens
            || floatOverride != floatOriginal
            || tileOverride != tileOriginal
    }
}

extension RuleReachSnapshot {
    /// Whether `saveRuleReach(self, keysLeftTo: page)` rewrites
    /// `name`'s profile file.
    public func writesProfile(
        _ name: String,
        keysLeftTo page: String? = nil
    ) -> Bool {
        touch(name, keysLeftTo: page).any
    }

    /// Whether `saveRuleReach(self, keysLeftTo: page)` rewrites any
    /// profile's file, asked over the profiles its save loop walks
    /// (#3785).
    public func writesAnyProfile(keysLeftTo page: String? = nil) -> Bool {
        appRules.profiles.contains { writesProfile($0, keysLeftTo: page) }
    }

    func touch(
        _ name: String,
        keysLeftTo page: String?
    ) -> RuleReachProfileTouch {
        func hit<V>(_ table: RuleReachTable<V>) -> Bool {
            !(table.touched[name] ?? []).isEmpty
        }
        var touch = RuleReachProfileTouch()
        touch.app = hit(appRules)
        touch.titled = hit(titledAppRules)
        touch.key =
            name != page
            && (loadedPage?.profile == name
                ? loadedPageMoved || keyOverrideRelaid(name)
                : hit(keyLayers) || keyOverrideMoved(name))
        touch.scroll = hit(scrollGestures)
        touch.gesture =
            hit(gestures) || movedGestureProfiles.contains(name)
        touch.history = hit(spaceHistory)
        touch.cycle = hit(modeCycle)
        touch.wrap = hit(focusWrap)
        touch.automatic = hit(floatAutomatically)
        touch.tiling = hit(tilingStart) || hit(tilingOffHides)
        touch.lens =
            (lensReach[name] ?? [:]) != (fileLensReach[name] ?? [:])
        touch.floatOriginal = storedFloatOverrides[name]
        touch.floatOverride = floatRules.floatRuleOverride(
            for: name,
            original: touch.floatOriginal
        )
        touch.tileOriginal = storedTileOverrides[name]
        touch.tileOverride = tileRules.floatRuleOverride(
            for: name,
            original: touch.tileOriginal
        )
        return touch
    }
}
