import Foundation

/// What a profile holds itself, written from the tables: a Save's
/// half (`saveRuleReach`), and what a copy of an edited page takes as
/// its source's own (`copyProfile`, #4448).
extension RuleReachSnapshot {
    /// Writes `name`'s own values of each family `touch` names onto
    /// `profile`, one equal to the base included. The shortcuts and the
    /// lens marks are the caller's.
    func writeOwnValues(
        of name: String,
        _ touch: RuleReachProfileTouch,
        into profile: inout Profile
    ) {
        if touch.app {
            profile.appRules = appRules.appRuleOverride(for: name)
        }
        if touch.titled {
            profile.titledAppRules = titledAppRules.appRuleOverride(
                for: name
            )
        }
        if touch.scroll {
            profile.scrollGesture = scrollGestures.scrollGestureOverride(
                for: name
            )
        }
        if touch.gesture {
            profile.gesture = gestures.gestureOverride(for: name)
        }
        if touch.history {
            profile.spaceHistory = spaceHistory.spaceHistoryOverride(
                for: name
            )
        }
        if touch.cycle {
            profile.modeCycle = modeCycle.modeCycleOverride(for: name)
        }
        if touch.wrap {
            profile.focusWrap = focusWrap.focusWrapOverride(for: name)
        }
        if touch.automatic {
            profile.floatAutomatically =
                floatAutomatically.floatAutomaticallyOverride(for: name)
        }
        profile.floatRules = touch.floatOverride
        profile.tileRules = touch.tileOverride
        writeTilingToggle(for: name, into: &profile.settings.tiling)
    }

    /// Writes `name`'s own start and hide values where its entry moved:
    /// one equal to the base included (#4448), nil where it follows.
    /// `isKept` leaves a key as `settings` has it.
    func writeTilingToggle(
        for name: String,
        into settings: inout TilingToggleSettings,
        except isKept: (String) -> Bool = { _ in false }
    ) {
        typealias Table = RuleReachTable<Bool>
        func own(_ key: String, in table: Table) -> Bool?? {
            guard table.touched[name]?.contains(key) == true, !isKept(key)
            else { return nil }
            return .some(table.tilingOwn(key, for: name))
        }
        if let start = own(Table.tilingStartKey, in: tilingStart) {
            settings.start = start
        }
        if let borders = own(Table.offHidesBordersKey, in: tilingOffHides) {
            settings.offHidesBorders = borders
        }
        if let bars = own(Table.offHidesBarsKey, in: tilingOffHides) {
            settings.offHidesBars = bars
        }
    }

    /// `profile` with the own values this page's draft gives it, for a
    /// copy, which writes no other file.
    func drafted(_ profile: Profile) -> Profile {
        var drafted = profile
        let name = profile.name
        writeOwnValues(
            of: name,
            touch(name, keysLeftTo: name),
            into: &drafted
        )
        return drafted
    }

    /// The toggle's half of `drafted`, over the values the page holds. A
    /// value edited for everyone stays the page's: the copy writes no
    /// shared one (#3785).
    func draftToggle(
        of name: String,
        into settings: inout TilingToggleSettings
    ) {
        let shared = tilingStart.baseTouched.union(tilingOffHides.baseTouched)
        writeTilingToggle(
            for: name,
            into: &settings,
            except: shared.contains
        )
    }
}
