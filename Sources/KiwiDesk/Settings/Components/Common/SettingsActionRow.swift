import KiwiDeskCore
import SwiftUI

/// A titled action row: a title, an optional `?` and caption on
/// the left, its buttons trailing or, with `stacks`, below — the AI
/// page's cards and General ▸ Files & Reset (owner rulings
/// 2026-10-17, #2439). Each button names itself for VoiceOver (#812).
struct SettingsActionRow<Action: View>: View {
    let title: String
    let caption: String?
    /// The caption is a file path: one selectable monospaced line,
    /// cut in the middle.
    var captionIsPath = false
    var help: String? = nil
    /// What the `?` names for VoiceOver where the drawn title is
    /// shorter than the action it explains; the title otherwise.
    var helpSubject: String? = nil
    /// Puts the buttons under the text, at every width: a set too
    /// wide to leave the caption room beside it (#4152).
    var stacks = false
    @ViewBuilder let button: Action

    var body: some View {
        SettingsRowShape(controlTrails: !stacks, alwaysStacks: stacks) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    // Drawn, not spoken: the button names itself.
                    Text(title)
                        .dimsWhenDisabled()
                        .accessibilityHidden(true)
                    if let help {
                        HelpButton(
                            explanation: help,
                            subject: helpSubject ?? title
                        )
                    }
                }
                if let caption, captionIsPath {
                    Text(caption)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .dimsWhenDisabled()
                        .textSelection(.enabled)
                } else if let caption {
                    Text(caption)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .dimsWhenDisabled()
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        } control: {
            button
        }
    }
}
