import KiwiDeskCore

/// The words of the save pill's reach rows (#1393).
extension SettingsModel {
    /// Whether new profiles get an entry the base gained or lost,
    /// named by what the entry is (owner eyeball, 2026-10-20).
    static func newProfilesNote(_ family: RuleFamily, _ gets: Bool) -> String {
        switch (family, gets) {
        case (.space, true), (.titledSpace, true), (.float, true),
            (.tile, true):
            L(
                "app_rules.reach.diff.new_profiles_get",
                "New profiles get this rule"
            )
        case (.space, false), (.titledSpace, false), (.float, false),
            (.tile, false):
            L(
                "app_rules.reach.diff.new_profiles_lose",
                "New profiles won't get this rule"
            )
        case (.gesture, true):
            L(
                "app_rules.reach.diff.new_profiles_get.gesture",
                "New profiles get this gesture"
            )
        case (.gesture, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.gesture",
                "New profiles won't get this gesture"
            )
        case (.key, true):
            L(
                "app_rules.reach.diff.new_profiles_get.shortcut",
                "New profiles get this shortcut"
            )
        case (.key, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.shortcut",
                "New profiles won't get this shortcut"
            )
        case (.scroll, true), (.history, true), (.wrap, true),
            (.cycle, true), (.autoFloat, true), (.tilingStart, true),
            (.tilingOffHides, true):
            L(
                "app_rules.reach.diff.new_profiles_get.setting",
                "New profiles get this setting"
            )
        case (.scroll, false), (.history, false), (.wrap, false),
            (.cycle, false), (.autoFloat, false), (.tilingStart, false),
            (.tilingOffHides, false):
            L(
                "app_rules.reach.diff.new_profiles_lose.setting",
                "New profiles won't get this setting"
            )
        }
    }
}
