import CoreGraphics

/// Shape and dimension metrics for `SettingsTheme`
/// (`SettingsThemeMetricTests`, `SettingsThemeTokenTests`,
/// `SettingsThemeWiringTests`).
extension SettingsTheme {
    /// A card's corner radius: banners and floating cards.
    static let cardRadius: CGFloat = 14

    /// The retired detail panel's width, still the keyboard board's
    /// cap until the Shortcuts lane of #4152 retires it.
    static let panelWidth: CGFloat = 392

    /// The page column's cap, centred in the room beside the sidebar
    /// (#4152 ▸ Ruling 5).
    static let contentMaxWidth: CGFloat = 720

    /// Section container corner radius.
    static let sectionRadius: CGFloat = 16

    /// A detail panel's desk plate corner radius.
    static let panelPlateRadius: CGFloat = 12

    /// Disclosure interior corner radius.
    static let disclosureRadius: CGFloat = 12

    /// Chip corner radius.
    static let chipRadius: CGFloat = 9

    /// Screens picture card stroke weights at rest and selected
    /// (`ScreensChromeWiringTests`, #758).
    static let screenCardStroke: CGFloat = 1.5
    static let screenCardStrokeSelected: CGFloat = 3

    /// Palette tile stroke weights at rest and applied
    /// (`PaletteShelfChromeTests`, #757).
    static let paletteCardStroke: CGFloat = 1
    static let paletteCardStrokeApplied: CGFloat = 2

    /// Container border weight.
    static let containerStroke: CGFloat = 1

    /// A tile or card under the pointer (#3042): its edge's weight,
    /// under every selected stroke, its rise and its shadow.
    static let hoverEdgeStroke: CGFloat = 1.5
    static let hoverRise: CGFloat = 2
    static let hoverShadowRadius: CGFloat = 8
    static let hoverShadowDrop: CGFloat = 6
    /// Below and above a clipped row of tiles, so a risen tile and its
    /// shadow show.
    static let hoverShadowRoom: CGFloat =
        hoverShadowRadius + hoverShadowDrop
    static let hoverTopRoom: CGFloat =
        hoverRise + hoverShadowRadius - hoverShadowDrop

    /// Notice strip accent fill opacity (`WhatsNewTrailBanner`).
    static let noticeFillOpacity: CGFloat = 0.12

    /// The update window's Highlights wash over `card`
    /// (`SettingsThemeContrastTests`, #1542).
    static let highlightWashOpacity: CGFloat = 0.06

    /// The sidebar's selected row while the window is not key: the
    /// accent's wash over the sidebar (#4152, owner 2026-12-22).
    static let inactiveSelection: CGFloat = 0.28

    /// Screen card stand scale and clamp metrics
    /// (`ScreensChromeWiringTests`, #758).
    static let screenStandScale: CGFloat = 0.52
    static let screenStandMin: CGFloat = 44
    static let screenStandMax: CGFloat = 320
    static let screenNeckScale: CGFloat = 0.26
    static let screenNeckMin: CGFloat = 14
    static let screenNeckMax: CGFloat = 44
}
