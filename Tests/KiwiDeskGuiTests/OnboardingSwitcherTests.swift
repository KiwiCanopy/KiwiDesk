import Foundation
import KiwiDeskCore
import Testing

@testable import KiwiDesk

/// The tour's ⌘⇥ question (#3952): a first run alone is asked, yes
/// is marked and writes at Continue, and a refusal keeps the page.
@Suite("Onboarding asks about ⌘⇥ once (#3952)")
@MainActor
struct OnboardingSwitcherTests {
    private func model(
        owed: Bool = true,
        offered: Bool = true
    ) -> OnboardingModel {
        let model = OnboardingModel()
        model.switcher.owed = { owed }
        model.switcher.offered = { offered }
        return model
    }

    private func walk(_ model: OnboardingModel) -> [OnboardingModel.Step] {
        var steps = [model.step]
        for _ in OnboardingModel.Step.allCases where model.step != .done {
            model.advance()
            steps.append(model.step)
        }
        return steps
    }

    @Test("it sits between the bars and the shortcuts")
    func order() {
        let asked = model()
        asked.beginPresentation(at: .spaces)
        let plan = asked.plannedSteps
        #expect(plan == [.spaces, .looks, .bars, .switcher, .keys, .done])
        #expect(walk(asked) == plan)
        #expect(asked.reachedEnd)
    }

    @Test("a tour that owes no question has no such page")
    func notOwed() {
        let replay = model(owed: false)
        replay.beginPresentation(at: .spaces)
        #expect(!walk(replay).contains(.switcher))
    }

    /// The plan is made before a first run has shortcuts, so the page
    /// and its pip go when there is nothing to move.
    @Test("shortcuts setup may not move skip the page")
    func notOffered() {
        let model = model(offered: false)
        model.beginPresentation(at: .grant)
        #expect(model.plannedSteps.contains(.switcher))
        #expect(!walk(model).contains(.switcher))
        #expect(model.progressIndex == model.plannedSteps.count - 1)
        model.goBack()
        model.goBack()
        #expect(model.step == .bars)
    }

    @Test("yes is marked, and only Continue answers")
    func answersAtContinue() {
        let model = model()
        var answers: [SwitcherChord] = []
        var settled = 0
        model.switcher.answer = {
            answers.append($0)
            return .moved
        }
        model.switcher.onAnswered = { settled += 1 }
        model.beginPresentation(at: .switcher)
        #expect(model.switcher.choice == .commandTab)
        model.switcher.choice = .seeded
        model.switcher.choice = .commandTab
        #expect(answers.isEmpty && settled == 0)
        model.switcher.commit { model.continueAfterSwitcher() }
        #expect(answers == [.commandTab] && settled == 1)
        #expect(model.step == .keys)
        // Back keeps the pick, and another answer moves it again.
        model.goBack()
        #expect(model.step == .switcher)
        #expect(model.switcher.choice == .commandTab)
        model.switcher.choice = .seeded
        model.switcher.commit { model.continueAfterSwitcher() }
        #expect(answers == [.commandTab, .seeded])
    }

    @Test("a refused ⌘⇥ stays on the page with No marked")
    func refusalStays() {
        let model = model()
        var settled = false
        model.switcher.answer = { $0 == .commandTab ? .refused : .moved }
        model.switcher.onAnswered = { settled = true }
        model.beginPresentation(at: .switcher)
        model.switcher.commit { model.continueAfterSwitcher() }
        #expect(model.step == .switcher)
        #expect(model.switcher.refused && !settled)
        #expect(model.switcher.choice == .seeded)
        model.switcher.commit { model.continueAfterSwitcher() }
        #expect(model.step == .keys && settled)
        model.beginPresentation(at: .spaces)
        #expect(!model.switcher.refused)
        #expect(model.switcher.choice == .commandTab)
    }

    @Test("a write that failed holds nobody on the page")
    func failureGoesOn() {
        let model = model()
        model.switcher.answer = { _ in .failed }
        model.beginPresentation(at: .switcher)
        model.switcher.commit { model.continueAfterSwitcher() }
        #expect(model.step == .keys)
        #expect(!model.switcher.refused)
    }

    @Test("only a first run without a setup owes the question")
    func whoOwes() {
        for (trusted, setup, owed) in [
            (false, false, true), (false, true, false),
            (true, false, false), (true, true, false),
        ] {
            let (defaults, suite) = makeScratchDefaults()
            defer { TestScratch.remove(suite) }
            TilingConsent.seedAtLaunch(
                isTrusted: trusted,
                hasSetup: setup,
                defaults
            )
            #expect(SwitcherQuestion.isOwed(defaults) == owed)
            SwitcherQuestion.settle(defaults)
            // A later launch is no first run.
            TilingConsent.seedAtLaunch(
                isTrusted: false,
                hasSetup: false,
                defaults
            )
            #expect(!SwitcherQuestion.isOwed(defaults))
        }
    }

    @Test("a resumed tour asks while the question is owed")
    func resume() {
        #expect(OnboardingEntry.resumeStep(asksSwitcher: true) == .switcher)
        #expect(OnboardingEntry.resumeStep(asksSwitcher: false) == .keys)
    }

    /// The doors the models above stub out.
    @Test("the page reaches Core, the draft and the stored mark")
    func wiring() throws {
        let root = SourceScan.repoRoot(from: #filePath)
            .appendingPathComponent("Sources/KiwiDesk")
        for (file, needles) in [
            "AppDelegate+OnboardingSwitcher.swift": [
                "switcher.owed={SwitcherQuestion.isOwed()}",
                "self?.offersSwitcher==true",
                "core.switcherChord!=nil",
                "core.moveSwitcher(to:chord)",
                "resumeStep(asksSwitcher:SwitcherQuestion.isOwed()"
                    + "&&offersSwitcher)",
                "switcher.onAnswered={SwitcherQuestion.settle()}",
            ],
            "AppDelegate+Onboarding.swift": [
                "wireOnboardingSwitcher()",
                "OnboardingDiscovery.markShown()SwitcherQuestion.settle()",
            ],
            "AppDelegate.swift": [
                "seedAtLaunch(isTrusted:trusted,hasSetup:core.hasSetup)",
                "showOnboarding(at:tourResumeStep)",
            ],
            "Onboarding/OnboardingView.swift": [
                "case.switcher:OnboardingSwitcherStep(model:model)"
            ],
            "Onboarding/OnboardingSwitcherStep.swift": [
                "switcher.commit{model.continueAfterSwitcher()}",
                ".selectionDisabled(switcher.refused)",
                "ifswitcher.refused{refusal}",
                "ifrefused{_=DelayedAnnouncement.schedule(refusedCaption)}",
            ],
        ] {
            let source = try SourceScan.strippedSource(
                at: root.appendingPathComponent(file)
            ).filter { !$0.isWhitespace }
            for needle in needles {
                #expect(
                    source.components(separatedBy: needle).count == 2,
                    "\(file): \(needle)"
                )
            }
        }
    }
}
