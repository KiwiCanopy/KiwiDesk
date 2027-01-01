/// The Space overview card's rows on the KiwiHub page (#4528):
/// app-wide, written at once and never in the draft.
enum SpaceOverviewSettingKey: String, CaseIterable, Hashable {
    case screens = "appWide.spaceOverviewScreens"
    case showNames = "appWide.spaceOverviewShowNames"
    /// Lua and the CLI alone, by the owner's word.
    case size = "appWide.spaceOverviewSize"
}

extension SpaceOverviewSettingKey {
    var placement: SettingPlacement {
        switch self {
        case .screens, .showNames:
            return .row(
                .kiwiHub,
                .spaceOverview,
                .atRest,
                gate: .runtime(.luaOwnsConfig)
            )
        case .size:
            return .luaOnly
        }
    }

    var text: SettingRowText {
        switch self {
        case .screens:
            return .text(
                "space_overview.settings.screens",
                help: "space_overview.settings.screens.help"
            )
        case .showNames:
            return .text(
                "space_overview.settings.names",
                help: "space_overview.settings.names.help"
            )
        case .size:
            return .none
        }
    }
}
