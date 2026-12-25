import KiwiDeskCore

/// KiwiHub page declarations (#4166): one card, whose title is the
/// census row's label key (#1250).
struct KiwiHubControls: Sendable {
    let sides = SettingsControl("kiwihub.sides", "Sides")
}
