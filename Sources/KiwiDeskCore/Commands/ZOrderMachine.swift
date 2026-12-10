import ApplicationServices
import Foundation

/// Every machine touch a live raise sequence makes (#3826), real by
/// default and wired once, in `performZOrderSequence`, so a test
/// drives the float raise and a Space switch through a fake
/// WindowServer.
struct ZOrderMachine: Sendable {
    /// The bare AX raise: on `zOrderQueue` for a foreign window, on
    /// the main actor for an own one.
    var raise: @Sendable (WindowID, AXUIElement) -> Void = {
        AXHelper.raiseQuietly($1)
    }
    /// The WindowServer's on-screen stacking, front to back.
    var stacking: @Sendable () -> [WindowID] = {
        AXHelper.onScreenStackingOrder()
    }
    /// Whether the window belongs to another process. An own window's
    /// raise runs AppKit in-process, so it never leaves the main
    /// thread (#426).
    var isForeign: @Sendable (AXUIElement) -> Bool = {
        !AXHelper.mustRaiseOnMainThread($0)
    }
    /// Monotonic seconds.
    var now: @Sendable () -> TimeInterval = {
        ProcessInfo.processInfo.systemUptime
    }
    /// Blocks the calling queue for that many seconds.
    var sleep: @Sendable (TimeInterval) -> Void = {
        Thread.sleep(forTimeInterval: $0)
    }
}
