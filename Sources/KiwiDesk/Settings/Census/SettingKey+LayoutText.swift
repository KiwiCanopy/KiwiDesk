/// Row text for the layout-parameter census slice.

extension LayoutKey {
    var text: SettingRowText {
        switch self {
        case .bspStrategy, .bspOverrideStrategy:
            return .text(
                "layout_params.split_strategy",
                help: "layout_params.split_strategy.help"
            )
        case .bspSplitRatioH, .bspOverrideSplitRatioH:
            return .text(
                "layout_params.split_ratio_h",
                help: "layout_params.split_ratio_h.help"
            )
        case .bspSplitRatioV, .bspOverrideSplitRatioV:
            return .text(
                "layout_params.split_ratio_v",
                help: "layout_params.split_ratio_v.help"
            )
        case .bspNewWindowPlacement, .stackNewWindowPlacement,
            .gridNewWindowPlacement, .monocleNewWindowPlacement:
            return .text(
                "placement.new_window",
                help: "placement.new_window.help"
            )
        case .stackMasterCount, .stackOverrideMasterCount:
            return .text("layout_params.master_count")
        case .stackMasterRatio, .stackOverrideMasterRatio:
            return .text("layout_params.master_ratio")
        case .stackMasterOrientation, .stackOverrideMasterOrientation:
            return .text(
                "layout_params.master_orientation",
                help: "layout_params.master_orientation.help"
            )
        case .stackStackPosition, .stackOverrideStackPosition:
            return .text(
                "layout_params.stack_position",
                help: "layout_params.stack_position.help"
            )
        case .scrollingOrientation:
            return .text("scroll_grid.scroll_orientation")
        case .scrollingAnchor, .scrollingOverrideAnchor:
            return .text("scroll_grid.focus_anchor")
        case .scrollingSlotSizeUnit:
            return .text("slot_size.unit")
        case .scrollingSlotSizeValue, .scrollingOverrideSlotSize:
            return .dynamic
        // Drawn under the Percent unit only, so a hit of its own
        // would land on nothing under Points; its words ride the
        // unit row's synonyms instead (#1382).
        case .scrollingSlotSizeCount:
            return .dynamic
        case .scrollingNewWindowPlacement:
            return .text(
                "scroll_grid.position",
                help: "scroll_grid.position.help"
            )
        case .scrollingFillWhenAlone:
            return .text(
                "scroll_grid.fill_screen",
                help: "scroll_grid.fill_screen.help"
            )
        case .scrollingSharedTracks, .scrollingOverrideSharedTracks:
            return .text(
                "scroll_grid.shared_tracks",
                help: "scroll_grid.shared_tracks.help"
            )
        case .scrollingNewWindow, .scrollingOverrideNewWindow:
            return .text("scroll_grid.new_window")
        case .stackFillWhenAlone:
            return .text(
                "layout_params.fill_when_alone",
                help: "layout_params.fill_when_alone.help"
            )
        case .gridType, .gridOverrideType:
            return .text("scroll_grid.grid_type")
        case .gridSplitDirection, .trackAxis, .gridOverrideSplitDirection,
            .trackOverrideAxis:
            return .text("scroll_grid.arrange")
        case .gridFillEmptyCells, .gridOverrideFillEmptyCells:
            return .text("scroll_grid.fill_empty_cells")
        case .gridAutoSize:
            return .text("scroll_grid.auto_size")
        case .gridColumns, .gridOverrideColumns:
            return .text("scroll_grid.column_limit")
        case .gridRows, .gridOverrideRows:
            return .text("scroll_grid.row_limit")
        case .monocleOrientation:
            return .text("monocle.focus_orientation")
        case .monocleHideStyle:
            return .text(
                "monocle.hide_style",
                help: "monocle.hide_style.help"
            )
        case .monocleMaximizeWindows:
            return .text(
                "monocle.maximize_windows",
                help: "monocle.maximize_windows.help"
            )
        case .trackNewWindow:
            return .text("track.new_window")
        case .trackNewWindowPosition:
            return .text(
                "track.new_window_position",
                help: "track.new_window_position.help"
            )
        case .trackAutoTracks:
            return .text("track.auto_tracks")
        case .trackLimit, .trackOverrideLimit:
            return .text("track.limit")
        case .scrollingOverrideOrientation, .monocleOverrideOrientation:
            return .text("scroll_grid.orientation")
        case .gridOverrideAutoSize, .trackOverrideAutoTracks,
            .gridColumnWeights, .gridRowWeights,
            .gridOverrideColumnWeights, .gridOverrideRowWeights:
            return .none
        }
    }
}
