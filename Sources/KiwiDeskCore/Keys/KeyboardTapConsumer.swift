import CoreGraphics

/// A system-wide reader of key events joining the one keyboard tap
/// (input-and-animation-keyboard.md), each with its own mask. Declared in
/// precedence order: the tap asks each live consumer in turn, a
/// swallowing one first, and a listen-only one hears every event
/// in its mask, swallowed or not.
enum KeyboardTapConsumer: CaseIterable, Hashable, Sendable {
    /// Key sequences (#1871): key-down, swallowing a leader and every
    /// key while one is open, which outranks a sided chord; a
    /// mouse-down closes an open one.
    case sequences
    /// Sided chords (#2601): key-down, swallowing a match.
    case sides
    /// Modifier taps (#1872): modifier changes, key-down and
    /// mouse-down, so a key or ⌘-click ends a count; swallows
    /// nothing.
    case modifierTaps
    /// The last key-down's time alone, always live (#3914).
    case pressStamp

    var mask: CGEventMask {
        switch self {
        case .sequences: Self.sequencesMask
        case .sides: Self.sidesMask
        case .modifierTaps: Self.modifierTapsMask
        case .pressStamp: Self.pressStampMask
        }
    }

    var swallows: Bool { self == .sequences || self == .sides }
    /// Live with no row (#3914, owner 2026-12-14).
    static let alwaysLive: Set<Self> = [.pressStamp]

    /// What `.pressStamp` stamps: a fresh key-down that carries ⌘,
    /// ⌃ or ⌥, or Return or Enter — an app switch or a launcher's
    /// pick, never plain typing (#3914).
    static func stamps(_ type: CGEventType, _ event: CGEvent) -> Bool {
        guard type == .keyDown,
            event.getIntegerValueField(.keyboardEventAutorepeat) == 0
        else { return false }
        let code = event.getIntegerValueField(.keyboardEventKeycode)
        return code == 36 || code == 76
            || !event.flags.isDisjoint(
                with: [.maskCommand, .maskControl, .maskAlternate]
            )
    }

    static let sequencesMask =
        bit(.keyDown) | bit(.leftMouseDown) | bit(.rightMouseDown)
        | bit(.otherMouseDown)
    static let sidesMask = bit(.keyDown)
    static let modifierTapsMask =
        bit(.flagsChanged) | bit(.keyDown) | bit(.leftMouseDown)
        | bit(.rightMouseDown) | bit(.otherMouseDown)
    static let pressStampMask = bit(.keyDown)

    /// The tap's option for `consumers`: active only while one
    /// swallows, listen-only otherwise.
    static func options(_ consumers: Set<Self>) -> CGEventTapOptions {
        consumers.contains { $0.swallows } ? .defaultTap : .listenOnly
    }

    /// The mask a tap serving `consumers` is created with.
    static func union(_ consumers: Set<Self>) -> CGEventMask {
        consumers.reduce(0) { $0 | $1.mask }
    }

    private static func bit(_ type: CGEventType) -> CGEventMask {
        CGEventMask(1) << type.rawValue
    }
}
