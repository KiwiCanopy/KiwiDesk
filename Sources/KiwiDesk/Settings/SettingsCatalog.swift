import KiwiDeskCore

/// Settings control catalog and search index definitions (#277).
///
/// Declarations are grouped in the `SettingsCatalog+*.swift`
/// slices — `+ThisProfile`, `+Bars`, `+WholeApp`, `+MacChecklist`,
/// `+MouseTrackpad`, `+KiwiHub`
/// — which `SourceScan+CatalogFiles.swift` names for the guards.
/// Property names are the tokens the site guards scan for
/// (`SettingsCatalogSiteTests`): unique
/// across the catalog, and distinctive enough not to collide with
/// unrelated identifiers. `Mirror` yields declaration order, so
/// keeping it matching the view's visual order is a discipline,
/// not a structural guarantee.
enum SettingsCatalog {
    static let spaces = SpacesControls()
    static let layoutDefaults = LayoutDefaultsControls()
    static let screens = ScreensControls()
    static let colors = ColorsControls()
    static let gapsAndBorders = GapsAndBordersControls()
    static let bars = BarsControls()
    static let profiles = ProfilesControls()
    static let shortcuts = ShortcutsControls()
    static let mouseTrackpad = MouseTrackpadControls()
    static let kiwiHub = KiwiHubControls()
    static let appRules = AppRulesControls()
    static let kiwiVision = KiwiVisionControls()
    static let ai = AIControls()
    static let general = GeneralControls()
    static let macChecklist = MacChecklistControls()

    /// Descriptor for a layout mode tab in settings.
    static func layoutMode(_ mode: LayoutMode) -> SettingsControl {
        .layoutMode(mode)
    }

    /// Declaration struct for a given settings destination.
    static func container(
        of destination: SettingsDestination
    ) -> Any {
        switch destination {
        case .spaces: return spaces
        case .layoutDefaults: return layoutDefaults
        case .screens: return screens
        case .looks: return colors
        case .gapsAndBorders: return gapsAndBorders
        case .bars: return bars
        case .profiles: return profiles
        case .shortcuts: return shortcuts
        case .mouseTrackpad: return mouseTrackpad
        case .kiwiHub: return kiwiHub
        case .appRules: return appRules
        case .kiwiVision: return kiwiVision
        case .ai: return ai
        case .general: return general
        case .macChecklist: return macChecklist
        }
    }

    /// Returns searchable index entries for destination
    /// (#277, `placementTabs`).
    static func entries(
        of destination: SettingsDestination
    ) -> [SettingsIndexEntry] {
        let reflected = SettingsControlIndex.entries(
            in: container(of: destination)
        )
        guard destination == .layoutDefaults else { return reflected }
        return reflected
            + LayoutMode.placementTabs.map {
                SettingsIndexEntry(
                    control: .layoutMode($0),
                    parent: nil,
                    propertyPath: []
                )
            }
    }
}
