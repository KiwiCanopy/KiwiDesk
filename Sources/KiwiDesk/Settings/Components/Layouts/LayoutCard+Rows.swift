import KiwiDeskCore
import SwiftUI

/// Layout Defaults row builders for BSP, Stack, and Monocle settings
/// (`LayoutCard`).
extension LayoutCard {
    @ViewBuilder func layoutRow(_ key: LayoutKey) -> some View {
        switch key {
        case .bspStrategy: bspStrategyRow
        case .bspSplitRatioH: bspRatioHRow
        case .bspSplitRatioV: bspRatioVRow
        case .stackMasterCount: masterCountRow
        case .stackMasterRatio: masterRatioRow
        case .stackFillWhenAlone: stackFillWhenAloneRow
        case .stackMasterOrientation: masterOrientationRow
        case .stackStackPosition: stackPositionRow
        case .scrollingOrientation: scrollOrientationRow
        case .scrollingAnchor: scrollAnchorRow
        case .scrollingSlotSizeUnit: slotSizeUnitRow
        case .scrollingSlotSizeValue: slotSizeValueRow
        case .scrollingFillWhenAlone: scrollFillWhenAloneRow
        case .scrollingSharedTracks: scrollSharedTracksRow
        case .scrollingNewWindow: scrollNewWindowRow
        case .gridType: gridTypeRow
        case .gridSplitDirection: gridArrangeRow
        case .gridFillEmptyCells: gridFillEmptyRow
        case .gridAutoSize: gridDimensionsGroup
        case .monocleOrientation: monocleOrientationRow
        case .monocleHideStyle: monocleHideStyleRow
        case .monocleMaximizeWindows: monocleMaximizeWindowsRow
        case .trackAxis: trackArrangeRow
        case .trackNewWindow: trackNewWindowRow
        case .trackNewWindowPosition: trackPositionRow
        case .trackAutoTracks: trackLimitGroup
        case .bspNewWindowPlacement:
            PlacementPicker(placement: bsp.newWindowPlacement)
        case .stackNewWindowPlacement:
            PlacementPicker(placement: stack.newWindowPlacement)
        case .scrollingNewWindowPlacement:
            scrollPositionRow
        case .gridNewWindowPlacement:
            PlacementPicker(placement: grid.newWindowPlacement)
        case .monocleNewWindowPlacement:
            PlacementPicker(
                placement: monocle.newWindowPlacement
            )
        case .gridColumns, .gridRows, .trackLimit:
            // Drawn by their Auto toggles' `AutoGatedGroup` above.
            EmptyView()
        case .scrollingSlotSizeCount:
            // Drawn beneath the Percent slider by `SlotSizeRows`
            // (#1382) — the slot's own control, on Percent only.
            EmptyView()
        case .bspOverrideStrategy, .bspOverrideSplitRatioH,
            .bspOverrideSplitRatioV, .stackOverrideMasterCount,
            .stackOverrideMasterRatio,
            .stackOverrideMasterOrientation,
            .stackOverrideStackPosition,
            .scrollingOverrideOrientation,
            .scrollingOverrideAnchor, .scrollingOverrideSlotSize,
            .scrollingOverrideSharedTracks,
            .scrollingOverrideNewWindow,
            .gridOverrideType, .gridOverrideSplitDirection,
            .gridOverrideFillEmptyCells, .gridOverrideColumns,
            .gridOverrideRows, .gridOverrideAutoSize,
            .gridOverrideColumnWeights, .gridOverrideRowWeights,
            .gridColumnWeights, .gridRowWeights,
            .monocleOverrideOrientation, .trackOverrideAxis,
            .trackOverrideLimit, .trackOverrideAutoTracks:
            let _ = assertionFailure(
                "unrendered Layout Defaults row: \(key.rawValue)"
            )
            EmptyView()
        }
    }

    var bsp: Binding<BspParams> { $model.config.settings.bsp }
    var stack: Binding<StackParams> {
        $model.config.settings.stack
    }
    var scrolling: Binding<ScrollingParams> {
        $model.config.settings.scrolling
    }
    var grid: Binding<GridParams> { $model.config.settings.grid }
    var monocle: Binding<MonocleParams> {
        $model.config.settings.monocle
    }
    var track: Binding<TrackParams> {
        $model.config.settings.track
    }

    var bspStrategyRow: ChoiceStripRow<BspParams.Strategy> {
        ChoiceStripRow(
            label: L("layout_params.split_strategy", "Split strategy"),
            selection: bsp.strategy,
            options: [
                (
                    L(
                        "layout_params.longest_side",
                        "Longest side"
                    ),
                    BspParams.Strategy.longestSide
                ),
                (
                    L("layout_params.alternating", "Alternating"),
                    .alternating
                ),
            ],
            help: LayoutHelp.splitStrategy,
            stacks: true
        )
    }

    var bspRatioHRow: some View {
        RatioRow(
            label: L(
                "layout_params.split_ratio_h",
                "Width split ratio"
            ),
            value: bsp.splitRatioH,
            help: LayoutHelp.splitRatioH
        )
    }

    var bspRatioVRow: some View {
        RatioRow(
            label: L(
                "layout_params.split_ratio_v",
                "Height split ratio"
            ),
            value: bsp.splitRatioV,
            help: LayoutHelp.splitRatioV
        )
    }

    // MARK: - Stack

    var masterCountRow: some View {
        StepperRow(
            label: L("layout_params.master_count", "Master count"),
            value: stack.masterCount,
            in: 1...10
        )
    }

    var masterRatioRow: some View {
        RatioRow(
            label: L("layout_params.master_ratio", "Master ratio"),
            value: stack.masterRatio
        )
    }

    /// The lone-window fill toggle (#1389); the scrolling twin is
    /// `scrollFillWhenAloneRow`.
    var stackFillWhenAloneRow: some View {
        ToggleRow(
            label: LayoutHelp.fillWhenAloneLabel,
            isOn: stack.fillWhenAlone,
            help: LayoutHelp.fillWhenAlone
        )
    }

    var masterOrientationRow: ChoiceStripRow<StackParams.Orientation> {
        ChoiceStripRow(
            label: L(
                "layout_params.master_orientation",
                "Master orientation"
            ),
            selection: stack.masterOrientation,
            options: [
                (
                    L(
                        "layout_params.orientation.vertical",
                        "Vertical"
                    ), .vertical
                ),
                (
                    L(
                        "layout_params.orientation.horizontal",
                        "Horizontal"
                    ), .horizontal
                ),
            ],
            help: LayoutHelp.masterOrientation,
            stacks: true
        )
    }

    var stackPositionRow: ChoiceStripRow<StackParams.StackPosition> {
        ChoiceStripRow(
            label: L("layout_params.stack_position", "Stack position"),
            selection: stack.stackPosition,
            options: StackPositionOptions.all.map { ($0.1, $0.0) },
            help: LayoutHelp.stackPosition
        )
    }

    var monocleOrientationRow: ChoiceStripRow<MonocleParams.Orientation> {
        ChoiceStripRow(
            label: L("monocle.focus_orientation", "Focus orientation"),
            selection: monocle.orientation,
            options: [
                (
                    L("scroll_grid.horizontal", "Horizontal"),
                    MonocleParams.Orientation.horizontal
                ),
                (L("scroll_grid.vertical", "Vertical"), .vertical),
            ],
            stacks: true
        )
    }

    var monocleHideStyleRow: ChoiceStripRow<MonocleParams.HideStyle> {
        ChoiceStripRow(
            label: L("monocle.hide_style", "Hidden windows"),
            selection: monocle.hideStyle,
            options: [
                (
                    L("monocle.hide_style.stack", "Stack behind"),
                    MonocleParams.HideStyle.stack
                ),
                (
                    L(
                        "monocle.hide_style.park",
                        "Park in corner"
                    ),
                    .park
                ),
            ],
            help: LayoutHelp.monocleHideStyle,
            stacks: true
        )
    }

    /// Monocle's "Maximize windows" (#2976), and the line naming
    /// the Maximize card's row its bars read (#3346).
    var monocleMaximizeWindowsRow: some View {
        VStack(alignment: .leading, spacing: 4) {
            ToggleRow(
                label: LayoutHelp.monocleMaximizeWindowsLabel,
                isOn: monocle.maximizeWindows,
                help: LayoutHelp.monocleMaximizeWindows
            )
            CrossReferenceRow(
                prose: LayoutHelp.monocleMaximizeBarsProse,
                linkTitle: L(
                    "monocle.maximize_windows.bars_link_title",
                    "%1$@ ▸ %2$@",
                    SettingsCatalog.layoutDefaults.maximizeCard.text,
                    SettingsCatalog.layoutDefaults.maximizeShowBars.text
                ),
                destination: .layoutDefaults,
                row: SettingsCatalog.layoutDefaults.maximizeShowBars
            )
            .font(.caption)
            .padding(.leading, ToggleRow.captionIndent)
        }
    }
}
