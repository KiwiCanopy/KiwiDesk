import KiwiDeskCore
import SwiftUI

/// The page's live one-line summary under its title (#4152 ▸
/// Ruling 4) — Home's card answer, moved — and the Shortcuts
/// conflict shout, glyph and text, never hue alone.
struct PageSummaryLine: View {
    @ObservedObject var model: SettingsModel
    let destination: SettingsDestination

    /// The shout sits beside a one-line summary, and under it
    /// where the two do not fit on one line (#4152 ▸ 2b).
    var body: some View {
        if let shout {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    line(limit: 1).fixedSize()
                    Label(text: shout)
                }
                VStack(alignment: .leading, spacing: 4) {
                    line(limit: 2)
                    Label(text: shout)
                }
            }
        } else {
            line(limit: 2)
        }
    }

    /// Two lines at most: a locale needs them.
    private func line(limit: Int) -> some View {
        Text(summary)
            .font(.callout)
            .foregroundStyle(SettingsTheme.ink2)
            .lineLimit(limit)
            .truncationMode(.tail)
            .fixedSize(horizontal: false, vertical: true)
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
