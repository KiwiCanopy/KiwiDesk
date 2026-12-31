import Foundation

/// The keep document's top-level keys.
enum KeepRoot {
    static let settings = "settings"
    static let spaceModes = "space_modes"
    /// The fallback Space, lineups, pins and screen numbers (#4480).
    static let arrangement = "arrangement"
    static let appWide = "app_wide"
    static let appRules = "app_rules"
    /// The titled Space rules (#3341), one `app:title` leaf each.
    static let titledAppRules = "titled_app_rules"
    static let floatRules = "float_rules"
    static let floatAutomatically = "float_automatically"
    /// The focus-wrap setting (#2493), a rule-reach family.
    static let focusWrap = "focus_wrap"
    /// The rest of what a profile may own (#4461).
    static let tileRules = "tile_rules"
    static let modeCycle = "mode_cycle"
    static let spaceHistory = "space_history"
    static let scrollGesture = "scroll_gesture"
    static let gesture = "gesture"
    /// The shared value of each, which a profile without its own
    /// follows.
    static let shared = "shared"
}
