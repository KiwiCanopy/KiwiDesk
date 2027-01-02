/// Layout algorithm parameters (`LayoutParams`), defaults and
/// per-space overrides.

enum LayoutKey: String, CaseIterable, Hashable {
    case bspStrategy = "settings.bsp.strategy"
    case bspSplitRatioH = "settings.bsp.splitRatioH"
    case bspSplitRatioV = "settings.bsp.splitRatioV"
    case bspNewWindowPlacement = "settings.bsp.newWindowPlacement"
    case stackMasterCount = "settings.stack.masterCount"
    case stackMasterRatio = "settings.stack.masterRatio"
    case stackMasterOrientation = "settings.stack.masterOrientation"
    case stackStackPosition = "settings.stack.stackPosition"
    case stackNewWindowPlacement = "settings.stack.newWindowPlacement"
    case stackFillWhenAlone = "settings.stack.fillWhenAlone"
    case scrollingOrientation = "settings.scrolling.orientation"
    case scrollingAnchor = "settings.scrolling.anchor"
    case scrollingSlotSizeUnit = "settings.scrolling.slotSize (unit)"
    case scrollingSlotSizeValue = "settings.scrolling.slotSize (value)"
    case scrollingSlotSizeCount = "settings.scrolling.slotSize (count)"
    case scrollingNewWindowPlacement = "settings.scrolling.newWindowPlacement"
    case scrollingFillWhenAlone = "settings.scrolling.fillWhenAlone"
    case scrollingSharedTracks = "settings.scrolling.sharedTracks"
    case scrollingNewWindow = "settings.scrolling.newWindow"
    case gridType = "settings.grid.type"
    case gridSplitDirection = "settings.grid.splitDirection"
    case gridFillEmptyCells = "settings.grid.fillEmptyCells"
    case gridAutoSize = "settings.grid.autoSize"
    case gridColumns = "settings.grid.columns"
    case gridRows = "settings.grid.rows"
    case gridNewWindowPlacement = "settings.grid.newWindowPlacement"
    case gridColumnWeights = "settings.grid.columnWeights"
    case gridRowWeights = "settings.grid.rowWeights"
    case monocleOrientation = "settings.monocle.orientation"
    case monocleHideStyle = "settings.monocle.hideStyle"
    case monocleMaximizeWindows = "settings.monocle.maximizeWindows"
    case monocleNewWindowPlacement = "settings.monocle.newWindowPlacement"
    case trackAxis = "settings.track.axis"
    case trackNewWindow = "settings.track.newWindow"
    case trackNewWindowPosition = "settings.track.newWindowPosition"
    case trackAutoTracks = "settings.track.autoTracks"
    case trackLimit = "settings.track.limit"
    case bspOverrideStrategy = "settings.bsp.override[space].strategy"
    case bspOverrideSplitRatioH = "settings.bsp.override[space].splitRatioH"
    case bspOverrideSplitRatioV = "settings.bsp.override[space].splitRatioV"
    case stackOverrideMasterCount =
        "settings.stack.override[space].masterCount"
    case stackOverrideMasterRatio =
        "settings.stack.override[space].masterRatio"
    case stackOverrideStackPosition =
        "settings.stack.override[space].stackPosition"
    case stackOverrideMasterOrientation =
        "settings.stack.override[space].masterOrientation"
    case scrollingOverrideOrientation =
        "settings.scrolling.override[space].orientation"
    case scrollingOverrideAnchor = "settings.scrolling.override[space].anchor"
    case scrollingOverrideSlotSize =
        "settings.scrolling.override[space].slotSize"
    case scrollingOverrideSharedTracks =
        "settings.scrolling.override[space].sharedTracks"
    case scrollingOverrideNewWindow =
        "settings.scrolling.override[space].newWindow"
    case gridOverrideType = "settings.grid.override[space].type"
    case gridOverrideFillEmptyCells =
        "settings.grid.override[space].fillEmptyCells"
    case gridOverrideSplitDirection =
        "settings.grid.override[space].splitDirection"
    case gridOverrideColumns = "settings.grid.override[space].columns"
    case gridOverrideRows = "settings.grid.override[space].rows"
    case gridOverrideAutoSize = "settings.grid.override[space].autoSize"
    case gridOverrideColumnWeights =
        "settings.grid.override[space].columnWeights"
    case gridOverrideRowWeights =
        "settings.grid.override[space].rowWeights"
    case monocleOverrideOrientation =
        "settings.monocle.override[space].orientation"
    case trackOverrideAxis = "settings.track.override[space].axis"
    case trackOverrideLimit = "settings.track.override[space].limit"
    case trackOverrideAutoTracks = "settings.track.override[space].autoTracks"
}

extension LayoutKey {
    var placement: SettingPlacement {
        switch self {
        case .bspStrategy, .bspSplitRatioH, .bspSplitRatioV,
            .bspNewWindowPlacement:
            return .row(.layoutDefaults, .bsp, .atRest)
        case .stackMasterCount, .stackMasterRatio, .stackStackPosition,
            .stackNewWindowPlacement, .stackFillWhenAlone:
            return .row(.layoutDefaults, .stack, .atRest)
        case .stackMasterOrientation:
            // Orientation applies only with multiple masters (#406).
            return .row(
                .layoutDefaults,
                .stack,
                .atRest,
                gate: .anyOf([
                    .layout(.stackMasterCount),
                    .layout(.stackOverrideMasterCount),
                ]),
                wellParent: .layout(.stackMasterCount)
            )
        case .scrollingOrientation, .scrollingAnchor, .scrollingSlotSizeUnit,
            .scrollingSlotSizeValue, .scrollingSlotSizeCount,
            .scrollingNewWindowPlacement, .scrollingFillWhenAlone,
            .scrollingSharedTracks:
            return .row(.layoutDefaults, .scrolling, .atRest)
        case .scrollingNewWindow:
            // Live while any Space shares columns (#4619).
            return .row(
                .layoutDefaults,
                .scrolling,
                .atRest,
                gate: .anyOf([
                    .layout(.scrollingSharedTracks),
                    .layout(.scrollingOverrideSharedTracks),
                ]),
                wellParent: .layout(.scrollingSharedTracks)
            )
        case .gridType, .gridSplitDirection, .gridAutoSize,
            .gridNewWindowPlacement:
            return .row(.layoutDefaults, .grid, .atRest)
        case .gridColumnWeights, .gridRowWeights,
            .gridOverrideColumnWeights, .gridOverrideRowWeights:
            // Lua/CLI and `resize` until a Settings row is ruled
            // (#763).
            return .luaOnly
        case .gridFillEmptyCells:
            return .row(
                .layoutDefaults,
                .grid,
                .atRest,
                gate: .anyOf([
                    .layout(.gridType),
                    .layout(.gridOverrideType),
                ]),
                wellParent: .layout(.gridType)
            )
        case .gridColumns, .gridRows:
            return .row(
                .layoutDefaults,
                .grid,
                .atRest,
                gate: .setting(.layout(.gridAutoSize))
            )
        case .monocleOrientation, .monocleHideStyle,
            .monocleMaximizeWindows, .monocleNewWindowPlacement:
            return .row(.layoutDefaults, .monocle, .atRest)
        case .trackAxis, .trackNewWindow,
            .trackNewWindowPosition, .trackAutoTracks:
            return .row(.layoutDefaults, .track, .atRest)
        case .trackLimit:
            return .row(
                .layoutDefaults,
                .track,
                .atRest,
                gate: .setting(.layout(.trackAutoTracks))
            )
        case .bspOverrideStrategy, .bspOverrideSplitRatioH,
            .bspOverrideSplitRatioV, .stackOverrideMasterCount,
            .stackOverrideMasterRatio,
            .stackOverrideStackPosition, .scrollingOverrideOrientation,
            .scrollingOverrideAnchor, .scrollingOverrideSlotSize,
            .scrollingOverrideSharedTracks,
            .gridOverrideType, .gridOverrideSplitDirection,
            .monocleOverrideOrientation, .trackOverrideAxis:
            return .row(.spacesAndLayouts, .perSpaceOverrides, .atRest)
        case .stackOverrideMasterOrientation:
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .anyOf([
                    .layout(.stackMasterCount),
                    .layout(.stackOverrideMasterCount),
                ])
            )
        case .scrollingOverrideNewWindow:
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .anyOf([
                    .layout(.scrollingSharedTracks),
                    .layout(.scrollingOverrideSharedTracks),
                ])
            )
        case .gridOverrideFillEmptyCells:
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .anyOf([
                    .layout(.gridType),
                    .layout(.gridOverrideType),
                ])
            )
        case .gridOverrideColumns, .gridOverrideRows:
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .setting(.layout(.gridAutoSize))
            )
        case .trackOverrideLimit:
            return .row(
                .spacesAndLayouts,
                .perSpaceOverrides,
                .atRest,
                gate: .setting(.layout(.trackAutoTracks))
            )
        case .gridOverrideAutoSize, .trackOverrideAutoTracks:
            return .luaOnly
        }
    }
}
