import KiwiDeskCore

/// Which Settings rows read Core's setter verdict (#3066): a covered
/// row's note and a setter's change report read one
/// `TilingSettings.effect(of:)`. Every key a gate resolver answers
/// is covered or in `noSetterNote` with its reason
/// (`SettingEffectCoverageTests`).
enum SettingEffectCoverage {
    /// Each covered row and the Core leaf its note reads — the
    /// ruled first set, the Show and reveal family (#3066 ruling 3).
    static let covered: [SettingKey: EffectLeaf] = [
        .spaceBar(.spaceBarVisibility): .spaceBarVisibility,
        .layoutAppBar(.monocleAppBarVisibility):
            .appBarVisibility(.monocle),
        .layoutAppBar(.scrollingAppBarVisibility):
            .appBarVisibility(.scrolling),
        .kiwishelf(.pocketVisibility): .pocketVisibility,
        .kiwishelf(.revealStyle): .revealStyle,
    ]

    /// The verdict `key`'s row notes, nil where the value takes
    /// effect as named or the row is not covered.
    static func effect(
        of key: SettingKey,
        in settings: TilingSettings
    ) -> SettingEffect? {
        covered[key].flatMap(settings.effect(of:))
    }

    /// Why a setter carries no note for each other gated key.
    static let noSetterNote: [SettingKey: String] = Dictionary(
        uniqueKeysWithValues: notSettings.map { ($0, Self.notStored) }
            + laterSet.map { ($0, Self.later) }
    )

    static let notStored =
        "a Settings-session or Mac fact, or an action rather than a "
        + "setter (#3066 ruling 3)"
    static let later =
        "follows from the stored settings, outside the ruled first "
        + "set (#3066 ruling 3)"

    /// Gates that read who owns the config, the profile edited, the
    /// Mac or a Settings action — never a setter's stored value.
    private static let notSettings: [SettingKey] = [
        .shortcuts(.layersIcon), .shortcuts(.layersReach),
        .shortcuts(.switchToLayer), .shortcuts(.hyperKey),
        .shortcuts(.modifierSides), .shortcuts(.shortcutBase),
        .shortcuts(.kiwiHubSides),
        .desktopOverview(.spaceIcons), .desktopOverview(.layoutSymbols),
        .spaceOverview(.screens), .spaceOverview(.showNames),
        .clipboard(.removeAfter), .clipboard(.historyLimit),
        .clipboard(.skipLargerThan), .clipboard(.recordRemoteCopies),
        .clipboard(.clear),
        .shortcuts(.restoreDefaults),
        .general(.startAtLogin),
        .general(.installUpdatesAutomatically),
        .general(.refusalSound), .general(.quitGridTargetDepth),
        .appRules(.appRules), .appRules(.titledAppRules),
        .appRules(.appRulesAddTile),
        .spaces(.spaceOverrideResetActive), .spaces(.lineups),
        .screens(.placementUnavailable),
        .screens(.orphanPinClear),
        .profiles(.profileBindings),
        .kiwiVision(.dim), .kiwiVision(.blur),
        .kiwiVision(.fadeCurve), .kiwiVision(.appearance),
        .kiwiVision(.clearWallpaper), .kiwiVision(.clearApp),
        .kiwiVision(.neverDimmed), .kiwiVision(.maximize),
        .kiwiVision(.lenses), .colours(.animationSpeed),
    ]

    /// Gates a stored setting decides that no setter note covers
    /// yet; covering one is a ruling of its own.
    private static let laterSet: [SettingKey] = [
        .shortcuts(.moveWindowToTrack), .shortcuts(.swapWithTrack),
        .shortcuts(.modeCue), .shortcuts(.desktopCue),
        .shortcuts(.scrollLongSwipes), .shortcuts(.scrollStepLength),
        .behaviour(.tilingOffHidesBars),
        .behaviour(.tilingOffHidesBorders),
        .behaviour(.mouseHoverFocusDelay),
        .appRules(.tileRules),
        .layout(.stackOverrideMasterOrientation),
        .layout(.gridOverrideFillEmptyCells),
        .layout(.gridOverrideColumns), .layout(.gridOverrideRows),
        .layout(.scrollingOverrideNewWindow),
        .layout(.trackOverrideLimit), .gaps(.perSpaceOverride),
        .behaviour(.minSizePerSpaceOverride),
        .colours(.animationsOnReveal),
        .colours(.animationsMaster),
        .colours(.animationsOnWindowResize),
        .colours(.animationsOnWindowSwap),
        .colours(.animationsOnRelayout),
        .colours(.animationsOnStateChange),
        .kiwishelf(.handleThickness),
        .layout(.stackMasterOrientation),
        .layout(.gridFillEmptyCells), .layout(.gridColumns),
        .layout(.gridRows), .layout(.trackLimit),
        .layout(.scrollingNewWindow),
        .kiwishelf(.maximizedVisibility),
        .borders(.borderGlowSize), .borders(.borderGlowSizeAuto),
        .borders(.borderFitGaps),
        .borders(.borderFitGapsExtraSpacing),
    ]
}
