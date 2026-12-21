import KiwiDeskCore

/// The revert register's writers for behaviour and Spaces (#792): one per
/// model-path key, written against its census id and held to it by
/// `SettingsRevertRegisterTests`.
extension SettingsRevertRegister {
    static let behaviour: [SettingKey: RevertWriter] = [
        .behaviour(.minWindowSize): .leaf(\.settings.minWindowSizes),
        .behaviour(.minSizeStackWidth):
            .leaf(\.settings.minWindowSizes.stack.width),
        .behaviour(.minSizeStackHeight):
            .leaf(\.settings.minWindowSizes.stack.height),
        .behaviour(.minSizeGridWidth):
            .leaf(\.settings.minWindowSizes.grid.width),
        .behaviour(.minSizeGridHeight):
            .leaf(\.settings.minWindowSizes.grid.height),
        .behaviour(.minSizeTrackWidth):
            .leaf(\.settings.minWindowSizes.track.width),
        .behaviour(.minSizeTrackHeight):
            .leaf(\.settings.minWindowSizes.track.height),
        .behaviour(.minSizeBspWidth):
            .leaf(\.settings.minWindowSizes.bsp.width),
        .behaviour(.minSizeBspHeight):
            .leaf(\.settings.minWindowSizes.bsp.height),
        .behaviour(.minSizeScrollingWidth):
            .leaf(\.settings.minWindowSizes.scrolling.width),
        .behaviour(.minSizeScrollingHeight):
            .leaf(\.settings.minWindowSizes.scrolling.height),
        .behaviour(.minSizeFloatingWidth):
            .leaf(\.settings.minWindowSizes.floating.width),
        .behaviour(.minSizeFloatingHeight):
            .leaf(\.settings.minWindowSizes.floating.height),
        .behaviour(.maximizeHeightShare):
            .leaf(\.settings.maximize.heightShare),
        .behaviour(.maximizeWidthShare):
            .leaf(\.settings.maximize.widthShare),
        .behaviour(.maximizeAnchor): .leaf(\.settings.maximize.anchor),
        .behaviour(.maximizeFollowFocus):
            .leaf(\.settings.maximize.followFocus),
        .behaviour(.resizeStep): .leaf(\.settings.resizeStep),
        .behaviour(.swapSkipsCascade): .leaf(\.settings.swapSkipsCascade),
        .behaviour(.mouseResize): .leaf(\.settings.mouseResize),
        .behaviour(.floatPlacement): .leaf(\.settings.floatPlacement),
        .behaviour(.floatSize): .leaf(\.settings.floatSize),
        .behaviour(.floatScaleOnDisplayChange):
            .leaf(\.settings.floatScaleOnDisplayChange),
        .behaviour(.minSizePerSpaceOverride):
            .entry(\.settings.minWindowSizeOverride, key: { SpaceID($0) }),
        .behaviour(.maximizeHeightSharePerSpace):
            .entryField(
                \.settings.maximize.shareOverride,
                \.height,
                key: { SpaceID($0) }
            ),
        .behaviour(.maximizeWidthSharePerSpace):
            .entryField(
                \.settings.maximize.shareOverride,
                \.width,
                key: { SpaceID($0) }
            ),
        .behaviour(.maximizeAnchorPerSpace):
            .entry(\.settings.maximize.anchorOverride, key: { SpaceID($0) }),
        .behaviour(.placementOverride):
            .entry(\.settings.placementOverride, key: { SpaceID($0) }),
        .behaviour(.tilingStartOverride):
            .entry(\.settings.tiling.startOverride, key: { SpaceID($0) }),
        .behaviour(.mouseFollowsFocus): .leaf(\.settings.mouse.followsFocus),
        .behaviour(.mouseHoverFocus): .leaf(\.settings.mouse.hoverFocus),
        .behaviour(.mouseHoverFocusDelay):
            .leaf(\.settings.mouse.hoverFocusDelayMS),
        .spaces(.spaceIcon):
            .entry(\.settings.spaceIcons, key: { SpaceID($0) }),
    ]
}
