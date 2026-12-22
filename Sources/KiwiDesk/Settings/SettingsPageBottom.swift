import SwiftUI

/// The bottom inset every section root's scroll content ends with
/// (#2688): the floating save pill's room, kept whether or not the
/// pill is up, so a Save at the page's end moves nothing under the
/// pointer.
struct SettingsPageBottom: ViewModifier {
    func body(content: Content) -> some View {
        content.padding(.bottom, SettingsMetrics.savePillClearance)
    }
}

extension View {
    /// Ends a section root's scroll content clear of the save pill.
    func settingsPageBottom() -> some View {
        modifier(SettingsPageBottom())
    }
}
