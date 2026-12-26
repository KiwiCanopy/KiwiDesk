import KiwiDeskCore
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

    var body: some View {
        if nested {
            rows.modifier(GreyOut(active: greyed, help: help))
        } else {
            // The plate stays outside the grey: it is what ties idle
            // rows to their parent (ui-designer, 2026-12-21).
            rows
                .modifier(GreyOut(active: greyed, help: help))
                .wellInterior()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(plate)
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

/// The inside of a sunken plate — a well's or a disclosure's: the
/// well padding, the label column narrowed by it so controls keep
/// the shared axis, and the flag that stops a nested plate.
private struct WellInterior: ViewModifier {
    @Environment(\.settingsLabelColumn) private var labelColumn

    func body(content: Content) -> some View {
        content
            .environment(
                \.settingsLabelColumn,
                DependentWell<EmptyView>.innerColumn(labelColumn)
            )
            .environment(\.isInsideDependentWell, true)
            .padding(SettingsMetrics.dependentWellInset)
    }
}

extension View {
    /// Lays this content out as a sunken plate's inside
    /// (`WellInterior`); the caller draws the plate.
    func wellInterior() -> some View {
        modifier(WellInterior())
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

/// The caption naming what an idle row waits on (#4152 ▸ Ruling 11,
/// lane 6), in tertiary ink: the second setting of a row in a well,
/// shown only while the well is live, or the one setting of a row
/// that stands in no well. It is the row's sibling and names one
/// wait at a time; nil draws nothing.
struct NeedsCaption: View {
    let text: String?

    /// The wait on a switch, by the switch's own label.
    static func on(_ label: String) -> String {
        L("needs.switch_on", "Needs %1$@", label)
    }

    /// The wait on either of two settings, by their labels.
    static func either(_ first: String, _ second: String) -> String {
        L("needs.either", "Needs %1$@ or %2$@", first, second)
    }

    var body: some View {
        if let text {
            Text(text)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}
