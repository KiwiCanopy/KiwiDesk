import AppKit
import KiwiDeskCore

extension AppDelegate {
    /// The New Screen Setup window (#3648), shown once Core's
    /// screen-change handler has returned so the window never opens
    /// mid-change; it stands down while the tour owns the screen.
    /// Retires #3646's once-per-count record, this Mac's defaults
    /// and no config, so it owes no migration.
    func wireNewScreenSetup() {
        AppDefaults.store.removeObject(forKey: NewScreenSetupWindow.retiredKey)
        core.onNewScreenSetup = { [weak self] ask in
            Task { @MainActor [weak self] in
                guard let self else { return }
                NewScreenSetupWindow.present(
                    ask,
                    core: self.core,
                    tourShowing: self.onboardingWindow?.isVisible == true
                )
            }
        }
    }
}
