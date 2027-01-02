/// Display order for Spaces area settings rows
/// (`SpacesCensusRenderTests`, #678 Phase 3).
enum SpacesRowOrder {
    /// Space list item controls and fallback setting.
    static let spaceList: [SettingKey] = [
        .spaces(.spaceIcon),
        .spaces(.spaceList),
        .spaces(.spacesName),
        .spaces(.spaceModes),
        .spaces(.spacesDelete),
        .spaces(.spacesAddToProfile),
        .spaces(.fallbackSpace),
    ]

    /// The Lineups card, one row per lineup (#3821).
    static let lineups: [SettingKey] = [.spaces(.lineups)]

    /// Per-space override rows grouped by layout mode
    /// (`SpaceOverrideRows`).
    static let perSpaceOverrides: [SettingKey] = [
        .gaps(.perSpaceOverride),
        .behaviour(.minSizePerSpaceOverride),
        .behaviour(.maximizeHeightSharePerSpace),
        .behaviour(.maximizeWidthSharePerSpace),
        .behaviour(.maximizeAnchorPerSpace),
        .layout(.bspOverrideStrategy),
        .layout(.bspOverrideSplitRatioH),
        .layout(.bspOverrideSplitRatioV),
        .layout(.stackOverrideMasterCount),
        .layout(.stackOverrideMasterRatio),
        .layout(.stackOverrideStackPosition),
        .layout(.stackOverrideMasterOrientation),
        .layout(.scrollingOverrideOrientation),
        .layout(.scrollingOverrideAnchor),
        .layout(.scrollingOverrideSlotSize),
        .layout(.scrollingOverrideSharedTracks),
        .layout(.scrollingOverrideNewWindow),
        .layout(.gridOverrideType),
        .layout(.gridOverrideFillEmptyCells),
        .layout(.gridOverrideSplitDirection),
        .layout(.gridOverrideColumns),
        .layout(.gridOverrideRows),
        .layout(.monocleOverrideOrientation),
        .layout(.trackOverrideAxis),
        .layout(.trackOverrideLimit),
        .spaces(.spaceOverrideResetActive),
        .spaces(.spaceOverrideResetAll),
    ]

    /// Rows grouped by settings container.
    static let byContainer: [SettingsContainer: [SettingKey]] = [
        .spaceList: spaceList,
        .lineups: lineups,
        .perSpaceOverrides: perSpaceOverrides,
    ]

    /// Containers rendered with bespoke custom views rather than generic
    /// iteration.
    static let bespokeContainers: Set<SettingsContainer> = [
        .spaceList,
        .lineups,
        .perSpaceOverrides,
    ]
}
