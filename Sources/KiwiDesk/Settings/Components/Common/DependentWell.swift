import SwiftUI

/// The sunken well holding the rows that depend on the row directly
/// above it in the same card (#4152 ▸ Ruling 11). It greys as a whole
/// with its parent, and its rows keep their controls on the shared
/// label column. A well never sits inside another well or inside a
/// disclosure's content: there it draws no plate and only greys.
struct DependentWell<Content: View>: View {
    /// True while the parent leaves these rows idle.
    let greyed: Bool
    /// The hover reason while greyed (`GreyOut`).
    var help: String = ""
    @ViewBuilder let content: Content
    @Environment(\.isInsideDependentWell) private var nested
    @Environment(\.settingsLabelColumn) private var labelColumn

    var body: some View {
        if nested {
            rows.modifier(GreyOut(active: greyed, help: help))
        } else {
            rows
                .environment(
                    \.settingsLabelColumn,
                    Self.innerColumn(labelColumn)
                )
                .environment(\.isInsideDependentWell, true)
                .padding(SettingsMetrics.dependentWellInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(plate)
                .modifier(GreyOut(active: greyed, help: help))
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 8) { content }
    }

    private var plate: some View {
        RoundedRectangle(
            cornerRadius: SettingsMetrics.dependentWellRadius,
            style: .continuous
        )
        .fill(SettingsTheme.sunken)
    }

    /// The label column a row inside the well reads: the outer one
    /// less the well's leading padding, so the control starts where
    /// it would outside.
    static func innerColumn(_ outer: CGFloat) -> CGFloat {
        outer - SettingsMetrics.dependentWellInset
    }
}

private struct InsideDependentWellKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True inside a dependent-row well or a disclosure's content,
    /// where a further `DependentWell` draws no plate of its own.
    var isInsideDependentWell: Bool {
        get { self[InsideDependentWellKey.self] }
        set { self[InsideDependentWellKey.self] = newValue }
    }
}

/// The caption under a row in a well that waits on a second setting
/// besides the well's parent (#4152 ▸ Ruling 11): the caption face
/// in tertiary ink, outside the row's grey so it stays readable.
/// Shown only while that setting leaves the row idle.
struct NeedsCaption: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
