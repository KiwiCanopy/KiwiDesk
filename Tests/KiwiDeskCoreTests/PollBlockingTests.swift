import Testing

@Suite("A blocking poll's hang guard counts its own sleeps (#4114)")
struct PollBlockingTests {
    @Test("a condition that never holds ends it, after one last look")
    func hangEnds() {
        var looks = 0
        var slept = 0.0
        let held = pollBlocking(sleep: { slept += $0 }) {
            looks += 1
            return false
        }
        #expect(!held)
        #expect(looks == 601)
        #expect(abs(slept - 30) < 0.001)
    }

    /// A loaded machine can stretch the last sleep: what landed during
    /// it still counts.
    @Test("the look after the last sleep counts")
    func lastLookCounts() {
        var looks = 0
        let held = pollBlocking(sleep: { _ in }) {
            looks += 1
            return looks == 601
        }
        #expect(held)
    }

    @Test("a condition that holds is not slept on")
    func holdsAtOnce() {
        let held = pollBlocking(
            sleep: { _ in Issue.record("slept on a held condition") },
            { true }
        )
        #expect(held)
    }
}
