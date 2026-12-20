import Foundation

/// Polls `done` until it holds, and says whether it did. The hang guard
/// (#344) counts 30 s of its own sleeps, never the clock: a starved main
/// actor stretches each sleep, and time spent in other suites is not a
/// hang (#4123). Expect the answer: a wait that spent its guard is a
/// failure even where the values read after it look right. Where a
/// handle exists, await that instead (tests.md).
func pollUntil(
    every interval: Duration = .milliseconds(10),
    isolation: isolated (any Actor)? = #isolation,
    sleep: @Sendable (Duration) async -> Void = {
        try? await Task.sleep(for: $0)
    },
    _ done: () -> Bool
) async -> Bool {
    for _ in 0..<Int(Duration.seconds(30) / interval) {
        if done() { return true }
        await sleep(interval)
    }
    return done()
}
