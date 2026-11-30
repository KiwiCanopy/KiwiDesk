import KiwiDeskCore
import SwiftUI

/// A whole screen card's header: its number pull-down, its name and,
/// on the main screen, the Main chip (#3647). Draft-free, so the
/// Screens page and the New Screen Setup window draw one header
/// (#3648 ▸ owner, 2026-11-30). The name and chip take no press and
/// are read from the card's own label; the badge is its own element.
struct ScreenCardHeader: View {
    let number: Int?
    let count: Int
    /// The badge's VoiceOver name.
    let label: String
    let fits: (Int) -> Bool
    let pick: (Int) -> Void
    let name: String
    let isMain: Bool

    var body: some View {
        HStack(spacing: 0) {
            // Nil only for a screen outside a stale draft order.
            if let number {
                ScreenNumberMenu(
                    number: number,
                    count: count,
                    label: label,
                    fits: fits,
                    pick: pick
                )
                .font(.caption)
                .padding(.trailing, 4)
                .layoutPriority(3)
            }
            text
        }
        .frame(height: ScreenCardChips.headerHeight)
    }

    private var text: some View {
        HStack(spacing: 0) {
            Text(name)
                .lineLimit(1)
                .truncationMode(.tail)
            if isMain {
                BadgeChip(
                    label: L("monitor_card.main_badge", "main")
                )
                .padding(.leading, 4)
                .layoutPriority(2)
            }
            Spacer(minLength: 0)
        }
        .font(.caption)
        .bold()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
