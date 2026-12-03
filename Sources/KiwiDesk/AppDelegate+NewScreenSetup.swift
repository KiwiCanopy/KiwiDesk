import AppKit
import KiwiDeskCore

extension AppDelegate {
    /// The New Screen Setup window (#3648), shown once Core's
    /// screen-change handler has returned so the window never opens
    /// mid-change; it stands down while the tour owns the screen.
    /// Its close hands an open Settings the answer's write.
    /// Deletes #3646's retired defaults key at launch.
    func wireNewScreenSetup() {
        AppDefaults.store.removeObject(forKey: NewScreenSetupWindow.retiredKey)
        core.onNewScreenSetup = { [weak self] ask, announcing in
            Task { @MainActor [weak self] in
                guard let self else { return }
                NewScreenSetupWindow.present(
                    ask,
                    announcing: announcing,
                    core: self.core,
                    tourShowing: self.onboardingWindow?.isVisible == true,
                    closed: { [weak self] in
                        self?.dashboardIfCreated?.screensSettled()
                    }
                )
            }
        }
    }
}
