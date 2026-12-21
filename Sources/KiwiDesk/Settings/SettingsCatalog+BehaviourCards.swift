// The rows behind each behaviour card's options row (#4152 ▸
// Ruling 9), keyed on their census label keys so a search hit
// opens the drawer (#1250). A further card's children go here.

/// The rows behind the focus border card's disclosure, keyed on
/// their census label keys so a search hit opens it (#1250).
struct FocusBorderOptionControls: Sendable {
    let unfocused = SettingsControl(
        "border.unfocused_enabled",
        "Show border on unfocused windows"
    )
    let glow = SettingsControl("border.glow", "Glow effect")
    let glowSizeAuto = SettingsControl(
        "border.glow_size.auto",
        "Auto glow size"
    )
    let glowSize = SettingsControl("border.glow_size", "Glow size")
}

/// The rows behind the Automatic floating card's disclosure, keyed
/// on their census label keys so a search hit opens it (#1250).
struct TileExceptionControls: Sendable {
    let tileList = SettingsControl("app_rules.tile", "Tile instead")
    let addTile = SettingsControl("app_rules.add_tile", "Tile an app…")
}
