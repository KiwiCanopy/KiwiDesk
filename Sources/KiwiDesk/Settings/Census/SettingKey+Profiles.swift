/// Profiles: saved-profile actions, flags, desktop bindings.

enum ProfilesKey: String, CaseIterable, Hashable {
    case profileBindings = "config.profileBindings[n]"
    case profilesLoad = "(action) profiles.load"
    case profilesDelete = "(action) profiles.delete"
    case profilesRename = "(action) profiles.rename"
    case profilesAddScreenSetup = "(action) profiles.sets.move"
    case isDefault = "profile.isDefault"
    case isStarterSetup = "profile.isStarterSetup"
    case profilesForgetSetup = "(action) profiles.sets.forget"
    /// The Built-in card's Load, on the one Starter row (#3644).
    case starterLoad = "(action) profiles.starter.load"
    /// The Built-in card's restore, on the same row (#3754).
    case starterRestore = "(action) profiles.starter.restore"
}

extension ProfilesKey {
    var placement: SettingPlacement {
        switch self {
        case .profileBindings:
            // Live under every edit target — bindings are a
            // global table — and inert only where the stored
            // profile's Save has no sidecar to file one (#1392).
            return .row(
                .profiles,
                .profilesPerMacOSSpace,
                .showMore,
                gate: .runtime(.noBindingStore)
            )
        case .profilesLoad, .profilesDelete, .profilesRename, .isDefault,
            .profilesAddScreenSetup:
            return .row(.profiles, .savedProfiles, .atRest)
        case .starterLoad, .starterRestore:
            return .row(.profiles, .builtInProfiles, .atRest)
        case .profilesForgetSetup:
            // One row per stored setup, behind a drawer shut by
            // default (#3324).
            return .row(.profiles, .knownScreenSetups, .showMore)
        case .isStarterSetup:
            return .luaOnly
        }
    }
}

extension ProfilesKey {
    var text: SettingRowText {
        switch self {
        case .profileBindings:
            return .dynamic
        case .profilesLoad, .starterLoad:
            return .text("profiles.load")
        case .profilesDelete:
            return .text("profiles.delete.help")
        case .starterRestore:
            return .text("profiles.starter.restore.help")
        case .profilesRename:
            return .text("profiles.rename", help: "profiles.rename.help")
        case .isDefault:
            return .text("profiles.make_default.one")
        case .profilesAddScreenSetup:
            return .text("profiles.sets.move.help")
        case .profilesForgetSetup:
            return .text("profiles.known.forget")
        case .isStarterSetup:
            return .none
        }
    }
}
