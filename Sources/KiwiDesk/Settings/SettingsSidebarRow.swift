import KiwiDeskCore
import SwiftUI

/// One page's row: a 20 pt symbol and the page's name, 28 pt tall,
/// the selected row filled with the accent (#4152 ▸ Ruling 1). In
/// the rail the symbol alone, the name its label and tooltip.
struct SettingsSidebarRow: View {
    let destination: SettingsDestination
    let selected: Bool
    let rail: Bool
    /// The page list holds keyboard focus.
    var listFocused = false
    let open: () -> Void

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
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, 6)
            .frame(
                maxWidth: rail ? 44 : .infinity,
                minHeight: Self.height,
                maxHeight: Self.height,
                alignment: rail ? .center : .leading
            )
            .foregroundStyle(
                selected ? SettingsTheme.accentInk : SettingsTheme.ink
            )
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(selected ? SettingsTheme.accent : .clear)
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
