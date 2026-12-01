import KiwiDeskCore
import SwiftUI

/// A whole screen card's header: its number pull-down, on the main
/// screen the Main chip, and its name (#3647, #3644). Draft-free, so the
/// Screens page and the New Screen Setup window draw one header
/// (#3648 ▸ owner, 2026-11-30). The name takes no press, the chip
/// only its help; both are read from the card's own label
/// (`spokenName`), which every host's element takes, since the chip
/// itself is hidden; the badge is its own element.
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
            // Beside the number, so a truncated name never hides it
            // and "main" is never read as Screen 1 (#3644 ▸ previews
            // item 2).
            if isMain {
                BadgeChip(label: L("monitor_card.main_badge", "main"))
                    .font(.caption)
                    .bold()
                    .padding(.trailing, 4)
                    .layoutPriority(2)
                    .help(Self.mainHelp)
                    .accessibilityHidden(true)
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
            Spacer(minLength: 0)
        }
        .font(.caption)
        .bold()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The main chip's help: macOS's main display, where Spaces
    /// following the main screen land, whatever its number.
    static var mainHelp: String {
        L(
            "monitor_card.main_badge.help",
            "The main screen in %1$@, the one with the menu bar. "
                + "Spaces that follow the main screen show here, "
                + "whatever its number.",
            ScreenShiftText.displaysPath
        )
    }

    /// A card's VoiceOver name: the screen's, and on the main screen
    /// "…, main screen", since the chip itself is hidden.
    static func spokenName(_ name: String, isMain: Bool) -> String {
        isMain
            ? L("monitor_card.main.ax", "%1$@, main screen", name)
            : name
    }
}
