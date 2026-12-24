import KiwiDeskCore

/// The revert register's writers for the shelf and the bars, the
/// per-layout App Bar included (#792): one per model-path key,
/// written against its census id and held to it by
/// `SettingsRevertRegisterTests`.
extension SettingsRevertRegister {
    static let bars: [SettingKey: RevertWriter] = [
        .appBar(.appBarActiveIndicator):
            .leaf(\.settings.appBarStyle.activeIndicator),
        .appBar(.appBarTitleCap): .leaf(\.settings.appBarStyle.titleCap),
        .appBar(.appBarGroupAdjacentWindows):
            .leaf(\.settings.appBarStyle.groupAdjacentWindows),
        .appBar(.appBarReserve): .leaf(\.settings.appBarStyle.reserve),
        .kiwishelf(.thickness): .leaf(\.settings.kiwishelf.thickness),
        .kiwishelf(.alignment): .leaf(\.settings.kiwishelf.alignment),
        .kiwishelf(.order): .leaf(\.settings.kiwishelf.order),
        .kiwishelf(.minimum): .leaf(\.settings.kiwishelf.minimum),
        .kiwishelf(.background): .leaf(\.settings.kiwishelf.backgroundStyle),
        .kiwishelf(.backgroundFit): .leaf(\.settings.kiwishelf.backgroundFit),
        .kiwishelf(.cornerRoundness):
            .leaf(\.settings.kiwishelf.cornerRoundness),
        .kiwishelf(.border): .leaf(\.settings.kiwishelf.border),
        .kiwishelf(.borderWidth): .leaf(\.settings.kiwishelf.borderWidth),
        .kiwishelf(.highlightWidth):
            .leaf(\.settings.kiwishelf.highlightWidth),
        .kiwishelf(.handleThickness):
            .leaf(\.settings.kiwishelf.handleThickness),
        .kiwishelf(.itemGap): .leaf(\.settings.kiwishelf.itemGap),
        .kiwishelf(.glyphSizeAuto): .leaf(\.settings.kiwishelf.glyphSize),
        .kiwishelf(.glyphSize): .leaf(\.settings.kiwishelf.glyphSize),
        .kiwishelf(.fontSizeAuto): .leaf(\.settings.kiwishelf.fontSize),
        .kiwishelf(.fontSize): .leaf(\.settings.kiwishelf.fontSize),
        .kiwishelf(.fontFamily): .leaf(\.settings.kiwishelf.fontFamily),
        .kiwishelf(.fontWeight): .leaf(\.settings.kiwishelf.fontWeight),
        .kiwishelf(.outerMargin): .leaf(\.settings.kiwishelf.outerMargin),
        .kiwishelf(.innerMargin): .leaf(\.settings.kiwishelf.innerMargin),
        .kiwishelf(.liquidGlass): .leaf(\.settings.kiwishelf.liquidGlass),
        .kiwishelf(.iconSource): .leaf(\.settings.kiwishelf.iconSource),
        .kiwishelf(.dimFactor): .leaf(\.settings.kiwishelf.dimFactor),
        .kiwishelf(.revealTimeout):
            .leaf(\.settings.kiwishelf.revealTimeout),
        .kiwishelf(.fillFade): .leaf(\.settings.kiwishelf.fillFade),
        .kiwishelf(.readingContrast):
            .leaf(\.settings.kiwishelf.readingContrast),
        .kiwishelf(.tintHubAndPlates):
            .leaf(\.settings.kiwishelf.tintHubAndPlates),
        .kiwishelf(.pocketDragReveal):
            .leaf(\.settings.kiwishelf.pocketDragReveal),
        .kiwishelf(.revealStyle):
            .leaf(\.settings.kiwishelf.revealStyle),
        .kiwishelf(.menuBarIcon):
            .leaf(\.settings.kiwishelf.menuBarIcon),
        .kiwishelf(.maximizedVisibility):
            .leaf(\.settings.kiwishelf.maximizedVisibility),
        .kiwishelf(.fillColor): .leaf(\.settings.kiwishelf.fillColor),
        .kiwishelf(.borderColor): .leaf(\.settings.kiwishelf.borderColor),
        .kiwishelf(.itemColor): .leaf(\.settings.kiwishelf.itemColor),
        .kiwishelf(.activeItemColor):
            .leaf(\.settings.kiwishelf.activeItemColor),
        .kiwishelf(.highlightColor):
            .leaf(\.settings.kiwishelf.highlightColor),
        .kiwishelf(.hoverFillColor):
            .leaf(\.settings.kiwishelf.hoverFillColor),
        .kiwishelf(.hoverItemColor):
            .leaf(\.settings.kiwishelf.hoverItemColor),
        .kiwishelf(.groupBadgeColor):
            .leaf(\.settings.kiwishelf.groupBadgeColor),
        .kiwishelf(.groupBadgeTextColor):
            .leaf(\.settings.kiwishelf.groupBadgeTextColor),
        .kiwishelf(.handleColor):
            .leaf(\.settings.kiwishelf.handleColor),
        // A bar's own Show clears its areas' Show (#3517 ruling
        // 32), so the two go back together.
        .layoutAppBar(.monocleAppBarVisibility): .all([
            .leaf(\.settings.monocle.appBar.visibility),
            .leaf(\.settings.monocle.appBar.visibilityOverride),
        ]),
        .layoutAppBar(.monocleAppBarActiveIndicator):
            .leaf(\.settings.monocle.appBar.activeIndicator),
        .layoutAppBar(.monocleAppBarTitleCap):
            .leaf(\.settings.monocle.appBar.titleCap),
        .layoutAppBar(.monocleAppBarGroupAdjacentWindows):
            .leaf(\.settings.monocle.appBar.groupAdjacentWindows),
        .layoutAppBar(.scrollingAppBarVisibility): .all([
            .leaf(\.settings.scrolling.appBar.visibility),
            .leaf(\.settings.scrolling.appBar.visibilityOverride),
        ]),
        .layoutAppBar(.scrollingAppBarActiveIndicator):
            .leaf(\.settings.scrolling.appBar.activeIndicator),
        .layoutAppBar(.scrollingAppBarTitleCap):
            .leaf(\.settings.scrolling.appBar.titleCap),
        .layoutAppBar(.scrollingAppBarGroupAdjacentWindows):
            .leaf(\.settings.scrolling.appBar.groupAdjacentWindows),
        .spaceBar(.spaceBarReserve): .leaf(\.settings.spaceBarStyle.reserve),
        // A bar's own Show clears its areas' Show (#3517 ruling
        // 32), so the two go back together.
        .spaceBar(.spaceBarVisibility): .all([
            .leaf(\.settings.spaceBarStyle.visibility),
            .leaf(\.settings.spaceBarStyle.visibilityOverride),
        ]),
        .spaceBar(.spaceBarActiveIndicator):
            .leaf(\.settings.spaceBarStyle.activeIndicator),
        .spaceBar(.spaceBarHideEmpty):
            .leaf(\.settings.spaceBarStyle.hideEmpty),
        .spaceBar(.spaceBarGroupAdjacent):
            .leaf(\.settings.spaceBarStyle.groupAdjacentWindows),
        .spaceBar(.spaceBarShowFrontApp):
            .leaf(\.settings.spaceBarStyle.showFrontApp),
        .spaceBar(.spaceBarShowLineup):
            .leaf(\.settings.spaceBarStyle.showLineup),
        .spaceBar(.spaceBarSpringDelay):
            .leaf(\.settings.spaceBarStyle.springDelay),
        .spaceBar(.spaceBarInactiveContent):
            .leaf(\.settings.spaceBarStyle.inactiveContent),
        .spaceBar(.spaceBarItemLabel):
            .leaf(\.settings.spaceBarStyle.itemLabel),
        .spaceBar(.spaceBarGlyphSpan):
            .leaf(\.settings.spaceBarStyle.glyphSpan),
        .spaceBar(.spaceBarGlyphGap): .leaf(\.settings.spaceBarStyle.glyphGap),
        .spaceBar(.spaceBarFrontAppTitleCap):
            .leaf(\.settings.spaceBarStyle.frontAppTitleCap),
        .spaceBar(.spaceBarActiveDimFactor):
            .leaf(\.settings.spaceBarStyle.activeDimFactor),
        .spaceBar(.spaceBarStickyBadge):
            .leaf(\.settings.spaceBarStyle.stickyBadge),
        .spaceBar(.spaceBarFocusedItemColor):
            .leaf(\.settings.spaceBarStyle.focusedItemColor),
        .spaceBar(.spaceBarFocusedHighlightColor):
            .leaf(\.settings.spaceBarStyle.focusedHighlightColor),
    ]
}
