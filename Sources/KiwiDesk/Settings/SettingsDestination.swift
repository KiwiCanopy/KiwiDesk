import KiwiDeskCore
import SwiftUI

/// Settings navigation destinations (#68, #678 turn 9).
enum SettingsDestination: String, CaseIterable, Identifiable {
    // This Profile
    case spaces
    case layoutDefaults
    case screens
    case looks
    case gapsAndBorders
    case bars
    // Whole App
    case profiles
    case shortcuts
    case mouseTrackpad
    case kiwiHub
    case appRules
    case kiwiVision
    case ai
    case general
    case macChecklist

    var id: String { rawValue }

    /// Destinations scoped to the active profile. The order is
    /// load-bearing: search groups results by destination in it,
    /// so the colour page sits AFTER the things it paints
    /// (`SettingsSearchTests`; `SettingsSidebarOrderTests` pins
    /// the shared membership).
    static let thisProfile: [SettingsDestination] = [
        .spaces, .layoutDefaults, .screens, .gapsAndBorders,
        .bars, .looks,
    ]
    /// Destinations scoped globally across the application. The
    /// checklist is LAST here so a search for "Spaces" or "Dock"
    /// lists KiwiDesk's own rows before macOS's (#1365) — the
    /// sidebar orders its rows separately (`SettingsSidebarOrder`).
    static let wholeApp: [SettingsDestination] = [
        .profiles, .shortcuts, .mouseTrackpad, .kiwiHub, .appRules,
        .kiwiVision, .ai, .general, .macChecklist,
    ]

    @MainActor var title: String {
        switch self {
        case .spaces: return L("destination.spaces", "Spaces")
        case .layoutDefaults: return L("destination.layout", "Layout Defaults")
        case .screens: return L("destination.monitors", "Screens")
        case .looks:
            return L(
                "destination.looks",
                "Looks & Animations"
            )
        case .gapsAndBorders:
            return L("destination.gaps_borders", "Gaps & Borders")
        case .bars: return L("destination.bars", "Bars & Pocket")
        case .profiles: return L("destination.profiles", "Profiles")
        case .shortcuts:
            return L("destination.shortcuts", "Shortcuts")
        case .mouseTrackpad:
            return L("destination.mouse_trackpad", "Mouse & Trackpad")
        case .kiwiHub:
            return L("destination.kiwihub", "KiwiHub")
        case .appRules:
            return L("destination.app_rules", "App Rules")
        case .kiwiVision:
            return L("destination.kiwivision", "KiwiVision")
        case .ai: return L("destination.ai", "AI")
        case .general: return L("destination.general", "General")
        case .macChecklist:
            return L("destination.mac_checklist", "Mac Checklist")
        }
    }

    /// SF Symbol icon name for navigation item (§6.1).
    var symbol: String {
        switch self {
        case .spaces: return ConceptSymbol.space
        case .layoutDefaults: return ConceptSymbol.layout
        case .screens: return ConceptSymbol.screens
        case .looks: return "paintbrush.fill"
        case .gapsAndBorders: return "square.dashed.inset.filled"
        case .bars: return "menubar.rectangle"
        case .profiles: return ProfileGlyph.symbol
        case .shortcuts: return "keyboard"
        case .mouseTrackpad: return "computermouse"
        case .kiwiHub: return "rectangle.and.text.magnifyingglass"
        case .appRules: return "app.badge.checkmark"
        case .kiwiVision: return "binoculars"
        case .ai: return "sparkles"
        case .general: return "gearshape"
        case .macChecklist: return "checklist"
        }
    }

    /// What a tile is filled with: its tint, save KiwiVision's
    /// Aurora gradient — teal into violet into pink, the haze as
    /// colour, the one gradient tile (owner, #2103).
    var tileFill: AnyShapeStyle {
        guard self == .kiwiVision else { return AnyShapeStyle(tint) }
        return AnyShapeStyle(
            LinearGradient(
                stops: [
                    .init(color: tint, location: 0),
                    .init(
                        color: Color(red: 0.49, green: 0.36, blue: 0.90),
                        location: 0.55
                    ),
                    .init(
                        color: Color(red: 0.88, green: 0.33, blue: 0.61),
                        location: 1
                    ),
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
    }

    /// Tile tint color for navigation item (§6.1, `SettingsThemeTokenTests`).
    var tint: Color {
        switch self {
        case .spaces: return .indigo
        case .layoutDefaults:
            return Color(red: 0.09, green: 0.47, blue: 0.53)
        case .screens: return .blue
        case .looks: return .purple
        case .gapsAndBorders: return .brown
        case .bars: return .pink
        case .profiles:
            // The brand green ITSELF, read from the theme — this
            // shipped as RGB floats with a "keep in sync" comment,
            // the shape that never gets kept in sync
            // (`SettingsThemeTokenTests` pins the token).
            return SettingsTheme.accent
        case .shortcuts:
            return Color(
                red: 0.35,
                green: 0.35,
                blue: 0.38
            )
        case .mouseTrackpad:
            return Color(red: 0.36, green: 0.45, blue: 0.62)
        case .kiwiHub:
            return Color(red: 0.42, green: 0.48, blue: 0.14)
        case .appRules: return .red
        case .kiwiVision:
            return Color(red: 0.19, green: 0.69, blue: 0.78)
        case .ai: return .orange
        case .general: return .gray
        case .macChecklist: return .cyan
        }
    }

    /// Whether destination is visible when editing a stored
    /// profile (#18): General, KiwiHub, the Mac Checklist and AI
    /// are global surfaces a profile edit never writes. App Rules joined
    /// when its Space facet grew a per-profile override (#109) —
    /// the Float facet stays global and renders disabled there.
    var visibleWhileEditingStoredProfile: Bool {
        !Self.profileless.contains(self)
    }

    /// Whether destination toolbar displays profile context picker.
    var showsProfileContext: Bool {
        !Self.profileless.contains(self)
    }

    /// Destinations no profile owns (#18, #1365, #1685).
    private static let profileless: Set<SettingsDestination> = [
        .kiwiHub, .kiwiVision, .ai, .general, .macChecklist,
    ]

    /// Reachability predicate for profile editing mode (#18).
    func isReachable(editingStoredProfile: Bool) -> Bool {
        !editingStoredProfile
            || visibleWhileEditingStoredProfile
    }
}
