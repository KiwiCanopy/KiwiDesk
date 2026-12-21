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
    /// One count for every window, so a forgotten id that returns
    /// never reissues a generation a pending read still holds.
    private var counter: UInt64 = 0

    /// Supersedes any pending read of `id`; returns the new one's
    /// generation.
    @discardableResult
    func supersede(_ id: WindowID) -> UInt64 {
        counter &+= 1
        generations[id] = counter
        return counter
    }

    /// Whether `generation` is still `id`'s newest schedule.
    func isCurrent(_ id: WindowID, _ generation: UInt64) -> Bool {
        generations[id] == generation
    }

    /// Drops `id` once its window is gone; a pending read lapses.
    func forget(_ id: WindowID) { generations[id] = nil }
}
