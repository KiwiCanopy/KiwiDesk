import KiwiDeskCore

/// The revert register's writers for the layouts (#792): one per
/// model-path key, written against its census id and held to it by
/// `SettingsRevertRegisterTests`.
extension SettingsRevertRegister {
    static let layout: [SettingKey: RevertWriter] = [
        .layout(.bspStrategy): .leaf(\.settings.bsp.strategy),
        .layout(.bspSplitRatioH): .leaf(\.settings.bsp.splitRatioH),
        .layout(.bspSplitRatioV): .leaf(\.settings.bsp.splitRatioV),
        .layout(.bspNewWindowPlacement):
            .leaf(\.settings.bsp.newWindowPlacement),
        .layout(.stackMasterCount): .leaf(\.settings.stack.masterCount),
        .layout(.stackMasterRatio): .leaf(\.settings.stack.masterRatio),
        .layout(.stackMasterOrientation):
            .leaf(\.settings.stack.masterOrientation),
        .layout(.stackStackPosition): .leaf(\.settings.stack.stackPosition),
        .layout(.stackNewWindowPlacement):
            .leaf(\.settings.stack.newWindowPlacement),
        .layout(.stackFillWhenAlone): .leaf(\.settings.stack.fillWhenAlone),
        .layout(.scrollingOrientation):
            .leaf(\.settings.scrolling.orientation),
        .layout(.scrollingAnchor): .leaf(\.settings.scrolling.anchor),
        .layout(.scrollingSlotSizeUnit): .leaf(\.settings.scrolling.slotSize),
        .layout(.scrollingSlotSizeValue): .leaf(\.settings.scrolling.slotSize),
        .layout(.scrollingSlotSizeCount): .leaf(\.settings.scrolling.slotSize),
        .layout(.scrollingNewWindowPlacement):
            .leaf(\.settings.scrolling.newWindowPlacement),
        .layout(.scrollingFillWhenAlone):
            .leaf(\.settings.scrolling.fillWhenAlone),
        .layout(.scrollingSharedTracks):
            .leaf(\.settings.scrolling.sharedTracks),
        .layout(.scrollingNewWindow): .leaf(\.settings.scrolling.newWindow),
        .layout(.gridType): .leaf(\.settings.grid.type),
        .layout(.gridSplitDirection): .leaf(\.settings.grid.splitDirection),
        .layout(.gridFillEmptyCells): .leaf(\.settings.grid.fillEmptyCells),
        .layout(.gridAutoSize): .leaf(\.settings.grid.autoSize),
        .layout(.gridColumnWeights):
            .leaf(\.settings.grid.columnWeights),
        .layout(.gridRowWeights): .leaf(\.settings.grid.rowWeights),
        .layout(.gridColumns): .leaf(\.settings.grid.columns),
        .layout(.gridRows): .leaf(\.settings.grid.rows),
        .layout(.gridNewWindowPlacement):
            .leaf(\.settings.grid.newWindowPlacement),
        .layout(.monocleOrientation): .leaf(\.settings.monocle.orientation),
        .layout(.monocleHideStyle): .leaf(\.settings.monocle.hideStyle),
        .layout(.monocleMaximizeWindows):
            .leaf(\.settings.monocle.maximizeWindows),
        .layout(.monocleNewWindowPlacement):
            .leaf(\.settings.monocle.newWindowPlacement),
        .layout(.trackAxis): .leaf(\.settings.track.axis),
        .layout(.trackNewWindow): .leaf(\.settings.track.newWindow),
        .layout(.trackNewWindowPosition):
            .leaf(\.settings.track.newWindowPosition),
        .layout(.trackAutoTracks): .leaf(\.settings.track.autoTracks),
        .layout(.trackLimit): .leaf(\.settings.track.limit),
        .layout(.bspOverrideStrategy):
            .entryField(
                \.settings.bsp.override,
                \.strategy,
                key: { SpaceID($0) }
            ),
        .layout(.bspOverrideSplitRatioH):
            .entryField(
                \.settings.bsp.override,
                \.splitRatioH,
                key: { SpaceID($0) }
            ),
        .layout(.bspOverrideSplitRatioV):
            .entryField(
                \.settings.bsp.override,
                \.splitRatioV,
                key: { SpaceID($0) }
            ),
        .layout(.stackOverrideMasterCount):
            .entryField(
                \.settings.stack.override,
                \.masterCount,
                key: { SpaceID($0) }
            ),
        .layout(.stackOverrideMasterRatio):
            .entryField(
                \.settings.stack.override,
                \.masterRatio,
                key: { SpaceID($0) }
            ),
        .layout(.stackOverrideStackPosition):
            .entryField(
                \.settings.stack.override,
                \.stackPosition,
                key: { SpaceID($0) }
            ),
        .layout(.stackOverrideMasterOrientation):
            .entryField(
                \.settings.stack.override,
                \.masterOrientation,
                key: { SpaceID($0) }
            ),
        .layout(.scrollingOverrideOrientation):
            .entryField(
                \.settings.scrolling.override,
                \.orientation,
                key: { SpaceID($0) }
            ),
        .layout(.scrollingOverrideAnchor):
            .entryField(
                \.settings.scrolling.override,
                \.anchor,
                key: { SpaceID($0) }
            ),
        .layout(.scrollingOverrideSharedTracks):
            .entryField(
                \.settings.scrolling.override,
                \.sharedTracks,
                key: { SpaceID($0) }
            ),
        .layout(.scrollingOverrideNewWindow):
            .entryField(
                \.settings.scrolling.override,
                \.newWindow,
                key: { SpaceID($0) }
            ),
        .layout(.scrollingOverrideSlotSize):
            .entryField(
                \.settings.scrolling.override,
                \.slotSize,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideType):
            .entryField(
                \.settings.grid.override,
                \.type,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideFillEmptyCells):
            .entryField(
                \.settings.grid.override,
                \.fillEmptyCells,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideSplitDirection):
            .entryField(
                \.settings.grid.override,
                \.splitDirection,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideColumns):
            .entryField(
                \.settings.grid.override,
                \.columns,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideRows):
            .entryField(
                \.settings.grid.override,
                \.rows,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideAutoSize):
            .entryField(
                \.settings.grid.override,
                \.autoSize,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideColumnWeights):
            .entryField(
                \.settings.grid.override,
                \.columnWeights,
                key: { SpaceID($0) }
            ),
        .layout(.gridOverrideRowWeights):
            .entryField(
                \.settings.grid.override,
                \.rowWeights,
                key: { SpaceID($0) }
            ),
        .layout(.monocleOverrideOrientation):
            .entryField(
                \.settings.monocle.override,
                \.orientation,
                key: { SpaceID($0) }
            ),
        .layout(.trackOverrideAxis):
            .entryField(
                \.settings.track.override,
                \.axis,
                key: { SpaceID($0) }
            ),
        .layout(.trackOverrideLimit):
            .entryField(
                \.settings.track.override,
                \.limit,
                key: { SpaceID($0) }
            ),
        .layout(.trackOverrideAutoTracks):
            .entryField(
                \.settings.track.override,
                \.autoTracks,
                key: { SpaceID($0) }
            ),
    ]
}
