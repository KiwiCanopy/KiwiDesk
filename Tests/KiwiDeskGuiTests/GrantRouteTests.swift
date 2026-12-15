import AppKit
import KiwiDeskCore
import SwiftUI
import Testing

@testable import KiwiDesk

/// The grant page teaches the steps of the macOS it runs on
/// (#3929), and the per-app grant gets its own page (#3930).
///
/// Main-actor spend: one layout pass per route per catalog.
@Suite("The grant page's route (#3929)", .serialized)
@MainActor
struct GrantRouteTests {
    private func view(
        _ access: AccessibilityAccess,
        offersPerApp: Bool
    ) -> OnboardingView {
        let model = OnboardingModel()
        model.accessibilityAccess = access
        model.offersPerApp = offersPerApp
        model.beginPresentation(at: .grant)
        return OnboardingView(model: model)
    }

    @Test("an older macOS keeps its one switch")
    func olderMacOS() {
        LocalizationManager.shared.select("en")
        let page = view(.none, offersPerApp: false)
        #expect(page.grantRoute == .accessibility)
        #expect(page.grantTitle == "KiwiDesk needs Accessibility")
        #expect(
            GrantText.steps(page.grantRoute) == [
                "Open Privacy & Security ▸ Accessibility",
                "Switch KiwiDesk on",
            ]
        )
    }

    @Test("27.3 names its pane and the choice to make")
    func override() {
        LocalizationManager.shared.select("en")
        let page = view(.none, offersPerApp: true)
        #expect(page.grantTitle == "KiwiDesk needs your permission")
        #expect(page.grantBody.hasPrefix("To move your windows"))
        #expect(
            GrantText.steps(page.grantRoute) == [
                "Open Privacy & Security ▸ System & App Protection "
                    + "Override",
                "Click + and choose KiwiDesk",
                "Choose **Override System Protections**. Not “Choose "
                    + "Apps”, even though macOS highlights it.",
                "Confirm the five warnings, then continue",
            ]
        )
    }

    /// The per-app grant must not read as granted, nor as the page
    /// that only adds KiwiDesk: it is listed already.
    @Test("a per-app grant is told to start over")
    func someApps() {
        LocalizationManager.shared.select("en")
        let page = view(.someApps, offersPerApp: true)
        #expect(
            page.grantTitle == "KiwiDesk can control only some apps"
        )
        #expect(
            GrantText.steps(page.grantRoute).dropFirst() == [
                "Select KiwiDesk and click −",
                "Click + and choose KiwiDesk again",
                "Choose **Override System Protections**, not “Choose "
                    + "Apps”",
            ]
        )
    }

    @Test("the Settings banner leads to the steps on 27.3")
    func bannerLabel() {
        LocalizationManager.shared.select("en")
        let labels = [true, false].map {
            PermissionPausedBanner(onResolve: {}, offersPerApp: $0).label
        }
        #expect(labels == ["Show Steps…", "Open System Settings"])
    }

    /// The button does what its label says: one predicate picks
    /// the label and the act.
    @Test("the banner's act follows the same predicate")
    func bannerAct() throws {
        let source = try SourceScan.strippedSource(
            at: SourceScan.repoRoot(from: #filePath)
                .appendingPathComponent(
                    "Sources/KiwiDesk/AppDelegate+Onboarding.swift"
                )
        )
        let act = try #require(
            SourceScan.declarationBody(
                after: "func resolvePermission()",
                in: source
            )
        )
        let ask = try #require(
            act.range(of: "if AccessibilityAccess.offersPerApp {")
        )
        let steps = try #require(
            act.range(of: "showAccessibilityHelp()")
        )
        let pane = try #require(act.range(of: "} else {"))
        #expect(ask.lowerBound < steps.lowerBound)
        #expect(steps.lowerBound < pane.lowerBound)
    }

    @Test("every page fits the window, its choice bold, in every catalog")
    func fitsEverywhere() {
        defer { LocalizationManager.shared.select("en") }
        let budget =
            OnboardingView.size.height - 2 * OnboardingView.inset.height
            - OnboardingProgressRow.pipHeight - OnboardingView.spacing
        let width =
            OnboardingView.size.width - 2 * OnboardingView.inset.width
        let locales = ["en"] + LocalizationManager.shared.available
        #expect(locales.count > 5, "too few catalogs measured")
        for locale in locales {
            LocalizationManager.shared.select(locale)
            for access in [AccessibilityAccess.none, .someApps] {
                let page = view(access, offersPerApp: true)
                let height = NSHostingView(
                    rootView: page.grant.frame(width: width)
                        .environmentObject(LocalizationManager.shared)
                ).fittingSize.height
                #expect(
                    height <= budget,
                    "\(locale), \(access): \(height) of \(budget)"
                )
                // Markdown that fails to close draws its stars, and
                // a translation without them draws no bold.
                let drawn = GrantText.steps(page.grantRoute)
                    .map(onboardingEmphasis)
                let starred = drawn.contains { $0.characters.contains("*") }
                #expect(!starred, "\(locale), \(access): \(drawn)")
                let bold = drawn.flatMap { step in
                    step.runs.filter {
                        $0.inlinePresentationIntent == .stronglyEmphasized
                    }
                    .map { String(step[$0.range].characters) }
                }
                #expect(
                    bold == [GrantText.overrideButton],
                    "\(locale), \(access): \(bold)"
                )
            }
        }
    }
}
