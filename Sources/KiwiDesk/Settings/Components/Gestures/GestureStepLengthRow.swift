import KiwiDeskCore
import SwiftUI

/// Long swipes' dependent row at the Trackpad card's foot (#3505,
/// owner and ui-designer 2026-11-19): the finger travel per window,
/// a log-scaled slider between Short and Long with no readout and a
/// tick at the default. Global only, so it carries no reach column.
/// It sits in a well under the checkbox and greys with it, never
/// hiding, while Long swipes is off or greyed (#4152 ▸ Ruling 11);
/// the checkbox above is its cause, so it draws no caption of its
/// own. Only `GestureListCard` places it, under that checkbox.
struct GestureStepLengthRow: View {
    @ObservedObject var model: SettingsModel

    private var reason: ShortcutsGates.InertReason? {
        ShortcutsGates(config: model.config)
            .inertReason(for: .shortcuts(.scrollStepLength))
    }

    var body: some View {
        // The well starts under Long swipes' own start, leaving the
        // gesture columns a clean gutter (ui-designer, 2026-12-21).
        DependentWell(greyed: reason != nil, help: help) {
            control
        }
        .padding(.leading, GestureListRow.textIndent)
        .searchAnchored(
            SettingsCatalog.shortcuts.gestures.children.stepLength
        )
    }

    private var control: some View {
        HStack(spacing: GestureListRow.rowGap) {
            Text(ScrollGestureWords.stepLength)
                .accessibilityHidden(true)
            HStack(spacing: 6) {
                end(ScrollGestureWords.stepShort)
                SettingsSlider(
                    value: position,
                    range: 0...1,
                    step: 0,
                    label: ScrollGestureWords.stepLength,
                    spokenValue: ScrollGestureWords.stepSpoken(
                        model.config.scrollGesture.stepLength
                    ),
                    tick: StepLengthScale.defaultPosition,
                    keyStep: StepLengthScale.notch
                )
                end(ScrollGestureWords.stepLong)
            }
            AppRuleDeleteButton.slot
        }
    }

    /// The tooltip while greyed: Long swipes' own reason where it is
    /// greyed too; none where it is merely off, being right above.
    private var help: String {
        reason == .noPanSwipe ? GestureLongSwipesRow.caption : ""
    }

    private var position: Binding<Double> {
        Binding(
            get: {
                StepLengthScale.position(
                    of: model.config.scrollGesture.stepLength
                )
            },
            set: {
                let stored = model.config.scrollGesture.stepLength
                guard !StepLengthScale.keeps(stored, at: $0) else { return }
                model.config.scrollGesture.stepLength =
                    StepLengthScale.length(at: $0)
            }
        )
    }

    private func end(_ word: String) -> some View {
        Text(word)
            .font(.caption)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}
