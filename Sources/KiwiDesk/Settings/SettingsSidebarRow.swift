import KiwiDeskCore
import SwiftUI

/// One page's row: a 20 pt symbol and the page's name, 28 pt tall
/// at least, a long name wrapping to a second line; the selected
/// row filled with the accent, a pale wash under ordinary ink while
/// the window is not key (#4152 ▸ Ruling 1, owner 2026-12-22). In
/// the rail the symbol alone, the name its label and tooltip.
struct SettingsSidebarRow: View {
    let destination: SettingsDestination
    let selected: Bool
    let rail: Bool
    /// The page list holds keyboard focus.
    var listFocused = false
    let open: () -> Void
    @Environment(\.controlActiveState) private var activeState

    static let height: CGFloat = 28

    var body: some View {
        Button(action: open) {
            HStack(spacing: 8) {
                Image(systemName: destination.symbol)
                    .font(.system(size: 14))
                    .frame(width: 20)
                    .accessibilityHidden(true)
                if !rail {
                    Text(destination.title)
                        .font(.system(size: 13))
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, rail ? 0 : 3)
            .frame(
                maxWidth: rail ? 44 : .infinity,
                minHeight: Self.height,
                alignment: rail ? .center : .leading
            )
            .foregroundStyle(
                solid ? SettingsTheme.accentInk : SettingsTheme.ink
            )
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(fill)
            )
            .overlay { focusRing }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // The list is the Tab stop, never a row (#4152 ▸ 2b).
        .focusable(false)
        .rowHoverHighlight(lifts: !selected, cornerRadius: 7)
        .frame(maxWidth: .infinity)
        // A long name a locale cuts reads in full on hover.
        .help(destination.title)
        .accessibilityLabel(destination.title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The selected row wears the solid accent only in the key
    /// window; elsewhere a wash its ordinary ink reads on.
    private var solid: Bool { selected && activeState == .key }

    private var fill: Color {
        guard selected else { return .clear }
        return solid
            ? SettingsTheme.accent
            : SettingsTheme.accent.opacity(SettingsTheme.inactiveSelection)
    }

    /// The platform's focus colour on the selected row while the
    /// list holds focus: a focus ring stays the platform's (#833).
    @ViewBuilder private var focusRing: some View {
        if selected, listFocused {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .strokeBorder(
                    Color(nsColor: .keyboardFocusIndicatorColor),
                    lineWidth: 2
                )
        }
    }
}
