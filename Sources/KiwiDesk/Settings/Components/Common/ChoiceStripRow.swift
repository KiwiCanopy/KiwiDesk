import KiwiDeskCore
import SwiftUI

/// A labelled row whose segments are each as wide as their own word
/// (#4152 ▸ lane 6): an equal share of a narrow column cut the
/// longest one. Three or more choices sit under the label, two stay
/// on the label column, and a two-choice strip some catalog cannot
/// fit there passes `stacks`. A row with a `status` stacks, since the
/// label column has no room for one. `ChoiceStripFitTests` holds the
/// widths.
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
    var status: FollowStatus? = nil
    @AccessibilityFocusState private var stripSpoken: Bool
    @FocusState private var stripFocused: Bool

    var body: some View {
        SettingsRowShape(alwaysStacks: isStacked) {
            labelLine
        } control: {
            strip
                .focused($stripFocused)
                .accessibilityFocused($stripSpoken)
        }
    }

    var isStacked: Bool {
        status != nil || (stacks ?? (options.count > 2))
    }

    @ViewBuilder var labelLine: some View {
        if let status {
            HStack(spacing: 8) {
                SettingsRowLabel(label: label, help: help)
                Spacer(minLength: 0)
                FollowStatusLabel(status: status) {
                    stripFocused = true
                    stripSpoken = true
                }
            }
        } else {
            SettingsRowLabel(label: label, help: help)
        }
    }

    /// The strip at its natural width.
    var strip: some View {
        SegmentedPicker(
            spokenLabel: spokenLabel ?? label,
            spokenValue: spokenChoice,
            reservesWeight: true,
            selection: selection,
            options: options
        )
        .fixedSize()
    }

    /// The choice with the status after it, or the caller's words.
    private var spokenChoice: String? {
        guard let status, !status.words.isEmpty else { return spokenValue }
        let title = options.first { $0.value == selection.wrappedValue }?
            .title
        guard let choice = spokenValue ?? title else { return status.words }
        return L(
            "settings.follow_status.value.ax",
            "%1$@, %2$@",
            choice,
            status.words
        )
    }
}
