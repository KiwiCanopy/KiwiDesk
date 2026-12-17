import AppKit
import KiwiDeskCore

/// The tour's ⌘⇥ question wired to Core's one door (#3952). An open
/// Settings draft follows the moved row, or its Save would put the
/// old shortcut back.
extension AppDelegate {
    func wireOnboardingSwitcher() {
        let switcher = onboardingModel.switcher
        switcher.owed = { SwitcherQuestion.isOwed() }
        switcher.offered = { [weak self] in
            self?.core.switcherChord != nil
        }
        switcher.answer = { [weak self] chord in
            guard let self else { return .unavailable }
            let move = core.moveSwitcher(to: chord)
            if let landed = core.switcherChord {
                dashboardIfCreated?.adoptSwitcherMove(to: landed)
            }
            return move
        }
        switcher.onAnswered = { SwitcherQuestion.settle() }
    }

    /// The page a relaunch resumes the tour at.
    var tourResumeStep: OnboardingModel.Step {
        OnboardingEntry.resumeStep(
            asksSwitcher: SwitcherQuestion.isOwed()
                && core.switcherChord != nil
        )
    }
}
