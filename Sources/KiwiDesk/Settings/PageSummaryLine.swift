import KiwiDeskCore
import SwiftUI

/// The page's live one-line summary under its title (#4152 ▸
/// Ruling 4) — Home's card answer, moved — and the Shortcuts
/// conflict shout, glyph and text, never hue alone.
struct PageSummaryLine: View {
    @ObservedObject var model: SettingsModel
    let destination: SettingsDestination

    var body: some View {
        HStack(spacing: 8) {
            Text(summary)
                .font(.callout)
                .foregroundStyle(SettingsTheme.ink2)
                // Home's card allowed two; a locale needs them.
                .lineLimit(2)
                .truncationMode(.tail)
                .fixedSize(horizontal: false, vertical: true)
            if let shout {
                Label(text: shout)
            }
        }
    }

    private var summary: String {
        HomeCardContent.subtitle(for: destination, model: model)
    }

    private var shout: String? {
        HomeCardContent.conflictShout(for: destination, model: model)
    }

    /// The shout's badge, warning ink.
    private struct Label: View {
        let text: String

        var body: some View {
            SwiftUI.Label(
                text,
                systemImage: "exclamationmark.triangle.fill"
            )
            .font(.caption.weight(.semibold))
            .foregroundStyle(SettingsTheme.warningInk)
            .lineLimit(1)
        }
    }
}
