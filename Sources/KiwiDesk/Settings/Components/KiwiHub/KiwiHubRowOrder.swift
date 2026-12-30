/// KiwiHub page row order (`KiwiHubCensusRenderTests`, #4166).
enum KiwiHubRowOrder {
    static let sides: [SettingKey] = [.shortcuts(.kiwiHubSides)]

    /// The switch that is on by default leads (#4460).
    static let overview: [SettingKey] = [
        .desktopOverview(.spaceIcons),
        .desktopOverview(.layoutSymbols),
    ]

    /// What keeps items, then what gets in, then the clear.
    static let clipboard: [SettingKey] = [
        .clipboard(.removeAfter),
        .clipboard(.historyLimit),
        .clipboard(.skipLargerThan),
        .clipboard(.recordRemoteCopies),
        .clipboard(.clear),
    ]

    static let byContainer: [SettingsContainer: [SettingKey]] = [
        .kiwiHubSides: sides,
        .desktopOverview: overview,
        .clipboardHistory: clipboard,
    ]

    /// One setting draws a row per side, so the card walks the
    /// sides and never this list.
    static let bespokeContainers: Set<SettingsContainer> = [.kiwiHubSides]
}
