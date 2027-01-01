/// Settings census (#678; contract in `SettingPlacement.swift`).
/// `id` is the machine-checked key for `settings.*`/`config.*` slices
/// (parsed by model-parity guard); other prefixes are convention-only.
enum SettingKey: Hashable, CaseIterable {
    case ai(AIKey)
    case appBar(AppBarKey)
    case appRules(AppRulesKey)
    case behaviour(BehaviourKey)
    case borders(BordersKey)
    case clipboard(ClipboardHistoryKey)
    case colours(ColoursKey)
    case desktopOverview(DesktopOverviewKey)
    case gaps(GapsKey)
    case general(GeneralKey)
    case kiwishelf(KiwiShelfKey)
    case kiwiVision(KiwiVisionKey)
    case layout(LayoutKey)
    case layoutAppBar(LayoutAppBarKey)
    case macChecklist(MacChecklistKey)
    case screens(ScreensKey)
    case profiles(ProfilesKey)
    case shortcuts(ShortcutsKey)
    case spaceBar(SpaceBarKey)
    case spaceOverview(SpaceOverviewSettingKey)
    case spaces(SpacesKey)

    static var allCases: [SettingKey] {
        AIKey.allCases.map(Self.ai)
            + AppBarKey.allCases.map(Self.appBar)
            + AppRulesKey.allCases.map(Self.appRules)
            + BehaviourKey.allCases.map(Self.behaviour)
            + BordersKey.allCases.map(Self.borders)
            + ClipboardHistoryKey.allCases.map(Self.clipboard)
            + ColoursKey.allCases.map(Self.colours)
            + DesktopOverviewKey.allCases.map(Self.desktopOverview)
            + GapsKey.allCases.map(Self.gaps)
            + GeneralKey.allCases.map(Self.general)
            + KiwiShelfKey.allCases.map(Self.kiwishelf)
            + KiwiVisionKey.allCases.map(Self.kiwiVision)
            + LayoutKey.allCases.map(Self.layout)
            + LayoutAppBarKey.allCases.map(Self.layoutAppBar)
            + MacChecklistKey.allCases.map(Self.macChecklist)
            + ScreensKey.allCases.map(Self.screens)
            + ProfilesKey.allCases.map(Self.profiles)
            + ShortcutsKey.allCases.map(Self.shortcuts)
            + SpaceBarKey.allCases.map(Self.spaceBar)
            + SpaceOverviewSettingKey.allCases.map(Self.spaceOverview)
            + SpacesKey.allCases.map(Self.spaces)
    }

    /// Verbatim census row key.
    var id: String {
        switch self {
        case .ai(let k): return k.rawValue
        case .appBar(let k): return k.rawValue
        case .appRules(let k): return k.rawValue
        case .behaviour(let k): return k.rawValue
        case .borders(let k): return k.rawValue
        case .clipboard(let k): return k.rawValue
        case .colours(let k): return k.rawValue
        case .desktopOverview(let k): return k.rawValue
        case .gaps(let k): return k.rawValue
        case .general(let k): return k.rawValue
        case .kiwishelf(let k): return k.rawValue
        case .kiwiVision(let k): return k.rawValue
        case .layout(let k): return k.rawValue
        case .layoutAppBar(let k): return k.rawValue
        case .macChecklist(let k): return k.rawValue
        case .screens(let k): return k.rawValue
        case .profiles(let k): return k.rawValue
        case .shortcuts(let k): return k.rawValue
        case .spaceBar(let k): return k.rawValue
        case .spaceOverview(let k): return k.rawValue
        case .spaces(let k): return k.rawValue
        }
    }

    var placement: SettingPlacement {
        switch self {
        case .ai(let k): return k.placement
        case .appBar(let k): return k.placement
        case .appRules(let k): return k.placement
        case .behaviour(let k): return k.placement
        case .borders(let k): return k.placement
        case .clipboard(let k): return k.placement
        case .colours(let k): return k.placement
        case .desktopOverview(let k): return k.placement
        case .gaps(let k): return k.placement
        case .general(let k): return k.placement
        case .kiwishelf(let k): return k.placement
        case .kiwiVision(let k): return k.placement
        case .layout(let k): return k.placement
        case .layoutAppBar(let k): return k.placement
        case .macChecklist(let k): return k.placement
        case .screens(let k): return k.placement
        case .profiles(let k): return k.placement
        case .shortcuts(let k): return k.placement
        case .spaceBar(let k): return k.placement
        case .spaceOverview(let k): return k.placement
        case .spaces(let k): return k.placement
        }
    }

    var text: SettingRowText {
        switch self {
        case .ai(let k): return k.text
        case .appBar(let k): return k.text
        case .appRules(let k): return k.text
        case .behaviour(let k): return k.text
        case .borders(let k): return k.text
        case .clipboard(let k): return k.text
        case .colours(let k): return k.text
        case .desktopOverview(let k): return k.text
        case .gaps(let k): return k.text
        case .general(let k): return k.text
        case .kiwishelf(let k): return k.text
        case .kiwiVision(let k): return k.text
        case .layout(let k): return k.text
        case .layoutAppBar(let k): return k.text
        case .macChecklist(let k): return k.text
        case .screens(let k): return k.text
        case .profiles(let k): return k.text
        case .shortcuts(let k): return k.text
        case .spaceBar(let k): return k.text
        case .spaceOverview(let k): return k.text
        case .spaces(let k): return k.text
        }
    }
}
