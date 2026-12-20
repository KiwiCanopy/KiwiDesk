import Foundation
import Testing

@Suite("A poll's hang guard counts its own sleeps (#4123)")
struct PollUntilTests {
    /// A sleep a starved runner stretched may be the last one: what
    /// landed during it still counts.
    @Test("the look after the last sleep counts")
    func lastLookCounts() async {
        var asks = 0
        let held = await pollUntil(
            every: .seconds(10),
            sleep: { _ in },
            {
                asks += 1
                return asks == 4
            }
        )
        #expect(held && asks == 4)
    }

    @Test("a condition that never holds ends it, its sleeps counted")
    func hangEnds() async {
        var asks = 0
        let held = await pollUntil(
            sleep: { _ in },
            {
                asks += 1
                return false
            }
        )
        #expect(!held)
        // 30 s of 10 ms sleeps, and one last look.
        #expect(asks == 3_001)
    }

    @Test("a condition that holds is not slept on")
    func holdsAtOnce() async {
        var asks = 0
        let held = await pollUntil(
            sleep: { _ in Issue.record("slept on a held condition") },
            {
                asks += 1
                return true
            }
        )
        #expect(held && asks == 1)
    }
}
