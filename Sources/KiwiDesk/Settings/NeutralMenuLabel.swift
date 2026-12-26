import SwiftUI

extension View {
    /// Styles borderless menu and menu-style picker labels in
    /// neutral ink (`SettingsLabelNeutralityTests`, #678 turn
    /// 16b). A picker needs it since macOS 27, which draws a
    /// menu-style picker's label from the tint while the window
    /// is key (#1502).
    func neutralMenuLabel() -> some View {
        menuLabelInk(SettingsTheme.ink)
    }

    /// `neutralMenuLabel()` for a menu whose label is only an icon:
    /// the ink every icon button rests in, since a menu paints its
    /// label over any ink the label itself names.
    func neutralIconMenuLabel() -> some View {
        menuLabelInk(SettingsTheme.ink2)
    }

    private func menuLabelInk(_ ink: Color) -> some View {
        tint(ink).foregroundStyle(ink)
    }
}
