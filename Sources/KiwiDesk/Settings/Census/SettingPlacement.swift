/// Placement vocabulary of the settings census (#678).

/// A Home-level area card in the Settings window.
enum SettingsArea: CaseIterable, Hashable {
    case gapsAndBorders
    case layoutDefaults
    case shortcuts
    case mouseTrackpad
    case kiwiHub
    case coloursAndMotion
    case bars
    case spacesAndLayouts
    case screens
    case profiles
    case appRules
    case kiwiVision
    case ai
    case general
    case macChecklist
}

/// How deep a setting sits within its container.
enum SettingTier: Hashable {
    /// Visible at rest in its container.
    case atRest
    /// Behind the container's "Show more" disclosure or context menu.
    case showMore
    /// Drawn on arrival once its gate holds: at rest, or in a
    /// container that opens on arrival (#2654).
    case immediate
    /// Reachable from Lua without a dedicated GUI row.
    case luaOnly
    /// App-internal storage without a settings surface.
    case internalOnly
    /// Surfaced outside Settings (e.g. onboarding wizard).
    case outsideSettings
}

/// How a row is titled: a static `L()` key or dynamic runtime text.
enum SettingLabel: Hashable {
    case key(String)
    case dynamic
}

/// Localized text for a setting row (`SettingKeyLocaleTests`).
struct SettingRowText: Hashable {
    var label: SettingLabel?
    var captionKey: String?
    var helpKey: String?

    static let none = SettingRowText(
        label: nil,
        captionKey: nil,
        helpKey: nil
    )
    static let dynamic = SettingRowText(
        label: .dynamic,
        captionKey: nil,
        helpKey: nil
    )
    static func text(
        _ labelKey: String,
        caption: String? = nil,
        help: String? = nil
    ) -> SettingRowText {
        SettingRowText(
            label: .key(labelKey),
            captionKey: caption,
            helpKey: help
        )
    }
}

/// Setting location: area card, container, tier, and optional gate.
struct SettingPlacement: Hashable {
    var area: SettingsArea?
    var container: SettingsContainer?
    var tier: SettingTier
    var gate: SettingGate?
    /// True if exempt from container-level gate.
    var exemptFromContainerGate = false
    /// The row directly above it whose well it sits in
    /// (`SettingWells`, #4152 ▸ Ruling 11).
    var wellParent: SettingKey?

    /// No individual GUI row (#754; see `SettingKey.masterWrites`).
    static let luaOnly = SettingPlacement(
        area: nil,
        container: nil,
        tier: .luaOnly,
        gate: nil
    )
    static let internalOnly = SettingPlacement(
        area: nil,
        container: nil,
        tier: .internalOnly,
        gate: nil
    )
    static let outsideSettings = SettingPlacement(
        area: nil,
        container: nil,
        tier: .outsideSettings,
        gate: nil
    )
    static func row(
        _ area: SettingsArea,
        _ container: SettingsContainer,
        _ tier: SettingTier,
        gate: SettingGate? = nil,
        exemptFromContainerGate: Bool = false,
        wellParent: SettingKey? = nil
    ) -> SettingPlacement {
        SettingPlacement(
            area: area,
            container: container,
            tier: tier,
            gate: gate,
            exemptFromContainerGate: exemptFromContainerGate,
            wellParent: wellParent
        )
    }
}
