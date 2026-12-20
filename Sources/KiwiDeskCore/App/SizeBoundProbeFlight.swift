import Foundation

/// The #677 settle probe's schedule, single-flight per window
/// (#4139): a newer schedule supersedes a pending one, so a burst
/// of asks (a hold-glide's frames) owes one read, after its last.
@MainActor
final class SizeBoundProbeFlight {
    /// Runs `work` after `delay`; a test records it instead.
    var schedule:
        @MainActor (TimeInterval, @escaping @MainActor () -> Void)
            -> Void = { delay, work in
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    MainActor.assumeIsolated(work)
                }
            }

    private var generations: [WindowID: UInt64] = [:]

    /// Supersedes any pending read of `id`; returns the new one's
    /// generation.
    @discardableResult
    func supersede(_ id: WindowID) -> UInt64 {
        let next = (generations[id] ?? 0) &+ 1
        generations[id] = next
        return next
    }

    /// Whether `generation` is still `id`'s newest schedule.
    func isCurrent(_ id: WindowID, _ generation: UInt64) -> Bool {
        generations[id] == generation
    }
}
