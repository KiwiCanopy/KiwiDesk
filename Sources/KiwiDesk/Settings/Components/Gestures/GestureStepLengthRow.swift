import KiwiDeskCore
import SwiftUI

/// Long swipes' dependent row at the Trackpad card's foot (#3505,
/// owner and ui-designer 2026-11-19): the finger travel per window,
/// a log-scaled slider between Short and Long with no readout and a
/// tick at the default. Global only, so it carries no reach column.
/// `GestureTrackpadFoot` draws it in the well under that checkbox.
struct GestureStepLengthRow: View {
    @ObservedObject var model: SettingsModel

    var body: some View {
        HStack(spacing: GestureListRow.rowGap) {
            Text(ScrollGestureWords.stepLength)
                .dimsWhenDisabled()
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
        }
        .searchAnchored(SettingsCatalog.mouseTrackpad.stepLength)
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
            .dimsWhenDisabled()
            .accessibilityHidden(true)
    }
}
