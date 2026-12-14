import CoreGraphics
import os

/// The stamp's gate on the tap itself (#3914): a tap whose one
/// consumer is `.pressStamp` is on only while the gate is open, so
/// macOS delivers it nothing between placements.
extension KeyboardTap {
    /// Whether the tap should be on now.
    var wantsEnabled: Bool { enabled.withLock { $0 } }

    /// On the main actor: follows the gate, calling `tapEnable` only
    /// on a change.
    func applyStampGate() {
        let on =
            consumers != KeyboardTapConsumer.alwaysLive
            || pressStamp.gateOpen
        let changed = enabled.withLock {
            defer { $0 = on }
            return $0 != on
        }
        if changed, let port { CGEvent.tapEnable(tap: port, enable: on) }
    }

    /// On the tap thread, after macOS disabled the tap: back on only
    /// if wanted, and off again if the gate closed meanwhile. True
    /// where it is left on.
    @discardableResult
    func reenableAfterTimeout(_ enable: (Bool) -> Void) -> Bool {
        guard wantsEnabled else { return false }
        enable(true)
        guard wantsEnabled else {
            enable(false)
            return false
        }
        return true
    }

    #if DEBUG
        /// Tests only: whether the tap would be on.
        var enabledForTesting: Bool { wantsEnabled }
    #endif
}
