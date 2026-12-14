import Foundation
import os

/// When a key was last pressed, on the tap's clock: the keyboard
/// tap's `.pressStamp` consumer writes it on the tap thread, and a
/// fired binding on the main actor before it runs (#3919); the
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
    private let gate = OSAllocatedUnfairLock(initialState: false)

    /// Whether a stamp-only tap listens: open from a placement
    /// until its echo window lapses (`KeyStampGate`).
    var gateOpen: Bool { gate.withLock { $0 } }

    /// Sets the gate; true where that changed it.
    func setGate(_ open: Bool) -> Bool {
        gate.withLock {
            defer { $0 = open }
            return $0 != open
        }
    }

    /// Records a key-down at `at`, in seconds, never moving the
    /// stamp back: a ⌘ chord's binding notes its press on main after
    /// the tap did. No allocation: the tap calls it for every key
    /// press on the Mac. The two writes of one press are two stamps,
    /// so one press can bind twice within those milliseconds.
    func note(_ at: TimeInterval) {
        last.withLock { $0 = max($0 ?? at, at) }
    }

    /// The last key-down as read at `now`, nil before one.
    func reading(now: TimeInterval) -> Reading? {
        last.withLock { $0 }.map { Reading(at: $0, age: max(0, now - $0)) }
    }
}
