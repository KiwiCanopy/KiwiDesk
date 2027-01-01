import AppKit
import KiwiDeskCore

/// What a key press means in the Space overview (#4528); nil hands it
/// on, so the hidden field takes the letters and the input methods
/// work.
enum SpaceOverviewKey: Equatable {
    case step(SpaceOverviewStep.Way)
    /// Tab and ⇧Tab through the matches.
    case match(forward: Bool)
    case jump
    case jumpWithLineup
    /// ⌘↩: up, or back.
    case pickUp
    /// ⌃↩ and ⌥↩, while windows are picked up.
    case dropFollow
    case swap
    /// ⌃⌘1–9.
    case lineup(Int)
    /// ⌘N.
    case newSpace
    /// ⌘P.
    case pictures
    /// ⌘Q, ⌘H, ⌘W and ⌘M, `JumpAct.of`'s.
    case act(JumpAct)
    case escape
    /// Taken and refused: it would type or beep elsewhere.
    case dead

    /// Whether a held key goes on. An act runs once a press, or a ↩
    /// held after a drop would jump.
    var repeats: Bool {
        switch self {
        case .step, .match: true
        default: false
        }
    }

    /// `fresh` are the modifiers without those still held from the
    /// opener; `character` is what the key types without them.
    static func of(
        keyCode: UInt16,
        character: String? = nil,
        fresh: NSEvent.ModifierFlags,
        searching: Bool
    ) -> SpaceOverviewKey? {
        let flags = fresh.intersection(OpenerModifiers.all)
        switch keyCode {
        case 53: return .escape
        case 36, 76:
            return switch flags {
            case []: .jump
            case [.control, .command]: .jumpWithLineup
            case .command: .pickUp
            case .control: .dropFollow
            case .option: .swap
            default: .dead
            }
        case 48:
            guard searching, flags.subtracting(.shift).isEmpty else {
                return .dead
            }
            return .match(forward: !flags.contains(.shift))
        case 123, 124, 125, 126:
            guard flags.isEmpty else { return nil }
            return .step(ways[keyCode] ?? .down)
        default:
            if flags == .command {
                if types("n", 45, keyCode, character) { return .newSpace }
                if types("p", 35, keyCode, character) { return .pictures }
            }
            guard flags == [.control, .command],
                let digit = JumpKey.digit(keyCode)
            else { return nil }
            return .lineup(digit + 1)
        }
    }

    /// The layout's own `letter`, else the key where a US keyboard has
    /// it, for a layout that types no Latin letters.
    private static func types(
        _ letter: String,
        _ american: UInt16,
        _ keyCode: UInt16,
        _ character: String?
    ) -> Bool {
        guard let character, !character.isEmpty,
            character.allSatisfy(\.isASCII)
        else { return keyCode == american }
        return character.lowercased() == letter
    }

    private static let ways: [UInt16: SpaceOverviewStep.Way] = [
        123: .left, 124: .right, 125: .down, 126: .up,
    ]
}
