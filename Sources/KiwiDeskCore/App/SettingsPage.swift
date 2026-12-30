/// A page of the Settings window, as `open_settings` names it
/// (#4365). The GUI's destinations map onto it one to one.
public enum SettingsPage: String, CaseIterable, Sendable {
    case spaces
    case layoutDefaults = "layout_defaults"
    case screens
    case looks
    case gapsAndBorders = "gaps_and_borders"
    case bars
    case profiles
    case shortcuts
    case mouseAndTrackpad = "mouse_and_trackpad"
    case kiwiHub = "kiwihub"
    case appRules = "app_rules"
    case kiwiVision = "kiwivision"
    case ai
    case general
    case macChecklist = "mac_checklist"
}
