import KiwiDeskCore

/// The Simple | Advanced switch's converge debt (#2737 ruling 13),
/// recorded in `settingsRoot`'s `didSet`. A page change records
/// nothing: it swaps at once.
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
        self.destination = destination
        settingsRoot = .advanced
    }

    /// Opens a page from the sidebar's arrow keys: the page shows at
    /// once and focus stays in the sidebar, as a source list keeps
    /// it (#4152 ▸ 2b, sidebar keys).
    func browse(to destination: SettingsDestination) {
        navigate(to: destination)
        nav.navigationMovesFocus = false
    }

    /// Owes Simple its sections' flight when a switch lands on it
    /// (#2777); Advanced's pages swap at once.
    func recordConverge(from old: SettingsRoot) {
        guard settingsRoot != old, settingsRoot == .simple else {
            return
        }
        nav.convergePending = true
    }
}
