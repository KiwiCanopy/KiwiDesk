import KiwiDeskCore
import SwiftUI

/// "Keys: 4 ⌄" on a key sequence's row (#4152 ▸ lane 5c): how many
/// keys it holds, branches included, and the door to them.
struct SequenceKeysToggle: View {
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
                            "shortcuts.sequence.keys_count",
                            "Keys: %1$d",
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
        .accessibilityValue("\(count), \(Self.state(isOpen))")
    }

    private var label: String {
        L("shortcuts.sequence.keys_ax", "Keys for %1$@", name)
    }

    static func state(_ isOpen: Bool) -> String {
        isOpen
            ? L("settings.disclosure.ax_expanded", "expanded")
            : L("settings.disclosure.ax_collapsed", "collapsed")
    }
}
