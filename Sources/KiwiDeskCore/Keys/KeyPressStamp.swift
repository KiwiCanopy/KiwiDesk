import Foundation
import os

/// When a key was last pressed, on the tap's clock: the keyboard
/// tap's `.pressStamp` consumer writes it on the tap thread, the
/// #1161 placement distrust reads it at an activation (#3914, owner
/// ruling 2026-12-14). It keeps one time and never a key code.
/// `KeybindingManager` owns the one live stamp, so a tap rebuilt
/// for new consumers keeps the last press.
final class KeyPressStamp: Sendable {
    /// One press as read: its stamp, which names it, and its age.
    struct Reading: Equatable, Sendable {
        let at: TimeInterval
        let age: TimeInterval
    }

    private let last = OSAllocatedUnfairLock<TimeInterval?>(
        initialState: nil
    )

    /// Records a key-down at `at`, in seconds. No allocation: the
    /// tap calls it for every key press on the Mac.
    func note(_ at: TimeInterval) {
        last.withLock { $0 = at }
    }

    /// The last key-down as read at `now`, nil before one.
    func reading(now: TimeInterval) -> Reading? {
        last.withLock { $0 }.map { Reading(at: $0, age: max(0, now - $0)) }
    }
}
