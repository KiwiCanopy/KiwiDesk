import KiwiDeskCore

/// The doors that open a page. A page to a page swaps at once; from
/// Simple the page fades in whole (#4152 ▸ Ruling 7).
extension SettingsModel {
    /// Opens a page: the sidebar's row, a link, a landing. Every
    /// page is Advanced's (#2737), so a navigation shows it, and
    /// the root is shown, not stored. A page the edit target hides
    /// is refused (#18).
    func navigate(to destination: SettingsDestination) {
        guard
            destination.isReachable(
                editingStoredProfile: editingStoredProfile
            )
        else { return }
        if destination != self.destination { closeLuaWell() }
        self.destination = destination
        show(.advanced, arrival: .fades)
    }

    /// Opens a page from the sidebar's arrow keys: the page shows at
    /// once and focus stays in the sidebar, as a source list keeps
    /// it (#4152 ▸ 2b, sidebar keys).
    func browse(to destination: SettingsDestination) {
        navigate(to: destination)
        nav.navigationMovesFocus = false
    }
}
