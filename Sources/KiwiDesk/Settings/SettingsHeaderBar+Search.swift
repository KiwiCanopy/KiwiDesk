import KiwiDeskCore

/// Search context builder for SettingsHeaderBar (#678).
extension SettingsHeaderBar {
    /// Constructs SettingsSearchContext from state already in
    /// memory — nothing on the search path touches AX, the
    /// session or the filesystem (spec 11a, #805).
    var searchContext: SettingsSearchContext {
        SettingsSearchContext(
            reach: model.desktopCapability,
            editingStoredProfile: model.editingStoredProfile,
            spaces: model.config.spaces.map(\.raw),
            profiles: model.profiles.summaries.map(\.name),
            appRules: SpaceRuleRows.apps(model.config).sorted(),
            palettes: model.userPalettes.map(\.name)
        )
    }
}
