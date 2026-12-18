import Foundation
import Testing

@testable import KiwiDeskCore

/// Every retired verb fails through `execute` with
/// `APIReference.retirement(of:)`'s sentence, whichever prefix arm
/// its name would route to (#3991): a prefix arm reached before the
/// check answered "unknown command" instead. The check runs
/// first, so a retired name must not also be a live verb.
@Suite("Retired verbs fail at the dispatch head (#3991)")
@MainActor
struct RetiredVerbDispatchTests {
    nonisolated private static let verbs =
        APIReference.retired.keys.sorted()

    @Test("execute names the retirement", arguments: verbs)
    func executeNamesTheRetirement(verb: String) throws {
        let expected = try #require(APIReference.retirement(of: verb))
        #expect(!APIReference.allCommands.contains(verb))
        let core = makeTestCore()
        #expect(core.execute(verb) == .fail(expected))
    }
}
