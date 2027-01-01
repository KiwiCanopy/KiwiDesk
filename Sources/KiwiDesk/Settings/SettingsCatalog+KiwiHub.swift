import KiwiDeskCore

/// KiwiHub page declarations: the Sides card (#4166), whose title is
/// the census row's label key (#1250), the Spaces side's card
/// (#4460), the Space overview's (#4528) and the clipboard history's
/// (#4167), with their rows.
struct KiwiHubControls: Sendable {
    let sides = SettingsControl("kiwihub.sides", "Sides")
    let overview = SettingsControl(
        "kiwihub.overview",
        "Spaces in KiwiHub"
    )
    let spaceIcons = SettingsControl(
        "kiwihub.overview.space_icons",
        "Space icons"
    )
    let layoutSymbols = SettingsControl(
        "kiwihub.overview.layout_symbols",
        "Layout symbols"
    )
    let spaceOverview = SettingsControl(
        "space_overview.title",
        "Space overview"
    )
    let spaceOverviewScreens = SettingsControl(
        "space_overview.settings.screens",
        "Open on"
    )
    let spaceOverviewNames = SettingsControl(
        "space_overview.settings.names",
        "Space names"
    )
    let spaceOverviewPreviews = SettingsControl(
        "space_overview.settings.previews",
        "Live window previews"
    )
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
