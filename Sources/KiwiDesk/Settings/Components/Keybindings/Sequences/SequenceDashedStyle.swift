import SwiftUI

/// The dashed container of a gesture's Lua action (#3162 ▸ Ruling),
/// beside the plain pop-up trigger and at its room and font.
struct SequenceDashedStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        DashedFace(pressed: configuration.isPressed) { configuration.label }
    }

    private struct DashedFace<Label: View>: View {
        let pressed: Bool
        @ViewBuilder let label: Label
        @State private var hovered = false
        @Environment(\.controlSize) private var controlSize

        var body: some View {
            let metrics = ButtonChipStyle.metrics(for: controlSize)
            label
                .font(.system(size: metrics.font))
                .lineLimit(1)
                .foregroundStyle(SettingsTheme.ink)
                .padding(.horizontal, metrics.horizontal)
                .padding(.vertical, metrics.vertical)
                .background {
                    Capsule().fill(fill).overlay {
                        Capsule().strokeBorder(
                            SettingsTheme.ink3,
                            style: StrokeStyle(lineWidth: 1, dash: [3, 2])
                        )
                    }
                }
                .contentShape(Capsule())
                .onHover { hovered = $0 }
        }

        private var fill: AnyShapeStyle {
            guard hovered || pressed else { return AnyShapeStyle(.clear) }
            return AnyShapeStyle(
                ButtonChipStyle.fill(pressed: pressed, hovered: hovered)
            )
        }
    }
}
