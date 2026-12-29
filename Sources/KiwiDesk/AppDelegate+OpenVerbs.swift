import AppKit
import KiwiDeskCore

/// The verbs that open one of KiwiDesk's own windows, quit it, or
/// set what only the GUI applies (#4365, #4366).
extension AppDelegate {
    func wireOpenVerbs() {
        // Opens or raises Settings without toggling (#678).
        core.uiBridge.onOpenSettings = { [weak self] page in
            self?.dashboard.show(page: page) ?? true
        }
        core.uiBridge.onOpenConfigIssues = { [weak self] in
            self?.configIssues.show()
        }
        core.uiBridge.onOpenTour = { [weak self] in
            self?.replayOnboardingTour()
        }
        core.uiBridge.onReportProblem = { url in
            NSWorkspace.shared.open(url)
        }
        core.uiBridge.onQuitApp = { [weak self] in
            self?.quitAnswer() ?? .unavailable
        }
        core.uiBridge.onSetAppAppearance = { [weak self] choice in
            // An open Settings shows the pick as its own.
            if let model = self?.dashboardIfCreated?.model {
                model.setAppearance(choice)
            } else {
                AppearancePreference.write(choice)
                choice.apply()
            }
        }
        core.uiBridge.onSetInstallUpdatesAutomatically = {
            [updater] in updater.autoInstall.answer(setting: $0)
        }
    }

    /// The question a quit would ask, answered for a caller that
    /// cannot see it. The quit itself still runs AppKit's flow, so an
    /// edit made after the reply asks as ever.
    private func quitAnswer() -> QuitAnswer {
        if let dashboard = dashboardIfCreated {
            dashboard.commitFocusedField()
            guard !dashboard.quitAsksAboutDraft else {
                return .unsavedDraft
            }
        }
        return .ready { NSApp.terminate(nil) }
    }
}
