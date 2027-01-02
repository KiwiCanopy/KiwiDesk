import AppKit
import KiwiDeskCore

/// What a pick on the Clipboard side does (#4167): ↩ pastes, ⇧ only
/// copies, ⌥ leaves the formatting out.
struct ClipboardPress: Equatable, Sendable {
    var copies = false
    var plain = false
}

/// The Clipboard side's own keys.
enum ClipboardKey: Equatable {
    /// ↩, ⇧↩, ⌥↩ or ⇧⌥↩.
    case pick(ClipboardPress)
    /// ⌘1–9, or ⌥⌘1–9 as plain text: the item at that 0-based place.
    case quick(Int, plain: Bool)
    /// ⌘← and ⌘→: the date chip.
    case span(Int)
    /// ⌥← and ⌥→: the file type (#4640).
    case fileType(Int)
    /// ⌘⌫.
    case delete
    /// ⌘D.
    case favorite
    /// ⌘Z, while a delete can be undone.
    case undo
}

extension JumpKey {
    static let backspace: UInt16 = 51

    /// The Clipboard side's keys by key code. ← → step the kinds, as
    /// they move on the other sides, never the caret. Any other ↩
    /// chord is dead.
    static func clipboard(
        _ keyCode: UInt16,
        _ held: NSEvent.ModifierFlags
    ) -> JumpKey? {
        switch keyCode {
        case left, right:
            let delta = keyCode == left ? -1 : 1
            if held == .command { return .clipboard(.span(delta)) }
            if held == .option { return .clipboard(.fileType(delta)) }
            return held.subtracting(.shift).isEmpty ? .side(delta) : nil
        case returnKey, enter:
            guard held.isDisjoint(with: [.command, .control]) else {
                return .dead
            }
            return .clipboard(
                .pick(
                    ClipboardPress(
                        copies: held.contains(.shift),
                        plain: held.contains(.option)
                    )
                )
            )
        case backspace:
            return held == .command ? .clipboard(.delete) : nil
        default:
            guard held == .command || held == [.command, .option],
                let index = digit(keyCode)
            else { return nil }
            return .clipboard(.quick(index, plain: held.contains(.option)))
        }
    }

    /// ⌘D and ⌘Z, read by the letter the layout types as ⌘Q is
    /// (#3951); ⌘Z is the field's own unless `undoes`.
    static func clipboard(
        letter: String?,
        modifiers: NSEvent.ModifierFlags,
        undoes: Bool
    ) -> JumpKey? {
        let held = modifiers.intersection(
            [.shift, .command, .option, .control]
        )
        guard held == .command else { return nil }
        switch letter {
        case "d": return .clipboard(.favorite)
        case "z": return undoes ? .clipboard(.undo) : nil
        default: return nil
        }
    }
}
