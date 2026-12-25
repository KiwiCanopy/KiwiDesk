import KiwiDeskCore
import SwiftUI

/// Opens and closes a Lua well; the accent fills it while the well is
/// open. A word, since `</>` is a binding's icon while it has none of
/// its own, as in KiwiHub (#4152).
struct LuaEditButton: View {
    let isOpen: Bool
    /// The binding's name for VoiceOver.
    let name: String
    let action: () -> Void

    var body: some View {
        let help = L("shortcuts.lua.edit_ax", "Edit Lua for %1$@", name)
        Button(action: action) {
            Text(L("shortcuts.lua.edit_button", "Lua"))
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(
                    isOpen ? SettingsTheme.accentInk : SettingsTheme.ink2
                )
                .padding(4)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(isOpen ? SettingsTheme.accent : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .iconHoverChip(resting: true, padding: 0)
        .help(help)
        .accessibilityLabel(help)
        .accessibilityValue(
            isOpen
                ? L("settings.disclosure.ax_expanded", "expanded")
                : L("settings.disclosure.ax_collapsed", "collapsed")
        )
    }
}
