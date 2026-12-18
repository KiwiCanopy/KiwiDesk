import AppKit
import KiwiDeskCore

/// The tour's ⌘⇥ question wired to Core's one door (#3952).
extension AppDelegate {
    func wireOnboardingSwitcher() {
        let switcher = onboardingModel.switcher
        switcher.owed = { SwitcherQuestion.isOwed() }
        switcher.offered = { [weak self] in
            self?.core.switcherChord != nil
        }
        switcher.answer = { [weak self] chord in
            self?.core.moveSwitcher(to: chord) ?? .unavailable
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
