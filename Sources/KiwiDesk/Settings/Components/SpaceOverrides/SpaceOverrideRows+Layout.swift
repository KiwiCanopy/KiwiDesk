import KiwiDeskCore
import SwiftUI

/// The rows of the Space's current layout, under its name, and the
/// reset that clears them alone.
extension SpaceOverrideRows {
    @ViewBuilder
    var layoutGroup: some View {
        layoutHeading
        modeRows
        // Floating has no field a reset could ever clear.
        if mode.overrideFieldCapacity > 0 { resetActiveButton }
    }

    /// The layout's name, spoken with the Space's for the headings
    /// rotor, and how many of its settings are set. Above the layout
    /// rows alone: the count leaves the rows before them out.
    private var layoutHeading: some View {
        let capacity = mode.overrideFieldCapacity
        let set = g.overrideFieldCount(mode, for: space)
        return HStack(alignment: .firstTextBaseline, spacing: 10) {
            SettingsGroupHeading(title: mode.displayName)
                .accessibilityLabel(
                    L(
                        "space_override.title",
                        "%1$@ — %2$@ overrides",
                        space.raw,
                        mode.displayName
                    )
                )
            Spacer(minLength: 0)
            if capacity > 0 {
                Text(
                    L(
                        "space_override.fraction",
                        "%1$d of %2$d set",
                        set,
                        capacity
                    )
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, SettingsMetrics.overrideRowInset)
    }

    private var resetActiveButton: some View {
        let reason = gates.inertReason(
            for: .spaces(.spaceOverrideResetActive)
        )
        return Button(
            L(
                "space_override.reset_active",
                "Reset %1$@ Overrides",
                mode.displayName
            ),
            role: .destructive
        ) {
            model.config.settings.resetOverride(mode, for: space)
        }
        .settingsActionButton()
        .disabled(reason != nil)
        .help(reason.map(SpacesGateHelp.sentence) ?? "")
        .padding(.horizontal, SettingsMetrics.overrideRowInset)
    }
}
