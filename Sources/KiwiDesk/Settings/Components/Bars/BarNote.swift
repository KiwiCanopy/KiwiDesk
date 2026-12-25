import SwiftUI

/// A caption-weight line under a Bars & Pocket row: what a choice
/// costs or how it plays, said where it is chosen (#1517).
struct BarNote: View {
    /// The room between a row and the note under it.
    static let gap: CGFloat = 4

    let text: String

    var body: some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(SettingsTheme.ink3)
            .fixedSize(horizontal: false, vertical: true)
    }
}
