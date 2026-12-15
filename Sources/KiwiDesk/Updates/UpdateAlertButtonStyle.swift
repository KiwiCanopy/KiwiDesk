import SwiftUI

/// An update alert's button (#3937): a full-width capsule with no
/// edge, ruled for the two alert-sized update windows alone — every
/// other action button keeps `ButtonChipStyle`'s bezel.
struct UpdateAlertButtonStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, prominent: prominent)
    }

    /// The fills, bottom first. The plain button lifts by a chip
    /// tier over its resting fill; the accent one does not hover,
    /// as `KiwiProminentButtonStyle` does not.
    static func fills(
        prominent: Bool,
        pressed: Bool,
        hovered: Bool
    ) -> [Color] {
        if prominent {
            return [
                pressed ? SettingsTheme.accentPressed : SettingsTheme.accent
            ]
        }
        if pressed {
            return [SettingsTheme.alertButton, SettingsTheme.chipHover]
        }
        return hovered
            ? [SettingsTheme.alertButton, SettingsTheme.chipRest]
            : [SettingsTheme.alertButton]
    }

    /// A real `View`, so the hover is state it can hold.
    private struct Face: View {
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        @State private var hovered = false

        var body: some View {
            configuration.label
                .font(
                    .system(size: 13, weight: prominent ? .semibold : .medium)
                )
                .foregroundStyle(
                    prominent ? SettingsTheme.accentInk : SettingsTheme.ink
                )
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background {
                    let fills = UpdateAlertButtonStyle.fills(
                        prominent: prominent,
                        pressed: configuration.isPressed,
                        hovered: hovered
                    )
                    ForEach(fills.indices, id: \.self) {
                        Capsule().fill(fills[$0])
                    }
                }
                .contentShape([.interaction, .focusEffect], Capsule())
                .onHover { hovered = $0 }
        }
    }
}
