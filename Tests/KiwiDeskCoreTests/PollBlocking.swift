import Foundation

/// Polls `done` until it holds, and says whether it did, blocking the
/// thread: for a synchronous test that waits on a process it spawned.
/// The hang guard counts 30 s of its own sleeps, never the clock,
/// which a loaded machine spends on starting processes (#4114).
/// Expect the answer.
func pollBlocking(
    sleep: (TimeInterval) -> Void = {
        Thread.sleep(forTimeInterval: $0)
    },
    _ done: () throws -> Bool
) rethrows -> Bool {
    for _ in 0..<600 {
        if try done() { return true }
        sleep(0.05)
    }
    return try done()
}
