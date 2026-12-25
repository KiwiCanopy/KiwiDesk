/// KiwiHub page row order (`KiwiHubCensusRenderTests`, #4166).
enum KiwiHubRowOrder {
    static let sides: [SettingKey] = [.shortcuts(.kiwiHubSides)]

    static let byContainer: [SettingsContainer: [SettingKey]] = [
        .kiwiHubSides: sides
    ]

    /// One setting draws a row per side, so the card walks the
    /// sides and never this list.
    static let bespokeContainers: Set<SettingsContainer> = [.kiwiHubSides]
}
