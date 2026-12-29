import SwiftUI

/// The bottom inset every section root's scroll content ends with
/// (#2688): the floating save pill's room, kept whether or not the
/// pill is up, so a Save at the page's end moves nothing under the
/// pointer, and with it what scrolls keyboard focus clear of the pill
/// (`FocusInView`).
struct SettingsPageBottom: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.bottom, SettingsMetrics.savePillClearance)
            .background { FocusInView() }
            // Tab orders controls by where they stand in the window, so
            // without a section it would enter the pill again after
            // every scroll.
            .focusSection()
    }
}

extension View {
    /// Ends a section root's scroll content clear of the save pill.
    func settingsPageBottom() -> some View {
        modifier(SettingsPageBottom())
    }
}
