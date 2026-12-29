import SwiftUI

/// What a row says about the value it follows, at the trailing end
/// of its label line (#4152 ▸ lane 6), with a ↺ where the row holds
/// one of its own. Empty words draw nothing and keep the room.
struct FollowStatus {
    let words: String
    var reset: Reset? = nil

    struct Reset {
        /// The ↺'s tooltip.
        let help: String
        /// Its VoiceOver name, which names the row too.
        let spoken: String
        let action: () -> Void
    }
}

/// The status as drawn: its words, then the ↺'s slot, reserved
/// whether or not a ↺ stands in it so no row moves on a pick.
struct FollowStatusLabel: View {
    let status: FollowStatus
    /// Runs after the ↺, which leaves with the press.
    var onReset: () -> Void = {}

    static let slot: CGFloat = 20

    var body: some View {
        HStack(spacing: 4) {
            Text(status.words)
                .font(.caption)
                .foregroundStyle(SettingsTheme.ink2)
                .lineLimit(1)
                .fixedSize()
                .dimsWhenDisabled()
                // The strip's spoken value says it.
                .accessibilityHidden(true)
            ZStack {
                if let reset = status.reset {
                    Button {
                        reset.action()
                        onReset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(SettingsTheme.ink2)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                    .iconButtonAffordance(reset.help)
                    .accessibilityLabel(reset.spoken)
                }
            }
            .frame(width: Self.slot, height: Self.slot)
        }
    }
}
