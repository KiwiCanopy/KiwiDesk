import AppKit
import KiwiDeskCore

/// The tour's ⌘⇥ question wired to Core's one door (#3952).
extension AppDelegate {
    func wireOnboardingSwitcher() {
        let switcher = onboardingModel.switcher
        switcher.owed = { SwitcherQuestion.isOwed() }
        switcher.offered = { [weak self] in
            self?.offersSwitcher == true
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
                && offersSwitcher
        )
    }

    /// The chord opens KiwiHub's Windows side, so with that side off
    /// there is nothing to ask (#4166).
    private var offersSwitcher: Bool {
        core.switcherChord != nil && core.kiwiHubSides.contains(.windows)
    }
}
