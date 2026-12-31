import CoreGraphics
import Foundation

/// Posts one key press with its modifiers and leaves the keyboard's
/// modifier state as the user's own keys have it (#4522).
///
/// macOS takes the modifier state from the flags of every key event,
/// so a press whose key-up still carries ⌃ leaves ⌃ down. Posted at
/// the session, a press changes the session's state alone, and the
/// hardware state stays what the user holds (macOS 27.3).
@MainActor
struct KeyPoster {
    /// Marks a posted event as KiwiDesk's, for the keyboard tap.
    nonisolated static let eventTag: Int64 = 0x4B69_7769_4465_736B

    /// When the state is compared again, for a release the user made
    /// while the press was on its way: 41 of 120 stuck without it,
    /// none of 120 with it (posted events, 2026-12-31, macOS 27.3).
    static let recheck: TimeInterval = 0.1
    /// Another tool may keep a modifier down in the session alone.
    static let rechecks = 3

    /// The modifiers a stuck one is looked for among.
    private static let modifiers: CGEventFlags = [
        .maskAlphaShift, .maskShift, .maskControl, .maskAlternate,
        .maskCommand, .maskSecondaryFn,
    ]

    /// What the user holds.
    var held: () -> CGEventFlags = {
        CGEventSource.flagsState(.hidSystemState)
    }
    /// What apps read as held.
    var shown: () -> CGEventFlags = {
        CGEventSource.flagsState(.combinedSessionState)
    }
    var post: (CGEvent) -> Void = { $0.post(tap: .cgSessionEventTap) }
    var after: (TimeInterval, @escaping @MainActor () -> Void) -> Void =
        { delay, work in
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                MainActor.assumeIsolated { work() }
            }
        }

    /// Whether `event` is one KiwiDesk posted.
    nonisolated static func posted(_ event: CGEvent) -> Bool {
        event.getIntegerValueField(.eventSourceUserData) == eventTag
    }

    /// False where macOS makes no event, with nothing posted.
    func press(_ shortcut: DesktopKeyPress.Shortcut) -> Bool {
        let chord = CGEventFlags(
            rawValue: UInt64(shortcut.flags & 0xFF_0000)
        )
        guard let down = Self.event(shortcut.key, down: true, chord),
            let up = Self.event(shortcut.key, down: false, held())
        else { return false }
        post(down)
        post(up)
        restore(shortcut.key, left: Self.rechecks)
        return true
    }

    /// Posts the key-up again where the session shows a modifier the
    /// user does not hold, or misses one they do.
    private func restore(_ key: UInt16, left: Int) {
        guard left > 0 else { return }
        after(Self.recheck) {
            let hand = held()
            guard
                hand.intersection(Self.modifiers)
                    != shown().intersection(Self.modifiers),
                let up = Self.event(key, down: false, hand)
            else { return }
            post(up)
            restore(key, left: left - 1)
        }
    }

    /// One key event marked as KiwiDesk's. A private source, so a
    /// modifier the user holds from their own shortcut does not join
    /// the press.
    private static func event(
        _ key: UInt16,
        down: Bool,
        _ flags: CGEventFlags
    ) -> CGEvent? {
        let event = CGEvent(
            keyboardEventSource: CGEventSource(stateID: .privateState),
            virtualKey: key,
            keyDown: down
        )
        event?.flags = flags
        event?.setIntegerValueField(
            .eventSourceUserData,
            value: eventTag
        )
        return event
    }
}
