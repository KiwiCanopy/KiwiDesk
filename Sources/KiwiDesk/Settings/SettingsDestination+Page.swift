import KiwiDeskCore

/// Destination ↔ `open_settings` page (#4365): Core spells the
/// pages, the GUI owns the destinations. `SettingsPageParityTests`
/// holds the map one to one.
extension SettingsDestination {
    var page: SettingsPage {
        switch self {
        case .spaces: return .spaces
        case .layoutDefaults: return .layoutDefaults
        case .screens: return .screens
        case .looks: return .looks
        case .gapsAndBorders: return .gapsAndBorders
        case .bars: return .bars
        case .profiles: return .profiles
        case .shortcuts: return .shortcuts
        case .mouseTrackpad: return .mouseAndTrackpad
        case .kiwiHub: return .kiwiHub
        case .appRules: return .appRules
        case .kiwiVision: return .kiwiVision
        case .ai: return .ai
        case .general: return .general
        case .macChecklist: return .macChecklist
        }
    }

    init(page: SettingsPage) {
        switch page {
        case .spaces: self = .spaces
        case .layoutDefaults: self = .layoutDefaults
        case .screens: self = .screens
        case .looks: self = .looks
        case .gapsAndBorders: self = .gapsAndBorders
        case .bars: self = .bars
        case .profiles: self = .profiles
        case .shortcuts: self = .shortcuts
        case .mouseAndTrackpad: self = .mouseTrackpad
        case .kiwiHub: self = .kiwiHub
        case .appRules: self = .appRules
        case .kiwiVision: self = .kiwiVision
        case .ai: self = .ai
        case .general: self = .general
        case .macChecklist: self = .macChecklist
        }
    }
}

extension SettingsWindowController {
    /// `open_settings [page]` (#4365): false, showing nothing, for a
    /// page the open window hides while it edits a stored profile. A
    /// closed window opens on the live one, which hides none.
    func show(page: SettingsPage?) -> Bool {
        guard let page else {
            show()
            return true
        }
        let destination = SettingsDestination(page: page)
        guard
            Self.opens(
                destination,
                shown: isShown,
                editingStored: model.editingStoredProfile
            )
        else { return false }
        show(navigatingTo: destination)
        return true
    }

    /// Whether `open_settings` may show `page` as the window stands.
    static func opens(
        _ page: SettingsDestination,
        shown: Bool,
        editingStored: Bool
    ) -> Bool {
        page.isReachable(editingStoredProfile: shown && editingStored)
    }
}
