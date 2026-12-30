/// The Desktop overview card's rows on the KiwiHub page (#4460): one
/// app-wide value, a row per part, written at once and never in the
/// draft.
enum DesktopOverviewKey: String, CaseIterable, Hashable {
    case spaceIcons = "appWide.kiwiHubSpaceParts.icon"
    case layoutSymbols = "appWide.kiwiHubSpaceParts.layout"
}

extension DesktopOverviewKey {
    var placement: SettingPlacement {
        .row(
            .kiwiHub,
            .desktopOverview,
            .atRest,
            gate: .runtimeAnyOf([.luaOwnsConfig, .desktopsSideOff])
        )
    }

    var text: SettingRowText {
        switch self {
        case .spaceIcons:
            return .text(
                "kiwihub.overview.space_icons",
                help: "kiwihub.overview.space_icons.help"
            )
        case .layoutSymbols:
            return .text(
                "kiwihub.overview.layout_symbols",
                help: "kiwihub.overview.layout_symbols.help"
            )
        }
    }
}
