import Foundation
import os

/// Frame blocks dispatched to an app's queue and not yet run, per
/// window (#4139). Zero means the window's newest ask has reached
/// the app and returned: a coalesced write rides a block that takes
/// the newest entry, so blocks are counted, not writes.
final class FramesInFlight: Sendable {
    private let counts = OSAllocatedUnfairLock<[WindowID: Int]>(
        initialState: [:]
    )

    /// At dispatch, on the main actor.
    func begin(_ id: WindowID) {
        counts.withLock { $0[id, default: 0] += 1 }
    }

    /// Inside the block, on every exit path.
    func end(_ id: WindowID) {
        counts.withLock {
            let left = ($0[id] ?? 1) - 1
            $0[id] = left > 0 ? left : nil
        }
    }

    func isBusy(_ id: WindowID) -> Bool {
        counts.withLock { $0[id] != nil }
    }
}
