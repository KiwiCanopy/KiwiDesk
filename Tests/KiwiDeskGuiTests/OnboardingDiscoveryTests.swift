import Foundation
import Testing

@testable import KiwiDesk

/// The one-time discovery flag (#331): persisted in
/// `UserDefaults`, isolated here in a scratch store so the test
/// never touches the real domain.
@Suite("Onboarding discovery flag (#331)")
struct OnboardingDiscoveryTests {
    @Test("a fresh install has not shown the discovery beat")
    func defaultsUnshown() {
        let defaults = makeScratchDefaults()
        #expect(!OnboardingDiscovery.hasShown(defaults))
    }

    @Test("markShown persists across reads")
    func marksShown() {
        let defaults = makeScratchDefaults()
        OnboardingDiscovery.markShown(defaults)
        #expect(OnboardingDiscovery.hasShown(defaults))
    }

    @Test("trusted launch resumes unfinished discovery")
    func resumesOnlyWhenTrustedAndPending() {
        let defaults = makeScratchDefaults()

        #expect(
            OnboardingDiscovery.shouldResume(
                isTrusted: true,
                defaults
            )
        )
        #expect(
            !OnboardingDiscovery.shouldResume(
                isTrusted: false,
                defaults
            )
        )
        OnboardingDiscovery.markShown(defaults)
        #expect(
            !OnboardingDiscovery.shouldResume(
                isTrusted: true,
                defaults
            )
        )
    }
}
