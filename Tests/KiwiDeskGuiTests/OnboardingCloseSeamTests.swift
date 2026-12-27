import Foundation
import Testing

@testable import KiwiDesk

/// The tour's close seam and its one voluntary entry, pinned by
/// needles on the USE sites — the same shape as
/// `SettingsShellSurfacingTests`, split out of it at the §2.1 ceiling.
///
/// They belong together as a subject: both are `AppDelegate`
/// wiring that Settings depends on, and both are one-line decisions
/// whose deletion reds nothing else. The seam's history is why
/// the needles name their CONDITION and not only the calls
/// inside it — an earlier cut watched the calls while the
/// condition above them was a hand-written list of terminal
/// steps, so reordering the steps would have killed the
/// first-run banner with the whole suite green.
@Suite("Onboarding close seam")
struct OnboardingCloseSeamTests {
    private static let root = SourceScan.repoRoot(
        from: #filePath
    )

    private static let needles: [String: [String]] = [
        "AppDelegate+Onboarding.swift": [
            // The tour's close seeds the banner beside the
            // discovery flag — needled WITH its condition
            // (#678 Phase 4 pass 11).
            //
            // The earlier cut matched only the two calls, and
            // the condition above them was a hand-written list
            // of terminal step cases. Renaming or reordering the
            // steps would have left that list matching nothing,
            // the banner permanently dead, and this needle
            // green — it could not see the half that decides.
            // Now the seam asks the model one question, and the
            // needle reads the question.
            "ifonboardingModel.reachedEnd{"
                + "OnboardingDiscovery.markShown()"
                + "SwitcherQuestion.settle()"
                + "FirstRunState.seed(AppDefaults.store)}",
            // …and the flag is CONSUMED, so it scopes to this
            // presentation rather than to a model that outlives
            // every window. Deleting the line reds nothing
            // otherwise, and re-fires both effects on the
            // quick menu's reopen (code review, 2026-08-11).
            "onboardingModel.clearReachedEnd()",
            // …and the seam is REACHED at all. Everything above
            // sits inside `windowWillClose`, which never fires
            // without this line — so deleting it leaves the
            // needles green with the banner permanently dead and
            // discovery never marked, one line earlier than the
            // guard was looking (`guard-prover`, 2026-08-12).
            "window.delegate=self",
            // The closing page's ONE exit lands in Settings at
            // the Mac Checklist and THEN closes (#1365) — show
            // first, so no floating tour window is left above
            // Settings — and the close is what reaches
            // `windowWillClose` above; an exit that skipped it
            // would dodge every needle here.
            "onboardingModel.onFinish={[weakself]in"
                + "self?.openSettingsFromTour(at:.macChecklist,"
                + "followsRoot:true)}",
            "funcopenSettingsFromTour(atdestination:"
                + "SettingsDestination,followsRoot:Bool=false){"
                + "iffollowsRoot{"
                + "dashboard.show(landingFromTour:destination)"
                + "}else{dashboard.show(navigatingTo:destination)}"
                + "ifonboardingWindow!=nil{closeOnboarding()}}",
        ],
        "Settings/SettingsWindowController.swift": [
            // …the controller asks the model whether the tour
            // lands once the open has settled the root (#3290),
            // and the switch stores through `pickRoot` (#2737).
            "funcshow(landingFromTourdestination:"
                + "SettingsDestination){"
                + "show{model.landFromTour(destination)}}"
        ],
        "Settings/SettingsRootSwitch.swift": [
            "set:{model.pickRoot($0)}"
        ],
        "Onboarding/OnboardingView+Closing.swift": [
            // …and the button calls THAT exit, with the login
            // commit on it: pinned at the view because a second
            // closure reverted here left every AppDelegate needle
            // green with the tour landing on nothing
            // (architect-reviewer, 2026-09-14).
            "OnboardingContinueButton(model:model,title:startLabel){"
                + "model.commitLoginItemThen{model.onFinish()}}"
        ],
        "AppDelegate.swift": [
            // "Show me around" reaches the real replay.
            "created.setShowTour{[weakself]in"
                + "self?.replayOnboardingTour()}"
        ],
    ]

    @Test("the close seam and the replay entry are wired")
    func seamsAreWired() throws {
        for (path, wanted) in Self.needles {
            let url = Self.root
                .appendingPathComponent("Sources/KiwiDesk")
                .appendingPathComponent(path)
            let raw = try String(contentsOf: url, encoding: .utf8)
            #expect(!raw.isEmpty)
            let squashed = SourceScan.stripComments(raw)
                .split(whereSeparator: \.isWhitespace)
                .joined()
            for needle in wanted {
                #expect(
                    squashed.contains(needle),
                    Comment(
                        rawValue:
                            "\(path) no longer carries "
                            + "`\(needle)` — the wiring it names "
                            + "was deleted or reshaped"
                    )
                )
            }
        }
        #expect(Self.needles.count >= 2)
    }
}
