import KiwiDeskCore
import SwiftUI

/// "Actions: 4 ›" on a key sequence's row (#4152 ▸ lane 5c): its keys,
/// branches included, since opening the next level is an action too,
/// and the door to them.
struct SequenceActionsToggle: View {
    let count: Int
    /// Whether the word is drawn; the number alone in a narrow card.
    let wide: Bool
    let isOpen: Bool
    /// The sequence's name for VoiceOver.
    let name: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(
                    wide
                        ? L(
                            "shortcuts.sequence.actions_count",
                            "Actions: %1$d",
                            count
                        )
                        : String(count)
                )
                .font(.system(size: 11, weight: .medium))
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
            .lineLimit(1)
            .fixedSize()
            .padding(4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .iconHoverChip(resting: true, padding: 0)
        .help(label)
        .accessibilityLabel(label)
        .accessibilityValue(
            "\(count), \(SettingsDisclosureState.spoken(isOpen))"
        )
    }

    private var label: String {
        L("shortcuts.sequence.actions_ax", "Actions for %1$@", name)
    }
}
