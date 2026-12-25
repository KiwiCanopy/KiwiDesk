import SwiftUI

/// A labelled row whose segments are each as wide as their own word
/// (#4152 ▸ lane 6): an equal share of a narrow column cut the
/// longest one. Three or more choices sit under the label, two stay
/// on the label column, and a two-choice strip some catalog cannot
/// fit there passes `stacks`. `ChoiceStripFitTests` holds the width.
struct ChoiceStripRow<Value: Hashable>: View {
    let label: String
    /// VoiceOver's name for the strip where `label` alone would not
    /// say which control it is.
    var spokenLabel: String? = nil
    var spokenValue: String? = nil
    let selection: Binding<Value>
    let options: [(title: String, value: Value)]
    var help: String? = nil
    var stacks: Bool? = nil

    var body: some View {
        SettingsRowShape(alwaysStacks: isStacked) {
            SettingsRowLabel(label: label, help: help)
        } control: {
            strip
        }
    }

    var isStacked: Bool { stacks ?? (options.count > 2) }

    /// The strip at its natural width.
    var strip: some View {
        SegmentedPicker(
            spokenLabel: spokenLabel ?? label,
            spokenValue: spokenValue,
            reservesWeight: true,
            selection: selection,
            options: options
        )
        .fixedSize()
    }
}
