import AppKit
import KiwiDeskCore

/// The verbs that open one of KiwiDesk's own windows, or quit it
/// (#4365).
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
