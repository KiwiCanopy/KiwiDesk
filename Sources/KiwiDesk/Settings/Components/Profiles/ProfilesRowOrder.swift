/// Display order for Profiles area settings rows
/// (`ProfilesCensusRenderTests`, #678 Phase 3).
enum ProfilesRowOrder {
    /// Saved profile actions in visual order.
    static let savedProfiles: [SettingKey] = [
        .profiles(.profilesRename),
        .profiles(.isDefault),
        .profiles(.profilesAddScreenSetup),
        .profiles(.profilesLoad),
        .profiles(.profilesDelete),
    ]

    /// Desktop to profile bindings setting.
    static let profilesPerMacOSSpace: [SettingKey] = [
        .profiles(.profileBindings)
    ]

    /// The Built-in card's one Starter row (#3644).
    static let builtInProfiles: [SettingKey] = [
        .profiles(.starterLoad),
        .profiles(.starterRestore),
    ]

    /// The Known screen setups card's row, one per setup (#3324).
    static let knownScreenSetups: [SettingKey] = [
        .profiles(.profilesForgetSetup)
    ]

    /// Rows grouped by settings container.
    static let byContainer: [SettingsContainer: [SettingKey]] = [
        .savedProfiles: savedProfiles,
        .profilesPerMacOSSpace: profilesPerMacOSSpace,
        .knownScreenSetups: knownScreenSetups,
        .builtInProfiles: builtInProfiles,
    ]

    /// Containers rendered with custom bespoke views expanding dynamic
    /// instances.
    static let bespokeContainers: Set<SettingsContainer> = [
        .savedProfiles,
        .profilesPerMacOSSpace,
        .knownScreenSetups,
        .builtInProfiles,
    ]
}
