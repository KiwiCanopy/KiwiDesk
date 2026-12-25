import Carbon.HIToolbox
import Foundation

/// The recorder's machine touches (#4167); `makeTestCore` pins them.
@MainActor
struct ClipboardMachine {
    var pasteboard = ClipboardPasteboard.general
    var deniesReads: (ClipboardPasteboard) -> Bool = { $0.deniesReads }
    var frontApp: () -> AppRef?
    var isSecureInput: () -> Bool = { IsSecureEventInputEnabled() }
    var now: () -> Date
    /// The wait before each look at a copy (`ClipboardRecorder`).
    var settle: @Sendable () async -> Void = {
        try? await Task.sleep(for: .milliseconds(100))
    }
    // What a paste asks and does (`ClipboardRecorder+Paste`).
    var frontPID: () -> pid_t?
    /// A window of KiwiDesk's own would take the ⌘V.
    var ownWindowHasKeys: () -> Bool
    var canPressKeys: () -> Bool = { AXHelper.isTrusted() }
    /// The wait after KiwiHub is off the screen (macOS 27.3,
    /// 2026-12-22: ⌘V reached three apps after 0.15 s).
    var handOver: @Sendable () async -> Void = {
        try? await Task.sleep(for: .milliseconds(150))
    }
    /// Presses ⌘V; false where macOS makes no event.
    var pressPaste: () -> Bool
    var every: (TimeInterval, @escaping @MainActor () -> Void) -> Timer =
        Timer.live

    /// A repeating timer, cancelled by hand.
    struct Timer {
        let cancel: @MainActor () -> Void

        /// Late by up to a fifth, so macOS can join its wake with
        /// others; common modes, so an open menu does not hold it.
        static func live(
            _ interval: TimeInterval,
            _ fire: @escaping @MainActor () -> Void
        ) -> Timer {
            let timer = Foundation.Timer(
                timeInterval: interval,
                repeats: true
            ) { _ in MainActor.assumeIsolated { fire() } }
            timer.tolerance = interval / 5
            RunLoop.main.add(timer, forMode: .common)
            return Timer { timer.invalidate() }
        }
    }
}
