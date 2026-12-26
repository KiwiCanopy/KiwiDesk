import KiwiDeskCore
import SwiftUI

/// Track layout settings row builders (`LayoutCard+Rows`).
extension LayoutCard {
    /// Track arrange row (Columns / Rows, #217).
    var trackArrangeRow: ChoiceStripRow<TrackParams.Axis> {
        ChoiceStripRow(
            label: L("scroll_grid.arrange", "Arrange"),
            selection: track.axis,
            options: [
                (
                    L("scroll_grid.arrange.columns", "Columns"),
                    TrackParams.Axis.vertical
                ),
                (
                    L("scroll_grid.arrange.rows", "Rows"),
                    .horizontal
                ),
            ]
        )
    }

    var trackNewWindowRow: ChoiceStripRow<TrackParams.NewWindowTrack> {
        ChoiceStripRow(
            label: L("track.new_window", "New window"),
            selection: track.newWindow,
            options: [
                (
                    L(
                        "track.new_window.focused",
                        "Fills the focused track"
                    ),
                    TrackParams.NewWindowTrack.focusedTrack
                ),
                (
                    L("track.new_window.own", "Opens its own track"),
                    .ownTrack
                ),
            ],
            stacks: true
        )
    }

    var trackPositionRow: some View {
        PlacementPicker(
            placement: track.newWindowPosition,
            label: L("track.new_window_position", "Position"),
            help: LayoutHelp.trackPosition
        )
    }

    /// An auto limit's caption, linking to the size it fits to.
    static func minSizeReference(prose: String) -> CrossReferenceRow {
        CrossReferenceRow(
            prose: prose,
            linkTitle: SettingsCatalog.layoutDefaults.minWindowSize.text,
            destination: .layoutDefaults,
            row: SettingsCatalog.layoutDefaults.minWindowSize
        )
    }

    /// Track limit inert reason derived from layout gates.
    var trackLimitReason: LayoutDefaultsGates.InertReason? {
        gates.inertReason(for: .layout(.trackLimit))
    }

    /// Auto track limit group gating track limit stepper
    /// (`AutoGatedGroup`, #233, #406).
    var trackLimitGroup: some View {
        AutoGatedGroup(
            title: L("track.auto_tracks", "Auto track limit"),
            isOn: track.autoTracks,
            linkedCaption: Self.minSizeReference(
                prose: LayoutHelp.trackAutoLimitProse
            ),
            gatedIsInert: trackLimitReason != nil,
            gatedHelp: trackLimitReason.map(
                LayoutDefaultsGateHelp.sentence
            ) ?? ""
        ) {
            StepperRow(
                label: L("track.limit", "Track limit"),
                value: track.limit,
                in: TrackParams.minLimit...TrackParams.stepperMaxLimit
            )
        }
    }
}
