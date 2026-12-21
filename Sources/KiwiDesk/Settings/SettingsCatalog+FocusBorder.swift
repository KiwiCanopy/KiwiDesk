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
