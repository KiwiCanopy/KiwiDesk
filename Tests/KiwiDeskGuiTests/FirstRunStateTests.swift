import Foundation
import Testing

@testable import KiwiDesk

/// The first-run banner's two answers, by the names every install has
/// them stored under (#4231): spelled out here, since a renamed
/// constant would move both sides of a test that read it.
@Suite("First-run banner state (#4231)")
struct FirstRunStateTests {
    private let seeded = "home.firstRunSeeded"
    private let retired = "home.firstRunRetired"

    @Test("an install's stored answers are read")
    func readsStoredAnswers() {
        let defaults = makeScratchDefaults().defaults
        #expect(!FirstRunState.shouldShow(defaults))
        defaults.set(true, forKey: seeded)
        #expect(FirstRunState.shouldShow(defaults))
        defaults.set(true, forKey: retired)
        #expect(!FirstRunState.shouldShow(defaults))
    }

    /// The tour seeds again when it is replayed to its end.
    @Test("a dismissed banner stays away when the tour runs again")
    func dismissedStaysAway() {
        let defaults = makeScratchDefaults().defaults
        FirstRunState.seed(defaults)
        #expect(defaults.bool(forKey: seeded))
        FirstRunState.retire(defaults)
        #expect(defaults.bool(forKey: retired))
        FirstRunState.seed(defaults)
        #expect(!FirstRunState.shouldShow(defaults))
    }
}
