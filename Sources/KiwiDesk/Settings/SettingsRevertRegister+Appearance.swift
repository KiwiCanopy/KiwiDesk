import KiwiDeskCore

/// The revert register's writers for borders, colours and gaps (#792): one per
/// model-path key, written against its census id and held to it by
/// `SettingsRevertRegisterTests`.
extension SettingsRevertRegister {
    static let appearance: [SettingKey: RevertWriter] = [
        .borders(.borderEnabled): .leaf(\.settings.borderStyle.enabled),
        .borders(.borderFocusedColor):
            .leaf(\.settings.borderStyle.focusedColor),
        .borders(.borderUnfocusedEnabled):
            .leaf(\.settings.borderStyle.unfocusedEnabled),
        .borders(.borderUnfocusedColor):
            .leaf(\.settings.borderStyle.unfocusedColor),
        .borders(.borderWidth): .leaf(\.settings.borderStyle.width),
        .borders(.borderCorner): .leaf(\.settings.borderStyle.cornerStyle),
        .borders(.borderGlow): .leaf(\.settings.borderStyle.glow),
        .borders(.borderGlowSizeAuto): .leaf(\.settings.borderStyle.glowSize),
        .borders(.borderGlowSize): .leaf(\.settings.borderStyle.glowSize),
        .borders(.borderDrawOrder): .leaf(\.settings.borderStyle.drawOrder),
        .borders(.stickyMark): .leaf(\.settings.stickyStyle.mark),
        .borders(.stickyColor): .leaf(\.settings.stickyStyle.color),
        .borders(.stickyDesktopReach):
            .leaf(\.settings.stickyStyle.desktopReach),
        .borders(.floatingMark): .leaf(\.settings.floatingStyle.mark),
        .borders(.dragGhostEnabled): .leaf(\.settings.dragGhost.enabled),
        .borders(.dragDropZoneEnabled): .leaf(\.settings.dragDropZone.enabled),
        .borders(.floatingColor): .leaf(\.settings.floatingStyle.color),
        .borders(.pocketColor): .leaf(\.settings.pocketStyle.color),
        .colours(.shortcutPanelLiquidGlass):
            .leaf(\.settings.shortcutPanelLiquidGlass),
        .colours(.dragLiquidGlass): .leaf(\.settings.dragLiquidGlass),
        .colours(.stickyLiquidGlass):
            .leaf(\.settings.stickyStyle.liquidGlass),
        .colours(.borderSheen): .leaf(\.settings.borderStyle.sheen),
        .colours(.lookOrigin): .leaf(\.settings.lookOrigin),
        .colours(.lookWallpaper): .leaf(\.settings.lookWallpaper),
        .colours(.animationsMaster): .leaf(\.settings.animations),
        .colours(.animationsOnWindowResize):
            .leaf(\.settings.animations.onWindowResize),
        .colours(.animationsOnWindowSwap):
            .leaf(\.settings.animations.onWindowSwap),
        .colours(.animationsOnStateChange):
            .leaf(\.settings.animations.onStateChange),
        .colours(.animationsOnRelayout):
            .leaf(\.settings.animations.onRelayout),
        .colours(.animationsOnScrolling):
            .leaf(\.settings.animations.onScrolling),
        .colours(.animationsOnExpand):
            .leaf(\.settings.animations.onExpand),
        .colours(.animationsOnPeek):
            .leaf(\.settings.animations.onPeek),
        .colours(.animationsOnReveal):
            .leaf(\.settings.animations.onReveal),
        .gaps(.outerTop): .leaf(\.settings.gapsGlobal.outer.top),
        .gaps(.outerBottom): .leaf(\.settings.gapsGlobal.outer.bottom),
        .gaps(.outerLeft): .leaf(\.settings.gapsGlobal.outer.left),
        .gaps(.outerRight): .leaf(\.settings.gapsGlobal.outer.right),
        .gaps(.innerHorizontal): .leaf(\.settings.gapsGlobal.inner.horizontal),
        .gaps(.innerVertical): .leaf(\.settings.gapsGlobal.inner.vertical),
        .gaps(.outer): outerGaps,
        .gaps(.outerBorder): outerGaps,
        .gaps(.inner): innerGaps,
        .gaps(.innerBorder): innerGaps,
        .gaps(.perSpaceOverride):
            .entry(\.settings.gapsOverride, key: { SpaceID($0) }),
    ]

    /// A group's numbers and its choice go back as one, since a click
    /// on the choice writes both (#4608).
    private static let outerGaps = RevertWriter.all([
        .leaf(\.settings.gapsGlobal.outer),
        .leaf(\.settings.gapsGlobal.border.outer),
    ])
    private static let innerGaps = RevertWriter.all([
        .leaf(\.settings.gapsGlobal.inner),
        .leaf(\.settings.gapsGlobal.border.inner),
    ])
}
