import KiwiDeskCore
import SwiftUI

/// The Trackpad card's foot (#3369 ▸ Ruling): Long swipes, and the
/// Step length in the well under it, folded from the census.
struct GestureTrackpadFoot: View {
    @ObservedObject var model: SettingsModel

    /// The card's settings under its list and footer.
    static var rows: [SettingKey] {
        MouseTrackpadRowOrder.trackpad.filter {
            $0 != .shortcuts(.scrollNaturalTrackpad)
        }
    }

    var body: some View {
        ForEach(SettingWells.groups(Self.rows), id: \.head.id) { group in
            row(group.head)
            if !group.well.isEmpty {
                let reason = reason(for: group.well)
                DependentWell(greyed: reason != nil, help: help(reason)) {
                    ForEach(group.well, id: \.id) { row($0) }
                }
                // Under Long swipes' own start, leaving the gesture
                // columns a clean gutter (ui-designer, 2026-12-21).
                .padding(.leading, GestureListRow.textIndent)
            }
        }
    }

    @ViewBuilder private func row(_ key: SettingKey) -> some View {
        switch key {
        case .shortcuts(.scrollLongSwipes):
            GestureLongSwipesRow(model: model)
        case .shortcuts(.scrollStepLength):
            GestureStepLengthRow(model: model)
        default:
            EmptyView()
        }
    }

    private func reason(
        for keys: [SettingKey]
    ) -> ShortcutsGates.InertReason? {
        let gates = ShortcutsGates(config: model.config)
        return keys.lazy.compactMap { gates.inertReason(for: $0) }.first
    }

    /// The well's hover while greyed: Long swipes' own reason where
    /// it is greyed too; none where it is merely off, being right
    /// above.
    private func help(_ reason: ShortcutsGates.InertReason?) -> String {
        reason == .noPanSwipe ? GestureLongSwipesRow.caption : ""
    }
}
