import Foundation
import os

/// When a key was last pressed, on `KeyboardTap.liveClock` — the
/// keyboard tap's `.pressStamp` consumer writes it on the tap
/// thread, the #1161 placement distrust reads it at an activation
/// (#3914, owner ruling 2026-12-14). It keeps one time and never a
/// key code. One per process, so a tap rebuilt for new consumers
/// keeps the last press.
final class KeyPressStamp: Sendable {
    static let shared = KeyPressStamp()

    private let last = OSAllocatedUnfairLock<TimeInterval?>(
        initialState: nil
    )

    /// Records a key-down at `at`, in seconds. No allocation: the
    /// tap calls it for every key press on the Mac.
    func note(_ at: TimeInterval) {
        last.withLock { $0 = at }
    }

    /// Seconds since the last key-down at `now`, nil before one.
    func age(now: TimeInterval) -> TimeInterval? {
        last.withLock { $0 }.map { max(0, now - $0) }
    }
}
