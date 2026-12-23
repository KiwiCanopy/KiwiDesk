import SwiftUI

/// Layout container switching between inline and stacked row layouts
/// (`SettingsMetrics.labelColumn`, `SettingsRowShapeTests`, #678,
/// #4152). A row stacks only by its own choice; no width stacks it.
///
/// Uses `AnyLayout` to keep view identity across the two arrangements.
struct SettingsRowShape<Label: View, Control: View>: View {
    @Environment(\.settingsLabelColumn) private var labelColumn
    /// A compact control — a menu, a stepper, an action row's
    /// buttons — trails at its natural width and the label takes
    /// the free width, instead of the shared label column (#2439).
    var controlTrails = false
    /// Stacks the control under its label: a strip too wide to
    /// share a row with the label column (#3254).
    var alwaysStacks = false
    @ViewBuilder let label: Label
    @ViewBuilder let control: Control

    var body: some View {
        let stacked = alwaysStacks
        let column = stacked || controlTrails ? nil : labelColumn
        let layout =
            stacked
            ? AnyLayout(
                VStackLayout(alignment: .leading, spacing: 4)
            )
            : AnyLayout(HStackLayout())
        layout {
            label
                // A label wraps rather than cut at a narrow column
                // (#4152 ▸ 2b, ui-designer).
                .environment(\.rowLabelWraps, true)
                // `nil` when stacked — the modifier stays in the
                // chain rather than becoming an `if`, which would
                // wrap the label in `_ConditionalContent` and give
                // away the identity `AnyLayout` is here to keep.
                .frame(width: column, alignment: .leading)
                .frame(
                    maxWidth: controlTrails ? .infinity : nil,
                    alignment: .leading
                )
            control
        }
    }
}

/// Row label container displaying text and optional help button
/// (#94). The text is drawn, not spoken: every control in this
/// shape names ITSELF, so read aloud as well the label would be
/// the same words twice (the `LayoutPreviewPanel` ruling, code
/// review 2026-08-11, applied at the seam).
struct SettingsRowLabel: View {
    let label: String
    var help: String? = nil
    @Environment(\.rowLabelWraps) private var wraps

    var body: some View {
        HStack(spacing: 4) {
            Text(label)
                .lineLimit(wraps ? 2 : 1)
                .fixedSize(horizontal: false, vertical: wraps)
                .accessibilityHidden(true)
            if let help {
                HelpButton(explanation: help, subject: label)
            }
        }
    }
}

private struct RowLabelWrapsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether a row's label may take a second line: set by
    /// `SettingsRowShape` for every row it lays out.
    var rowLabelWraps: Bool {
        get { self[RowLabelWrapsKey.self] }
        set { self[RowLabelWrapsKey.self] = newValue }
    }
}
