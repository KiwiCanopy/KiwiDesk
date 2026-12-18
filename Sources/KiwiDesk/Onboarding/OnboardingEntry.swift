import Foundation
import KiwiDeskCore

/// Pure routing decisions for onboarding tour entry points.
@MainActor
enum OnboardingEntry {
    /// Returns initial step for voluntary replay: .spaces once
    /// tiling runs, .grant while the permission or the Start
    /// Tiling press is still owed (#678, #2050).
    static func replayStep(
        isTrusted: Bool,
        hasStartedTiling: Bool
    ) -> OnboardingModel.Step {
        isTrusted && hasStartedTiling ? .spaces : .grant
    }

    /// Where a launch resumes a tour closed before its shortcuts
    /// page: at the ⌘⇥ question while it is still owed (#3952).
    static func resumeStep(asksSwitcher: Bool) -> OnboardingModel.Step {
        asksSwitcher ? .switcher : .keys
    }

    /// Returns the sequence of steps from `entry` to the end of
    /// the tour (#678, #828, #888, OnboardingProgressTests).
    static func plannedSteps(
        from entry: OnboardingModel.Step,
        gestures: Bool,
        switcher: Bool
    ) -> [OnboardingModel.Step] {
        // A Mac with no trackpad has no Gestures step (#1873), and
        // only a first run owes the ⌘⇥ question (#3952).
        let all = OnboardingModel.Step.allCases.filter {
            (gestures || $0 != .gestures) && (switcher || $0 != .switcher)
        }
        guard let start = all.firstIndex(of: entry) else {
            return all
        }
        return Array(all[start...])
    }
}
