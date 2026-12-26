import KiwiDeskCore

/// KiwiHub page declarations: the Sides card (#4166), whose title is
/// the census row's label key (#1250), and the clipboard history's
/// card with its rows (#4167).
struct KiwiHubControls: Sendable {
    let sides = SettingsControl("kiwihub.sides", "Sides")
    let clipboardHistory = SettingsControl(
        "clipboard.settings.title",
        "Clipboard history"
    )
    let removeAfter = SettingsControl(
        "clipboard.settings.remove_after",
        "Remove items after"
    )
    let historyLimit = SettingsControl(
        "clipboard.settings.history_limit",
        "History size limit"
    )
    let skipLarger = SettingsControl(
        "clipboard.settings.skip_larger",
        "Skip items larger than"
    )
    let otherDevices = SettingsControl(
        "clipboard.settings.other_devices",
        "Record copies from other devices"
    )
    let clearHistory = SettingsControl(
        "clipboard.settings.clear",
        "Clear History…"
    )
}
