/// Destination ↔ census-area bridge (#678): the destination is
/// the navigation identity, the area the census's placement
/// vocabulary. One exhaustive map each way;
/// `DestinationAreaParityTests` pins the bijection so a new
/// case on either side reds instead of missing a card.
extension SettingsDestination {
    /// The census area this destination renders.
    var area: SettingsArea {
        switch self {
        case .spaces: return .spacesAndLayouts
        case .layoutDefaults: return .layoutDefaults
        case .screens: return .screens
        case .looks: return .coloursAndMotion
        case .gapsAndBorders: return .gapsAndBorders
        case .bars: return .bars
        case .profiles: return .profiles
        case .shortcuts: return .shortcuts
        case .mouseTrackpad: return .mouseTrackpad
        case .kiwiHub: return .kiwiHub
        case .appRules: return .appRules
        case .kiwiVision: return .kiwiVision
        case .ai: return .ai
        case .general: return .general
        case .macChecklist: return .macChecklist
        }
    }

    /// The destination that renders `area` — total because the
    /// bijection test holds every area to exactly one owner.
    init(area: SettingsArea) {
        switch area {
        case .spacesAndLayouts: self = .spaces
        case .layoutDefaults: self = .layoutDefaults
        case .screens: self = .screens
        case .coloursAndMotion: self = .looks
        case .gapsAndBorders: self = .gapsAndBorders
        case .bars: self = .bars
        case .profiles: self = .profiles
        case .shortcuts: self = .shortcuts
        case .mouseTrackpad: self = .mouseTrackpad
        case .kiwiHub: self = .kiwiHub
        case .appRules: self = .appRules
        case .kiwiVision: self = .kiwiVision
        case .ai: self = .ai
        case .general: self = .general
        case .macChecklist: self = .macChecklist
        }
    }
}
